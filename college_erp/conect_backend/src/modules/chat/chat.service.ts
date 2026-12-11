import { ForbiddenException, Injectable } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

interface PartnerInfo {
  name: string;
  role: string;
}

/**
 * Teacher ↔ Student chat.
 *
 * A conversation is allowed ONLY between a teacher and a student who share a
 * class the teacher is assigned to:
 *   teacher.staffId  -> TeachingAssignment(courseOfferingId, semesterId)
 *   offering.courseId + semesterId  ->  StudentEnrollment(courseId, semesterId)
 * Everything is scoped to the caller's college. The allowed partner set is
 * recomputed on every call so permissions are never trusted from the client.
 */
@Injectable()
export class ChatService {
  constructor(private prisma: PrismaService) {}

  // ── Partner resolution ────────────────────────────────────────────────

  private unique<T>(items: (T | null | undefined)[]): T[] {
    return [...new Set(items.filter((v): v is T => v != null))];
  }

  /**
   * Resolve the set of teachers (userId → name) who teach any class that the
   * given students are enrolled in. A class is matched by course + semester
   * NUMBER (not the specific offering row), so a student enrolled under a
   * different offering of the same course/year is still covered. Shared by the
   * student path (their own enrollment) and the parent path (their children's
   * enrollments).
   */
  private async teachersForStudents(
    collegeId: string,
    students: Array<{ id: string }>,
  ): Promise<Map<string, PartnerInfo>> {
    const map = new Map<string, PartnerInfo>();
    if (!students.length) return map;

    const enrollments = await this.prisma.studentEnrollment.findMany({
      where: { studentId: { in: students.map((s) => s.id) }, isActive: true },
      select: { courseId: true, semesterId: true },
    });
    const courseIds = this.unique(enrollments.map((e) => e.courseId));
    if (!courseIds.length) return map;

    const courseSemesters = await this.prisma.semester.findMany({
      where: { courseOffering: { courseId: { in: courseIds } } },
      select: { id: true, semesterNumber: true },
    });
    const numById = new Map(
      courseSemesters.map((s) => [s.id, s.semesterNumber]),
    );
    const pairs = new Set<string>();
    for (const e of enrollments) {
      const num = e.semesterId ? numById.get(e.semesterId) : undefined;
      if (num != null) pairs.add(`${e.courseId}__${num}`);
    }
    if (!pairs.size) return map;

    const offerings = await this.prisma.courseOffering.findMany({
      where: { collegeId, courseId: { in: courseIds } },
      select: { id: true, courseId: true },
    });
    const offeringCourse = new Map(offerings.map((o) => [o.id, o.courseId]));
    const offeringIds = offerings.map((o) => o.id);
    if (!offeringIds.length) return map;

    const assignments = await this.prisma.teachingAssignment.findMany({
      where: { collegeId, courseOfferingId: { in: offeringIds } },
      select: { staffId: true, courseOfferingId: true, semesterId: true },
    });
    const assignedSem = await this.prisma.semester.findMany({
      where: { id: { in: this.unique(assignments.map((a) => a.semesterId)) } },
      select: { id: true, semesterNumber: true },
    });
    const assignedNum = new Map(
      assignedSem.map((s) => [s.id, s.semesterNumber]),
    );
    const staffIds = new Set<string>();
    for (const a of assignments) {
      const cid = offeringCourse.get(a.courseOfferingId);
      const num = assignedNum.get(a.semesterId);
      if (cid && num != null && pairs.has(`${cid}__${num}`)) {
        staffIds.add(a.staffId);
      }
    }
    if (staffIds.size) {
      const staffs = await this.prisma.staff.findMany({
        where: { id: { in: [...staffIds] }, userId: { not: null } },
        select: { userId: true, name: true },
      });
      for (const t of staffs) {
        const uid = t.userId;
        if (uid && !map.has(uid)) {
          map.set(uid, { name: t.name, role: 'TEACHER' });
        }
      }
    }
    return map;
  }

