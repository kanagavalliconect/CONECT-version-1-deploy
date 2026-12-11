import {
  BadRequestException,
  ConflictException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import * as bcrypt from 'bcrypt';
import { OtpService } from '../auth/otp.service';

@Injectable()
export class TeachersService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
    private otp: OtpService,
  ) {}

  async list(user: JwtUser, search?: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const where: any = { schoolId };
    if (search) {
      where.OR = [
        { employeeNo: { contains: search, mode: 'insensitive' } },
        { user: { name: { contains: search, mode: 'insensitive' } } },
      ];
    }
    const items = await this.prisma.teacherProfile.findMany({
      where,
      include: { user: true },
      orderBy: { createdAt: 'desc' },
    });
    return items.map((t) => ({
      id: t.id,
      userId: t.userId,
      name: t.user.name,
      email: t.user.email,
      employeeNo: t.employeeNo,
      qualification: t.qualification,
      specialization: t.specialization,
      subjects: t.subjects,
      workingHours: t.workingHours,
      status: t.status,
    }));
  }

  async detail(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = await this.prisma.teacherProfile.findFirst({
      where: { id, schoolId },
      include: { user: true },
    });
    if (!t) throw new NotFoundException('Teacher not found');
    return t;
  }

  async create(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);
    const email = body.email?.trim().toLowerCase();
    if (!email) throw new ConflictException('Email required');
    const existing = await this.prisma.user.findUnique({ where: { email } });
    if (existing) throw new ConflictException('Email already registered');
    const hashed = await bcrypt.hash(body.password || 'Welcome@123', 10);
    return this.prisma.$transaction(async (tx) => {
      const u = await tx.user.create({
        data: { email, password: hashed, name: body.name, role: 'TEACHER', schoolId },
      });
      const profile = await tx.teacherProfile.create({
        data: {
          schoolId,
          userId: u.id,
          employeeNo: body.employeeNo,
          qualification: body.qualification ?? null,
          specialization: body.specialization ?? null,
          joiningDate: body.joiningDate ? new Date(body.joiningDate) : null,
          subjects: body.subjects ?? [],
          classRoomIds: body.classRoomIds ?? [],
        },
      });
      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'teacher.created',
          targetType: 'TeacherProfile',
          targetId: profile.id,
        },
      });
      return { id: profile.id, userId: u.id };
    });
  }

  async update(user: JwtUser, id: string, body: any) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = await this.prisma.teacherProfile.findFirst({ where: { id, schoolId }, include: { user: true } });
    if (!t) throw new NotFoundException('Teacher not found');
    const userData: Record<string, any> = {};
    if (body.name !== undefined) {
      const name = String(body.name).trim();
      if (!name) throw new BadRequestException('Name cannot be empty');
      userData.name = name;
    }
    let emailChanged = false;
    if (body.email !== undefined) {
      const email = String(body.email).trim().toLowerCase();
      if (!email || !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(email)) {
        throw new BadRequestException('Enter a valid email address');
      }
      if (email !== t.user.email.toLowerCase()) {
        const existing = await this.prisma.user.findUnique({ where: { email } });
        if (existing) throw new ConflictException('Email already registered');
        userData.email = email;
        userData.refreshToken = null;
        emailChanged = true;
      }
    }
    if (body.phone !== undefined) userData.phone = body.phone?.toString().trim() || null;
    const employeeNo = body.employeeNo === undefined ? undefined : String(body.employeeNo).trim();
    if (employeeNo !== undefined) {
      if (!employeeNo) throw new BadRequestException('Employee number cannot be empty');
      const duplicate = await this.prisma.teacherProfile.findFirst({
        where: { schoolId, id: { not: id }, employeeNo }, select: { id: true },
      });
      if (duplicate) throw new ConflictException('Employee number is already in use');
    }
    let joiningDate: Date | null | undefined;
    if (body.joiningDate !== undefined) {
      joiningDate = body.joiningDate ? new Date(body.joiningDate) : null;
      if (joiningDate && Number.isNaN(joiningDate.getTime())) {
        throw new BadRequestException('Enter a valid joining date');
      }
    }
    let classRoomIds: string[] | undefined;
    if (body.classRoomIds !== undefined) {
      if (!Array.isArray(body.classRoomIds)) throw new BadRequestException('Classes must be a list');
      const requestedClassIds = body.classRoomIds
        .map((value: unknown) => String(value).trim())
        .filter((value: string) => Boolean(value));
      classRoomIds = [...new Set<string>(requestedClassIds)];
      const validClasses = await this.prisma.classRoom.count({ where: { schoolId, id: { in: classRoomIds } } });
      if (validClasses !== classRoomIds.length) throw new BadRequestException('One or more selected classes are not in this school');
    }
    if (body.subjects !== undefined && !Array.isArray(body.subjects)) {
      throw new BadRequestException('Subjects must be a list');
    }
    return this.prisma.$transaction(async (tx) => {
      if (Object.keys(userData).length) await tx.user.update({ where: { id: t.userId }, data: userData });
      const updated = await tx.teacherProfile.update({
        where: { id },
        data: {
          ...(employeeNo !== undefined && { employeeNo }),
          ...(body.qualification !== undefined && { qualification: body.qualification }),
          ...(body.specialization !== undefined && { specialization: body.specialization }),
          ...(body.subjects !== undefined && { subjects: body.subjects.map((s: unknown) => String(s).trim()).filter(Boolean) }),
          ...(classRoomIds !== undefined && { classRoomIds }),
          ...(joiningDate !== undefined && { joiningDate }),
          ...(body.workingHours !== undefined && { workingHours: body.workingHours }),
          ...(body.documents !== undefined && { documents: body.documents }),
          ...(body.status && { status: body.status }),
        },
      });
      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'teacher.updated',
          targetType: 'TeacherProfile',
          targetId: id,
          details: `Updated teacher ${userData.name ?? t.user.name}${emailChanged ? ' and email' : ''}`,
          metadata: { schoolId, changedFields: [...Object.keys(userData), ...Object.keys(body).filter((key) => key !== 'name' && key !== 'email')] },
        },
      });
      return updated;
    });
  }

  async resetPassword(user: JwtUser, id: string, newPassword: string) {
    if (typeof newPassword !== 'string' || newPassword.length < 8) {
      throw new BadRequestException('Password must be at least 8 characters');
    }
    const { schoolId } = this.schoolScope.scope(user);
    const teacher = await this.prisma.teacherProfile.findFirst({
      where: { id, schoolId, status: 'ACTIVE' },
      include: { user: { select: { id: true, email: true, name: true, status: true } } },
    });
    if (!teacher) throw new NotFoundException('Active teacher not found');
    if (teacher.user.status !== 'ACTIVE') throw new ConflictException('Teacher account is not active');
    const hashedPassword = await bcrypt.hash(newPassword, 10);
    await this.prisma.$transaction(async (tx) => {
      await tx.user.update({
        where: { id: teacher.user.id },
        data: { password: hashedPassword, refreshToken: null },
      });
      await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'teacher.password_reset_by_admin',
          targetType: 'TeacherProfile',
          targetId: teacher.id,
          details: `Admin reset password for teacher ${teacher.user.name}`,
          metadata: { schoolId, teacherEmail: teacher.user.email },
        },
      });
    });
    await Promise.all([
      this.otp.delete(`otp:TEACHER:${teacher.user.email.trim().toLowerCase()}`),
      this.otp.deleteResetToken(`reset:${teacher.user.id}`),
    ]);
    return { message: 'Teacher password has been reset' };
  }

  async archive(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = await this.prisma.teacherProfile.findFirst({ where: { id, schoolId } });
    if (!t) throw new NotFoundException('Teacher not found');
    return this.prisma.teacherProfile.update({
      where: { id },
      data: { status: 'INACTIVE' },
    });
  }

  async replace(user: JwtUser, oldTeacherProfileId: string, newTeacherProfileId: string) {
    const { schoolId } = this.schoolScope.scope(user);
    if (!newTeacherProfileId?.trim()) {
      throw new BadRequestException('Select the replacement teacher');
    }
    if (oldTeacherProfileId === newTeacherProfileId) {
      throw new BadRequestException('Choose a different replacement teacher');
    }

    return this.prisma.$transaction(async (tx) => {
      const [oldTeacher, newTeacher, admin] = await Promise.all([
        tx.teacherProfile.findFirst({
          where: { id: oldTeacherProfileId, schoolId },
          include: { user: { select: { id: true, name: true, email: true, status: true } } },
        }),
        tx.teacherProfile.findFirst({
          where: { id: newTeacherProfileId, schoolId },
          include: { user: { select: { id: true, name: true, email: true, status: true } } },
        }),
        tx.user.findUnique({
          where: { id: user.id },
          select: { id: true, name: true, email: true },
        }),
      ]);

      if (!oldTeacher || !newTeacher) {
        throw new NotFoundException('Both teachers must belong to this school');
      }
      if (oldTeacher.status !== 'ACTIVE' || oldTeacher.user.status === 'BLOCKED') {
        throw new ConflictException('The teacher being replaced is not active');
      }
      if (newTeacher.status !== 'ACTIVE' || newTeacher.user.status === 'BLOCKED') {
        throw new ConflictException('The replacement teacher must be active');
      }
      if (oldTeacher.userId === newTeacher.userId) {
        throw new BadRequestException('Choose a different replacement teacher');
      }

      const now = new Date();
      const oldUserId = oldTeacher.userId;
      const newUserId = newTeacher.userId;
      const [profileClassRows, classTeacherRows, subjectRows, legacyTimetables, allPlans, pendingExams, pendingHomework] =
        await Promise.all([
          tx.classRoom.findMany({
            where: { schoolId, id: { in: oldTeacher.classRoomIds } },
            select: { id: true },
          }),
          tx.classRoom.findMany({
            where: { schoolId, classTeacherId: oldUserId },
            select: { id: true },
          }),
          tx.classSubject.findMany({
            where: { teacherProfileId: oldTeacher.id, classRoom: { schoolId } },
            select: { classRoomId: true },
          }),
          tx.timetable.findMany({
            where: { schoolId, teacherId: oldUserId },
            select: { classRoomId: true },
          }),
          tx.timetablePlan.findMany({
            where: { schoolId, status: { in: ['DRAFT', 'PUBLISHED'] } },
            select: { id: true, classRoomId: true, allocations: true },
          }),
          tx.examSubject.findMany({
            where: {
              teacherId: oldUserId,
              status: { in: ['DRAFT', 'RETURNED'] },
              exam: { schoolId, published: false },
            },
            select: { id: true, classRoomId: true },
          }),
          tx.homeworkAssignment.findMany({
            where: {
              schoolId,
              AND: [
                {
                  OR: [
                    { assignedTeacherId: oldUserId },
                    { assignedTeacherId: null, teacherId: oldUserId },
                  ],
                },
                {
                  OR: [
                    { dueDate: { gte: now } },
                    { submissions: { some: { status: 'SUBMITTED', reviewedAt: null } } },
                  ],
                },
              ],
            },
            select: { id: true, classRoomId: true },
          }),
        ]);

      const plansWithOldTeacher = allPlans.filter((plan) =>
        (Array.isArray(plan.allocations) ? plan.allocations : []).some(
          (allocation: any) => allocation?.teacherId === oldUserId,
        ),
      );
      const classRoomIds = [...new Set([
        ...profileClassRows.map((item) => item.id),
        ...classTeacherRows.map((item) => item.id),
        ...subjectRows.map((item) => item.classRoomId),
        ...legacyTimetables.map((item) => item.classRoomId),
        ...plansWithOldTeacher.map((item) => item.classRoomId),
        ...pendingExams.map((item) => item.classRoomId),
        ...pendingHomework.map((item) => item.classRoomId),
      ])];
      const subjects = [...new Set([...newTeacher.subjects, ...oldTeacher.subjects])];

      const [classTeachers, classSubjects, timetableRows] = await Promise.all([
        tx.classRoom.updateMany({
          where: { schoolId, classTeacherId: oldUserId },
          data: { classTeacherId: newUserId },
        }),
        tx.classSubject.updateMany({
          where: { teacherProfileId: oldTeacher.id, classRoom: { schoolId } },
          data: { teacherProfileId: newTeacher.id },
        }),
        tx.timetable.updateMany({
          where: { schoolId, teacherId: oldUserId },
          data: { teacherId: newUserId },
        }),
      ]);

      let timetablePlanAllocations = 0;
      const updatedPlanIds: string[] = [];
      for (const plan of plansWithOldTeacher) {
        const allocations = (Array.isArray(plan.allocations) ? plan.allocations : []).map(
          (allocation: any) => {
            if (allocation?.teacherId !== oldUserId) return allocation;
            timetablePlanAllocations += 1;
            return { ...allocation, teacherId: newUserId };
          },
        );
        await tx.timetablePlan.update({
          where: { id: plan.id },
          data: { allocations },
        });
        updatedPlanIds.push(plan.id);
      }

      const transferredExamSubjects = pendingExams.length
        ? await tx.examSubject.updateMany({
            where: { id: { in: pendingExams.map((item) => item.id) } },
            data: { teacherId: newUserId },
          })
        : { count: 0 };
      const transferredHomework = pendingHomework.length
        ? await tx.homeworkAssignment.updateMany({
            where: { id: { in: pendingHomework.map((item) => item.id) } },
            data: { assignedTeacherId: newUserId },
          })
        : { count: 0 };

      const pendingSubmissionIds = pendingHomework.length
        ? (await tx.homeworkSubmission.findMany({
            where: {
              assignmentId: { in: pendingHomework.map((item) => item.id) },
              status: 'SUBMITTED',
              reviewedAt: null,
            },
            select: { id: true },
          })).map((item) => item.id)
        : [];

      await tx.teacherProfile.update({
        where: { id: newTeacher.id },
        data: { classRoomIds, subjects },
      });
      await tx.teacherProfile.update({
        where: { id: oldTeacher.id },
        data: { classRoomIds: [], subjects: [], status: 'INACTIVE' },
      });
      await tx.user.update({
        where: { id: oldUserId },
        data: { status: 'BLOCKED', refreshToken: null },
      });

      const metadata = {
        schoolId,
        transferredAt: now.toISOString(),
        oldTeacher: {
          profileId: oldTeacher.id,
          userId: oldUserId,
          name: oldTeacher.user.name,
          email: oldTeacher.user.email,
        },
        newTeacher: {
          profileId: newTeacher.id,
          userId: newUserId,
          name: newTeacher.user.name,
          email: newTeacher.user.email,
        },
        admin: {
          id: admin?.id ?? user.id,
          name: admin?.name ?? user.name ?? 'Admin',
          email: admin?.email ?? user.email ?? null,
        },
        transferred: {
          classRoomIds,
          classTeacherAssignments: classTeachers.count,
          subjectAssignments: classSubjects.count,
          legacyTimetableRows: timetableRows.count,
          timetablePlanIds: updatedPlanIds,
          timetablePlanAllocations,
          pendingExamSubjectIds: pendingExams.map((item) => item.id),
          pendingHomeworkAssignmentIds: pendingHomework.map((item) => item.id),
          pendingHomeworkSubmissionIds: pendingSubmissionIds,
        },
      };
      const log = await tx.auditLog.create({
        data: {
          actorId: user.id,
          action: 'teacher.replaced',
          entity: schoolId,
          entityId: oldTeacher.id,
          details: `${oldTeacher.user.name} replaced by ${newTeacher.user.name}`,
          targetType: 'TeacherTransfer',
          targetId: oldTeacher.id,
          metadata,
        },
      });

      return {
        transferId: log.id,
        transferredAt: log.createdAt,
        oldTeacher: metadata.oldTeacher,
        newTeacher: metadata.newTeacher,
        transferred: {
          classes: classRoomIds.length,
          classTeacherAssignments: classTeachers.count,
          subjectAssignments: classSubjects.count,
          timetableRows: timetableRows.count,
          timetablePlanAllocations,
          examSubjects: transferredExamSubjects.count,
          homeworkAssignments: transferredHomework.count,
          pendingReviews: pendingSubmissionIds.length,
        },
        oldTeacherAccount: 'BLOCKED',
      };
    });
  }

  async transferHistory(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const items = await this.prisma.auditLog.findMany({
      where: {
        action: 'teacher.replaced',
        entity: schoolId,
        targetType: 'TeacherTransfer',
      },
      orderBy: { createdAt: 'desc' },
      select: { id: true, details: true, actorId: true, metadata: true, createdAt: true },
    });
    return items.map((item) => ({
      id: item.id,
      details: item.details,
      actorId: item.actorId,
      metadata: item.metadata,
      createdAt: item.createdAt,
    }));
  }

  private uniqueAttendanceByDay<T extends { date: Date; createdAt: Date }>(records: T[]) {
    const byDay = new Map<string, T>();
    for (const record of records) {
      const day = record.date.toISOString().slice(0, 10);
      const current = byDay.get(day);
      if (!current || record.createdAt > current.createdAt) byDay.set(day, record);
    }
    return [...byDay.values()];
  }

  private countsAsAttended(status: string) {
    return status === 'PRESENT' || status === 'LATE';
  }

  // ── INDIVIDUAL PERFORMANCE ────────────────────────────
  async performance(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = await this.prisma.teacherProfile.findFirst({
      where: { id, schoolId },
      include: { user: true },
    });
    if (!t) throw new NotFoundException('Teacher not found');

    const today = new Date();
    const attendanceStart = new Date(today);
    attendanceStart.setDate(attendanceStart.getDate() - 89);
    attendanceStart.setHours(0, 0, 0, 0);
    const attendanceEnd = new Date(today);
    attendanceEnd.setDate(attendanceEnd.getDate() + 1);
    attendanceEnd.setHours(0, 0, 0, 0);
    const attendance = this.uniqueAttendanceByDay(
      await this.prisma.teacherAttendance.findMany({
        where: {
          schoolId,
          teacherId: t.userId,
          date: { gte: attendanceStart, lt: attendanceEnd },
        },
      }),
    );
    const present = attendance.filter((a) => a.status === 'PRESENT').length;
    const late = attendance.filter((a) => a.status === 'LATE').length;
    const attended = attendance.filter((a) => this.countsAsAttended(a.status)).length;
    const attendancePercent = attendance.length
      ? Math.round((attended / attendance.length) * 100)
      : 0;

    const classRoomIds = [...new Set(t.classRoomIds)];
    const [classes, timetableCount] = await Promise.all([
      this.prisma.classRoom.findMany({
        where: { schoolId, id: { in: classRoomIds } },
        select: { id: true, name: true, section: true },
        orderBy: [{ name: 'asc' }, { section: 'asc' }],
      }),
      this.prisma.timetable.count({ where: { schoolId, teacherId: t.userId } }),
    ]);

    // Attribute exam marks only to subjects explicitly assigned to this teacher.
    const assignments = classes.length
      ? await this.prisma.examSubject.findMany({
          where: {
            teacherId: t.userId,
            classRoomId: { in: classes.map((classRoom) => classRoom.id) },
            exam: { is: { schoolId, published: true } },
          },
          include: {
            exam: { select: { id: true, name: true, startDate: true } },
            classRoom: { select: { id: true, name: true, section: true } },
          },
        })
      : [];
    const examGroups = new Map<
      string,
      {
        examId: string;
        examName: string;
        startDate: Date;
        classRoomId: string;
        classLabel: string;
        subjects: Set<string>;
      }
    >();
    for (const assignment of assignments) {
      const key = `${assignment.examId}:${assignment.classRoomId}`;
      const group = examGroups.get(key) ?? {
        examId: assignment.exam.id,
        examName: assignment.exam.name,
        startDate: assignment.exam.startDate,
        classRoomId: assignment.classRoom.id,
        classLabel: `${assignment.classRoom.name}-${assignment.classRoom.section}`,
        subjects: new Set<string>(),
      };
      group.subjects.add(assignment.subjectName.trim());
      examGroups.set(key, group);
    }
    const latestExamGroups = [...examGroups.values()]
      .sort((a, b) => b.startDate.getTime() - a.startDate.getTime() ||
          a.classLabel.localeCompare(b.classLabel))
      .slice(0, 6);
    const examResultSummaries = (
      await Promise.all(
        latestExamGroups.map(async (group) => {
          const students = await this.prisma.studentProfile.findMany({
            where: { schoolId, classRoomId: group.classRoomId },
            select: { id: true },
          });
          if (!students.length || !group.subjects.size) return null;
          const marks = await this.prisma.examMark.findMany({
            where: {
              examId: group.examId,
              studentId: { in: students.map((student) => student.id) },
              subject: { in: [...group.subjects] },
            },
          });
          if (!marks.length) return null;
          const total = marks.reduce((sum, mark) => sum + mark.marksObtained, 0);
          const max = marks.reduce((sum, mark) => sum + mark.maxMarks, 0);
          return {
            examId: group.examId,
            examName: group.examName,
            classLabel: group.classLabel,
            averagePercent: max > 0 ? Math.round((total / max) * 100) : 0,
            studentsEvaluated: new Set(marks.map((mark) => mark.studentId)).size,
          };
        }),
      )
    ).filter((summary): summary is NonNullable<typeof summary> => summary !== null);

    const trendStart = new Date(today.getFullYear(), today.getMonth() - 5, 1);
    const trendEnd = new Date(today.getFullYear(), today.getMonth() + 1, 1);
    const trendRecords = this.uniqueAttendanceByDay(
      await this.prisma.teacherAttendance.findMany({
        where: {
          schoolId,
          teacherId: t.userId,
          date: { gte: trendStart, lt: trendEnd },
        },
      }),
    );
    const monthlyTrend = Array.from({ length: 6 }, (_, index) => {
      const monthDate = new Date(today.getFullYear(), today.getMonth() - 5 + index, 1);
      const key = `${monthDate.getFullYear()}-${String(monthDate.getMonth() + 1).padStart(2, '0')}`;
      const rows = trendRecords.filter(
        (record) => `${record.date.getFullYear()}-${String(record.date.getMonth() + 1).padStart(2, '0')}` === key,
      );
      const attendedDays = rows.filter((record) => this.countsAsAttended(record.status)).length;
      return {
        month: key,
        totalDays: rows.length,
        attendancePercent: rows.length ? Math.round((attendedDays / rows.length) * 100) : 0,
      };
    });

    const subjects = [...new Set(t.subjects.map((subject) => subject.trim()).filter(Boolean))];
    return {
      teacher: {
        id: t.id,
        name: t.user.name,
        employeeNo: t.employeeNo,
        specialization: t.specialization,
      },
      attendancePercent,
      totalDays: attendance.length,
      presentDays: present,
      lateDays: late,
      subjects,
      classes: classes.map((c) => ({ id: c.id, label: `${c.name}-${c.section}` })),
      workload: {
        classesCount: classes.length,
        timetablePeriods: timetableCount,
        subjectsCount: subjects.length,
      },
      examResults: examResultSummaries,
      monthlyTrend,
    };
  }

  // ── SCHOOL-WIDE PERFORMANCE DASHBOARD ─────────────────
  async performanceDashboard(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const today = new Date();
    const ninetyDaysAgo = new Date(today);
    ninetyDaysAgo.setDate(ninetyDaysAgo.getDate() - 89);
    ninetyDaysAgo.setHours(0, 0, 0, 0);
    const tomorrow = new Date(today);
    tomorrow.setDate(tomorrow.getDate() + 1);
    tomorrow.setHours(0, 0, 0, 0);

    const teachers = await this.prisma.teacherProfile.findMany({
      where: { schoolId, status: 'ACTIVE' },
      include: { user: true },
      orderBy: [{ employeeNo: 'asc' }, { id: 'asc' }],
    });
    const teacherIds = [...new Set(teachers.map((teacher) => teacher.userId))];
    const classRoomIds = [...new Set(teachers.flatMap((teacher) => teacher.classRoomIds))];
    const [attendanceRows, timetables, classes] = await Promise.all([
      teacherIds.length
        ? this.prisma.teacherAttendance.findMany({
            where: {
              schoolId,
              teacherId: { in: teacherIds },
              date: { gte: ninetyDaysAgo, lt: tomorrow },
            },
          })
        : Promise.resolve([]),
      teacherIds.length
        ? this.prisma.timetable.findMany({
            where: { schoolId, teacherId: { in: teacherIds } },
            select: { id: true, teacherId: true },
          })
        : Promise.resolve([]),
      classRoomIds.length
        ? this.prisma.classRoom.findMany({
            where: { schoolId, id: { in: classRoomIds } },
            select: { id: true },
          })
        : Promise.resolve([]),
    ]);
    const attendanceByTeacher = new Map<string, typeof attendanceRows>();
    for (const row of attendanceRows) {
      const group = attendanceByTeacher.get(row.teacherId) ?? [];
      group.push(row);
      attendanceByTeacher.set(row.teacherId, group);
    }
    const periodsByTeacher = new Map<string, Set<string>>();
    for (const row of timetables) {
      if (!row.teacherId) continue;
      const periods = periodsByTeacher.get(row.teacherId) ?? new Set<string>();
      periods.add(row.id);
      periodsByTeacher.set(row.teacherId, periods);
    }
    const validClassIds = new Set(classes.map((room) => room.id));
    const stats = teachers.map((teacher) => {
      const attendance = this.uniqueAttendanceByDay(
        attendanceByTeacher.get(teacher.userId) ?? [],
      );
      const attendedDays = attendance.filter((row) => this.countsAsAttended(row.status)).length;
      const subjects = new Set(
        teacher.subjects.map((subject) => subject.trim()).filter(Boolean),
      );
      const assignedClasses = new Set(
        teacher.classRoomIds.filter((classRoomId) => validClassIds.has(classRoomId)),
      );
      return {
        id: teacher.id,
        name: teacher.user.name,
        employeeNo: teacher.employeeNo,
        specialization: teacher.specialization,
        attendancePercent: attendance.length
          ? Math.round((attendedDays / attendance.length) * 100)
          : 0,
        totalDays: attendance.length,
        classesCount: assignedClasses.size,
        subjectsCount: subjects.size,
        timetablePeriods: periodsByTeacher.get(teacher.userId)?.size ?? 0,
      };
    });
    stats.sort((a, b) =>
      Number(b.totalDays > 0) - Number(a.totalDays > 0) ||
      b.attendancePercent - a.attendancePercent ||
      a.name.localeCompare(b.name) ||
      a.employeeNo.localeCompare(b.employeeNo),
    );

    // Weight the school rate by recorded days, instead of averaging teachers equally.
    const uniqueAttendance = teacherIds.flatMap((teacherId) =>
      this.uniqueAttendanceByDay(attendanceByTeacher.get(teacherId) ?? []),
    );
    const countedTeacherRecords = uniqueAttendance.length;
    const attendedTeacherRecords = uniqueAttendance.filter((row) =>
      this.countsAsAttended(row.status),
    ).length;
    const schoolAvg = countedTeacherRecords
      ? Math.round((attendedTeacherRecords / countedTeacherRecords) * 100)
      : 0;
    return {
      schoolAverageAttendance: schoolAvg,
      totalTeachers: teachers.length,
      totalAttendanceDays: countedTeacherRecords,
      stats,
    };
  }

  // ── CLASS RESULT ANALYSIS ─────────────────────────────
  async classResults(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    const result = await Promise.all(
      classes.map(async (c) => {
        const exams = await this.prisma.exam.findMany({
          where: { schoolId, classRoomId: c.id, published: true },
          orderBy: { startDate: 'desc' },
          take: 5,
        });

        const examAverages = await Promise.all(
          exams.map(async (e) => {
            const marks = await this.prisma.examMark.findMany({
              where: { examId: e.id },
            });
            const total = marks.reduce((s, m) => s + m.marksObtained, 0);
            const max = marks.reduce((s, m) => s + m.maxMarks, 0);
            return {
              examId: e.id,
              name: e.name,
              averagePercent: max > 0 ? Math.round((total / max) * 100) : 0,
            };
          }),
        );

        const overall =
          examAverages.length > 0
            ? Math.round(
                examAverages.reduce((s, x) => s + x.averagePercent, 0) /
                  examAverages.length,
              )
            : 0;

        return {
          classId: c.id,
          classLabel: `${c.name}-${c.section}`,
          overallPercent: overall,
          exams: examAverages,
        };
      }),
    );

    return { classes: result };
  }

  // ── MONTHLY PERFORMANCE REPORT ────────────────────────
  async monthlyPerformance(user: JwtUser, monthStr: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const parsedMonth = /^(\d{4})-(0[1-9]|1[0-2])$/.exec(monthStr || '');
    const now = new Date();
    const year = parsedMonth ? Number(parsedMonth[1]) : now.getFullYear();
    const month = parsedMonth ? Number(parsedMonth[2]) : now.getMonth() + 1;
    const start = new Date(year, month - 1, 1);
    const end = new Date(start.getFullYear(), start.getMonth() + 1, 1);

    const teachers = await this.prisma.teacherProfile.findMany({
      where: { schoolId, status: 'ACTIVE' },
      include: { user: true },
      orderBy: [{ employeeNo: 'asc' }, { id: 'asc' }],
    });
    const teacherIds = [...new Set(teachers.map((teacher) => teacher.userId))];
    const attendance = teacherIds.length
      ? await this.prisma.teacherAttendance.findMany({
          where: { schoolId, teacherId: { in: teacherIds }, date: { gte: start, lt: end } },
        })
      : [];
    const attendanceByTeacher = new Map<string, typeof attendance>();
    for (const record of attendance) {
      const group = attendanceByTeacher.get(record.teacherId) ?? [];
      group.push(record);
      attendanceByTeacher.set(record.teacherId, group);
    }
    const rows = teachers.map((teacher) => {
      const records = this.uniqueAttendanceByDay(attendanceByTeacher.get(teacher.userId) ?? []);
      const present = records.filter((record) => record.status === 'PRESENT').length;
      const late = records.filter((record) => record.status === 'LATE').length;
      const absent = records.filter((record) => record.status === 'ABSENT').length;
      const attended = records.filter((record) => this.countsAsAttended(record.status)).length;
      return {
        teacherId: teacher.id,
        name: teacher.user.name,
        employeeNo: teacher.employeeNo,
        totalDays: records.length,
        present,
        late,
        absent,
        percent: records.length ? Math.round((attended / records.length) * 100) : 0,
      };
    });

    return {
      month: `${start.getFullYear()}-${String(start.getMonth() + 1).padStart(2, '0')}`,
      rows,
    };
  }
}