  /**
   * Build the set of userIds the caller may chat with, keyed by partner userId
   * with display name + role. Returns an empty map when the caller has no
   * class links (e.g. SUPER_ADMIN) or no college.
   */
  private async buildAllowed(
    user: JwtUser,
  ): Promise<Map<string, PartnerInfo>> {
    const map = new Map<string, PartnerInfo>();
    const collegeId = user.collegeId;
    if (!collegeId) return map;

    // Teacher path: students in the classes this staff member teaches.
    // Matched by course + semester NUMBER (not the specific offering row), so
    // students enrolled under a different offering of the same course/year are
    // still included.
    const staff = await this.prisma.staff.findFirst({
      where: { userId: user.id },
      select: { id: true },
    });

    if (staff) {
      const assignments = await this.prisma.teachingAssignment.findMany({
        where: { staffId: staff.id, collegeId },
        select: { courseOfferingId: true, semesterId: true },
      });
      if (assignments.length) {
        const offeringIds = this.unique(
          assignments.map((a) => a.courseOfferingId),
        );
        const offerings = await this.prisma.courseOffering.findMany({
          where: { id: { in: offeringIds } },
          select: { id: true, courseId: true },
        });
        const offeringCourse = new Map(offerings.map((o) => [o.id, o.courseId]));
        const courseIds = this.unique(offerings.map((o) => o.courseId));

        const assignedSem = await this.prisma.semester.findMany({
          where: { id: { in: this.unique(assignments.map((a) => a.semesterId)) } },
          select: { id: true, semesterNumber: true },
        });
        const assignedNum = new Map(
          assignedSem.map((s) => [s.id, s.semesterNumber]),
        );

        // (courseId, semesterNumber) pairs the teacher is assigned to.
        const pairs = new Set<string>();
        for (const a of assignments) {
          const cid = offeringCourse.get(a.courseOfferingId);
          const num = assignedNum.get(a.semesterId);
          if (cid && num != null) pairs.add(`${cid}__${num}`);
        }

        if (courseIds.length && pairs.size) {
          const courseSemesters = await this.prisma.semester.findMany({
            where: { courseOffering: { courseId: { in: courseIds } } },
            select: { id: true, semesterNumber: true },
          });
          const numById = new Map(
            courseSemesters.map((s) => [s.id, s.semesterNumber]),
          );

          const enrollments = await this.prisma.studentEnrollment.findMany({
            where: { collegeId, isActive: true, courseId: { in: courseIds } },
            select: { studentId: true, courseId: true, semesterId: true },
          });
          const rowIds = this.unique(enrollments.map((e) => e.studentId));
          if (rowIds.length) {
            const students = await this.prisma.student.findMany({
              where: { id: { in: rowIds }, userId: { not: null } },
              select: { id: true, userId: true, name: true },
            });
            const byRow = new Map(students.map((s) => [s.id, s]));
            // Student rows that belong to a class this teacher is assigned to.
            const matchedRowIds: string[] = [];
            for (const e of enrollments) {
              const num = e.semesterId ? numById.get(e.semesterId) : undefined;
              if (num == null || !pairs.has(`${e.courseId}__${num}`)) continue;
              matchedRowIds.push(e.studentId);
              const s = byRow.get(e.studentId);
              const uid = s?.userId;
              if (!s || !uid || map.has(uid)) continue;
              map.set(uid, { name: s.name, role: 'STUDENT' });
            }

            // Parents of those students (ParentChild links + legacy parentOf),
            // so a teacher can also talk to a student's parent.
            const matchedUnique = this.unique(matchedRowIds);
            if (matchedUnique.length) {
              const parentLinks = await this.prisma.parentChild.findMany({
                where: { studentId: { in: matchedUnique } },
                select: { parentUserId: true },
              });
              const legacyParents = await this.prisma.user.findMany({
                where: { parentOf: { in: matchedUnique } },
                select: { id: true, name: true },
              });
              for (const p of legacyParents) {
                if (!map.has(p.id)) {
                  map.set(p.id, { name: p.name, role: 'PARENT' });
                }
              }
              const parentIds = this.unique(
                parentLinks.map((l) => l.parentUserId),
              ).filter((id) => !map.has(id));
              if (parentIds.length) {
                const parents = await this.prisma.user.findMany({
                  where: { id: { in: parentIds } },
                  select: { id: true, name: true },
                });
                for (const p of parents) {
                  if (!map.has(p.id)) {
                    map.set(p.id, { name: p.name, role: 'PARENT' });
                  }
                }
              }
            }
          }
        }
      }
      return map;
    }

    // Parent path: teachers of the classes any of the parent's children attend.
    // Children are resolved from ParentChild links + the legacy User.parentOf.
    const parentLinks = await this.prisma.parentChild.findMany({
      where: { parentUserId: user.id },
      select: { studentId: true },
    });
    const meUser = await this.prisma.user.findUnique({
      where: { id: user.id },
      select: { parentOf: true },
    });
    const childRowIds = this.unique([
      ...parentLinks.map((l) => l.studentId),
      ...(meUser?.parentOf ? [meUser.parentOf] : []),
    ]);
    if (childRowIds.length) {
      const teachers = await this.teachersForStudents(collegeId, [
        ...childRowIds.map((id) => ({ id })),
      ]);
      return teachers;
    }

    // Student path: teachers assigned to a class the student is enrolled in
    // (course + semester number).
    const student = await this.prisma.student.findFirst({
      where: { userId: user.id },
      select: { id: true },
    });
    if (student) {
      return this.teachersForStudents(collegeId, [{ id: student.id }]);
    }

    return map;
  }

  private async assertAllowed(user: JwtUser, partnerId: string): Promise<void> {
    const allowed = await this.buildAllowed(user);
    if (!allowed.has(partnerId)) {
      throw new ForbiddenException('You cannot chat with this user.');
    }
  }

  // ── Public API ────────────────────────────────────────────────────────

  /**
   * The users the caller may start a conversation with (teacher → their
   * assigned-class students; student → their teachers). Used by the
   * "New Message" picker so a teacher can choose a student first.
   */
  async listPartners(user: JwtUser) {
    const allowed = await this.buildAllowed(user);
    return [...allowed.entries()].map(([id, info]) => ({
      id,
      name: info.name,
      role: info.role,
    }));
  }

  /**
   * The teacher's assigned classes (grouped by course offering + semester)
   * with the students in each — used by the "New Message" screen so a teacher
   * filters by department + class instead of searching. Returns [] for
   * non-teachers.
   */
  async listClasses(user: JwtUser) {
    const collegeId = user.collegeId;
    if (!collegeId) return [];

    const staff = await this.prisma.staff.findFirst({
      where: { userId: user.id },
      select: { id: true },
    });
    if (!staff) return [];

    const assignments = await this.prisma.teachingAssignment.findMany({
      where: { staffId: staff.id, collegeId },
      select: { courseOfferingId: true, semesterId: true },
    });
    if (!assignments.length) return [];

    const offeringIds = this.unique(assignments.map((a) => a.courseOfferingId));
    const assignmentSemesterIds = this.unique(
      assignments.map((a) => a.semesterId),
    );

    const offerings = await this.prisma.courseOffering.findMany({
      where: { id: { in: offeringIds } },
      select: {
        id: true,
        courseId: true,
        course: {
          select: {
            name: true,
            code: true,
            department: { select: { name: true } },
          },
        },
      },
    });
    const offeringMap = new Map(offerings.map((o) => [o.id, o]));
    const courseIds = this.unique(offerings.map((o) => o.courseId));

    // The semester number (1..N) of each assigned semester.
    const assignedSemesters = await this.prisma.semester.findMany({
      where: { id: { in: assignmentSemesterIds } },
      select: { id: true, name: true, semesterNumber: true },
    });
    const assignedSemesterMap = new Map(
      assignedSemesters.map((s) => [s.id, s]),
    );

    // Map every semester of the relevant courses to its number, so we can
    // match a student's enrollment semester to the assigned semester number
    // even when they sit under a different course offering (e.g. year 1 vs 2).
    const courseSemesters = await this.prisma.semester.findMany({
      where: { courseOffering: { courseId: { in: courseIds } } },
      select: { id: true, semesterNumber: true },
    });
    const semesterNumberById = new Map(
      courseSemesters.map((s) => [s.id, s.semesterNumber]),
    );

    const enrollments = await this.prisma.studentEnrollment.findMany({
      where: { collegeId, isActive: true, courseId: { in: courseIds } },
      select: { studentId: true, courseId: true, semesterId: true },
    });

    const studentRowIds = this.unique(enrollments.map((e) => e.studentId));
    const students = studentRowIds.length
      ? await this.prisma.student.findMany({
          where: { id: { in: studentRowIds } },
          select: { id: true, name: true, userId: true },
        })
      : [];
    const studentMap = new Map(students.map((s) => [s.id, s]));

    // Resolve each student's parents (ParentChild links + legacy User.parentOf)
    // so a teacher can start a conversation with a student's parent directly.
    const parentLinks = studentRowIds.length
      ? await this.prisma.parentChild.findMany({
          where: { studentId: { in: studentRowIds } },
          select: { studentId: true, parentUserId: true },
        })
      : [];
    const legacyParentUsers = studentRowIds.length
      ? await this.prisma.user.findMany({
          where: { parentOf: { in: studentRowIds } },
          select: { id: true, parentOf: true },
        })
      : [];
    const parentUserIds = this.unique([
      ...parentLinks.map((l) => l.parentUserId),
      ...legacyParentUsers.map((u) => u.id),
    ]);
    const parentUsers = parentUserIds.length
      ? await this.prisma.user.findMany({
          where: { id: { in: parentUserIds } },
          select: { id: true, name: true },
        })
      : [];
    const parentNameById = new Map(parentUsers.map((u) => [u.id, u.name]));
    const parentsByStudent = new Map<
      string,
      Array<{ id: string; name: string }>
    >();
    const pushParent = (rowId: string, parentId: string) => {
      const arr = parentsByStudent.get(rowId) ?? [];
      if (arr.some((x) => x.id === parentId)) return;
      arr.push({ id: parentId, name: parentNameById.get(parentId) ?? 'Parent' });
      parentsByStudent.set(rowId, arr);
    };
    for (const l of parentLinks) pushParent(l.studentId, l.parentUserId);
    for (const u of legacyParentUsers) {
      if (u.parentOf) pushParent(u.parentOf, u.id);
    }

    // Group assignments into classes keyed by course + semester number.
    interface ClassBucket {
      key: string;
      department: string;
      courseName: string;
      courseCode: string;
      semesterId: string;
      semesterName: string;
      semesterNumber: number;
      students: Array<{
        id: string;
        name: string;
        hasAccount: boolean;
        parents: Array<{ id: string; name: string }>;
      }>;
      seen: Set<string>;
    }
    const classMap = new Map<string, ClassBucket>();

    for (const a of assignments) {
      const offering = offeringMap.get(a.courseOfferingId);
      const assignedSem = assignedSemesterMap.get(a.semesterId);
      if (!offering || !assignedSem) continue;
      const key = `${offering.courseId}__${assignedSem.semesterNumber}`;
      if (!classMap.has(key)) {
        classMap.set(key, {
          key,
          department: offering.course.department?.name ?? '',
          courseName: offering.course.name,
          courseCode: offering.course.code,
          semesterId: a.semesterId,
          semesterName: assignedSem.name,
          semesterNumber: assignedSem.semesterNumber,
          students: [],
          seen: new Set<string>(),
        });
      }
    }

    // Fill each class with students of the same course + semester number.
    for (const e of enrollments) {
      const num =
        e.semesterId != null ? semesterNumberById.get(e.semesterId) : undefined;
      if (num == null) continue;
      const bucket = classMap.get(`${e.courseId}__${num}`);
      if (!bucket) continue;
      const s = studentMap.get(e.studentId);
      if (!s) continue;
      const dedupeKey = s.userId ?? s.id;
      if (bucket.seen.has(dedupeKey)) continue;
      bucket.seen.add(dedupeKey);
      bucket.students.push({
        id: s.userId ?? '',
        name: s.name,
        hasAccount: !!s.userId,
        parents: parentsByStudent.get(s.id) ?? [],
      });
    }

    return [...classMap.values()].map((b) => ({
      key: b.key,
      department: b.department,
      courseName: b.courseName,
      courseCode: b.courseCode,
      semesterId: b.semesterId,
      semesterName: b.semesterName,
      students: b.students,
    }));
  }

  async listThreads(user: JwtUser) {
    const allowed = await this.buildAllowed(user);
    if (allowed.size === 0) return [];

    const messages = await this.prisma.chatMessage.findMany({
      where: {
        collegeId: user.collegeId,
        OR: [{ senderId: user.id }, { receiverId: user.id }],
      },
      orderBy: { createdAt: 'desc' },
    });

    const byPartner = new Map<
      string,
      { lastContent: string; lastAt: Date; unread: number }
    >();

    for (const m of messages) {
      const partnerId = m.senderId === user.id ? m.receiverId : m.senderId;
      if (!allowed.has(partnerId)) continue;
      let entry = byPartner.get(partnerId);
      if (!entry) {
        entry = { lastContent: m.content, lastAt: m.createdAt, unread: 0 };
        byPartner.set(partnerId, entry);
      }
      if (m.receiverId === user.id && m.senderId === partnerId && !m.readAt) {
        entry.unread += 1;
      }
    }

    const threads = [...byPartner.entries()].map(([partnerId, v]) => ({
      partnerId,
      name: allowed.get(partnerId)!.name,
      role: allowed.get(partnerId)!.role,
      lastMessage: v.lastContent,
      lastMessageAt: v.lastAt,
      unread: v.unread,
    }));

    threads.sort((a, b) => b.lastMessageAt.getTime() - a.lastMessageAt.getTime());
    return threads;
  }

  async listMessages(user: JwtUser, partnerId: string) {
    await this.assertAllowed(user, partnerId);
    return this.prisma.chatMessage.findMany({
      where: {
        collegeId: user.collegeId,
        OR: [
          { senderId: user.id, receiverId: partnerId },
          { senderId: partnerId, receiverId: user.id },
        ],
      },
      orderBy: { createdAt: 'asc' },
    });
  }

  async sendMessage(user: JwtUser, partnerId: string, content: string) {
    await this.assertAllowed(user, partnerId);
    return this.prisma.chatMessage.create({
      data: {
        collegeId: user.collegeId,
        senderId: user.id,
        receiverId: partnerId,
        content,
      },
    });
  }

  async markRead(user: JwtUser, partnerId: string) {
    await this.assertAllowed(user, partnerId);
    await this.prisma.chatMessage.updateMany({
      where: {
        collegeId: user.collegeId,
        senderId: partnerId,
        receiverId: user.id,
        readAt: null,
      },
      data: { readAt: new Date() },
    });
    return { ok: true };
  }

  async unreadCount(user: JwtUser) {
    const allowed = await this.buildAllowed(user);
    if (allowed.size === 0) return { count: 0 };
    const count = await this.prisma.chatMessage.count({
      where: {
        collegeId: user.collegeId,
        receiverId: user.id,
        readAt: null,
        senderId: { in: [...allowed.keys()] },
      },
    });
    return { count };
  }
}