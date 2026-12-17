import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { HomeworkStatus, SubmissionStatus } from '@prisma/client';
import {
  CreateHomeworkDto,
  UpdateHomeworkDto,
  SubmitHomeworkDto,
  GradeSubmissionDto,
} from './dto/homework.dto';

@Injectable()
export class HomeworkService {
  constructor(private prisma: PrismaService) {}

  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN' && override) return override;
    if (!user.collegeId)
      throw new ForbiddenException('No college context on token');
    if (
      user.role !== 'SUPER_ADMIN' &&
      override &&
      override !== user.collegeId
    ) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return user.collegeId;
  }

  private isAdmin(user: JwtUser) {
    return user.role === 'SUPER_ADMIN' || user.role === 'COLLEGE_ADMIN';
  }

  private async staffIdForUser(userId: string): Promise<string | null> {
    const staff = await this.prisma.staff.findFirst({
      where: { userId },
      select: { id: true },
    });
    return staff?.id ?? null;
  }

  private async studentIdForUser(userId: string): Promise<string | null> {
    const student = await this.prisma.student.findFirst({
      where: { userId },
      select: { id: true },
    });
    return student?.id ?? null;
  }

  /** Teacher may only assign homework to subjects they teach for the offering/semester. */
  private async assertTeacherAssigned(
    user: JwtUser,
    collegeId: string,
    courseOfferingId: string,
    semesterId: string,
    subjectId: string,
  ): Promise<string> {
    const staffId = await this.staffIdForUser(user.id);
    if (!staffId) throw new ForbiddenException('No staff record for this user');
    const assigned = await this.prisma.teachingAssignment.findFirst({
      where: { staffId, collegeId, courseOfferingId, semesterId, subjectId },
      select: { id: true },
    });
    if (!assigned) {
      throw new ForbiddenException(
        'You can only assign homework to your assigned classes and subjects',
      );
    }
    return staffId;
  }

  private async assertOfferingSemesterSubject(
    collegeId: string,
    courseOfferingId: string,
    semesterId: string,
    subjectId: string,
  ) {
    const offering = await this.prisma.courseOffering.findFirst({
      where: { id: courseOfferingId, collegeId },
      select: { id: true },
    });
    if (!offering)
      throw new NotFoundException('Course offering not found in this college');
    const semester = await this.prisma.semester.findFirst({
      where: { id: semesterId, collegeId, courseOfferingId },
      select: { id: true },
    });
    if (!semester)
      throw new NotFoundException('Semester not found for this offering');
    const subject = await this.prisma.subject.findFirst({
      where: { id: subjectId, collegeId },
      select: { id: true },
    });
    if (!subject)
      throw new NotFoundException('Subject not found in this college');
  }

  private async assertCanManage(user: JwtUser, hw: any): Promise<void> {
    if (user.role === 'SUPER_ADMIN') return;
    // College admins manage homework within their own college (hw is already
    // college-scoped by the caller).
    if (user.role === 'COLLEGE_ADMIN') return;
    if (user.role === 'COLLEGE_FACULTY') {
      const staffId = await this.staffIdForUser(user.id);
      if (staffId && hw.teacherId === staffId) return;
    }
    throw new ForbiddenException(
      'Only the assigned teacher can manage this homework',
    );
  }

  // ── MY TEACHING ASSIGNMENTS (teacher) ────────────────────────────────────────
  async myAssignments(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    // College admin / super admin can assign to any class in the college
    const isAdmin = user.role === 'SUPER_ADMIN' || user.role === 'COLLEGE_ADMIN';
    if (isAdmin) {
      const offerings = await this.prisma.courseOffering.findMany({
        where: { collegeId },
        include: {
          course: { select: { name: true } },
          courseSubjects: {
            include: {
              semester: { select: { id: true, name: true, semesterNumber: true } },
              subject: { select: { id: true, name: true } },
            },
          },
        },
        orderBy: { createdAt: 'desc' },
      });
      const rows: any[] = [];
      for (const o of offerings) {
        for (const cs of (o.courseSubjects ?? [])) {
          rows.push({
            courseOfferingId: o.id,
            semesterId: cs.semesterId,
            subjectId: cs.subjectId,
            courseName: o.course?.name ?? '',
            semesterName: cs.semester?.name ?? `Semester ${cs.semester?.semesterNumber ?? ''}`,
            subjectName: cs.subject?.name ?? '',
          });
        }
      }
      return rows;
    }

    const staffId = await this.staffIdForUser(user.id);
    if (!staffId) return [];
    const rows = await this.prisma.teachingAssignment.findMany({
      where: { staffId, collegeId },
      include: {
        courseOffering: { include: { course: { select: { name: true } } } },
        semester: { select: { name: true, semesterNumber: true } },
        subject: { select: { name: true } },
      },
      orderBy: { createdAt: 'asc' },
    });
    return rows.map((r) => ({
      courseOfferingId: r.courseOfferingId,
      semesterId: r.semesterId,
      subjectId: r.subjectId,
      courseName: r.courseOffering.course?.name ?? '',
      semesterName:
        r.semester?.name ?? `Semester ${r.semester?.semesterNumber ?? ''}`,
      subjectName: r.subject?.name ?? '',
    }));
  }

  // ── CREATE ────────────────────────────────────────────────────────────────
  async create(
    user: JwtUser,
    dto: CreateHomeworkDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    await this.assertOfferingSemesterSubject(
      collegeId,
      dto.courseOfferingId,
      dto.semesterId,
      dto.subjectId,
    );

    let teacherId: string;
    if (user.role === 'COLLEGE_FACULTY') {
      teacherId = await this.assertTeacherAssigned(
        user,
        collegeId,
        dto.courseOfferingId,
        dto.semesterId,
        dto.subjectId,
      );
    } else {
      teacherId = (await this.staffIdForUser(user.id)) ?? user.id;
    }

    const due = new Date(dto.dueDate);
    if (isNaN(due.getTime())) throw new BadRequestException('Invalid dueDate');
    const close = dto.closeAt ? new Date(dto.closeAt) : null;

    const created = await this.prisma.homework.create({
      data: {
        collegeId,
        courseOfferingId: dto.courseOfferingId,
        semesterId: dto.semesterId,
        subjectId: dto.subjectId,
        teacherId,
        title: dto.title,
        description: dto.description,
        instructions: dto.instructions ?? null,
        dueDate: due,
        closeAt: close,
        allowLate: dto.allowLate ?? true,
        latePenaltyPercent: dto.latePenaltyPercent ?? 10,
        maxResubmits: dto.maxResubmits ?? 1,
        status: (dto.status as HomeworkStatus) ?? HomeworkStatus.PUBLISHED,
        attachmentUrls: dto.attachmentUrls ?? [],
      },
    });
    return this.serialize(
      created,
      await this.subjectName(collegeId, created.subjectId),
    );
  }

  // ── LIST ──────────────────────────────────────────────────────────────────
  async list(
    user: JwtUser,
    query?: {
      overrideCollegeId?: string;
      courseOfferingId?: string;
      semesterId?: string;
      subjectId?: string;
      status?: string;
      page?: number;
      take?: number;
    },
  ) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);
    const page = Math.max(query?.page ?? 1, 1);
    const take = Math.min(Math.max(query?.take ?? 20, 1), 100);
    const skip = (page - 1) * take;

    const where: any = { collegeId };
    if (query?.courseOfferingId)
      where.courseOfferingId = query.courseOfferingId;
    if (query?.semesterId) where.semesterId = query.semesterId;
    if (query?.subjectId) where.subjectId = query.subjectId;
    if (query?.status) where.status = query.status;

    if (user.role === 'COLLEGE_FACULTY') {
      const staffId = await this.staffIdForUser(user.id);
      if (!staffId)
        return { data: [], meta: { total: 0, page, take, totalPages: 0 } };
      where.teacherId = staffId;
    } else if (user.role === 'COLLEGE_STUDENT' || user.role === 'STUDENT') {
      const sid = await this.studentIdForUser(user.id);
      if (!sid)
        return { data: [], meta: { total: 0, page, take, totalPages: 0 } };
      const enrollments = await this.prisma.studentEnrollment.findMany({
        where: { studentId: sid, collegeId, isActive: true },
        select: { semesterId: true },
      });
      const semIds = enrollments
        .map((e) => e.semesterId)
        .filter((x): x is string => !!x);
      if (semIds.length === 0) {
        return { data: [], meta: { total: 0, page, take, totalPages: 0 } };
      }
      where.semesterId = { in: semIds };
      where.status = { in: [HomeworkStatus.PUBLISHED, HomeworkStatus.CLOSED] };
    }

    const [rows, total] = await Promise.all([
      this.prisma.homework.findMany({
        where,
        orderBy: { dueDate: 'desc' },
        skip,
        take,
      }),
      this.prisma.homework.count({ where }),
    ]);

    const subjIds = Array.from(new Set(rows.map((r) => r.subjectId)));
    const subjects = await this.prisma.subject.findMany({
      where: { id: { in: subjIds } },
      select: { id: true, name: true, code: true },
    });
    const nameMap = new Map(subjects.map((s) => [s.id, s.name]));
    const codeMap = new Map(subjects.map((s) => [s.id, s.code]));

    const teacherIds = Array.from(new Set(rows.map((r) => r.teacherId)));
    const staff = teacherIds.length
      ? await this.prisma.staff.findMany({
          where: { id: { in: teacherIds } },
          select: { id: true, name: true },
        })
      : [];
    const teacherMap = new Map(staff.map((s) => [s.id, s.name]));

    const isStudent =
      user.role === 'COLLEGE_STUDENT' || user.role === 'STUDENT';
    const subMap = new Map<string, any>();
    if (isStudent && rows.length) {
      const sid = await this.studentIdForUser(user.id);
      if (sid) {
        const subs = await this.prisma.homeworkSubmission.findMany({
          where: { homeworkId: { in: rows.map((r) => r.id) }, studentId: sid },
          orderBy: { attempt: 'desc' },
        });
        for (const s of subs) {
          if (!subMap.has(s.homeworkId)) subMap.set(s.homeworkId, s);
        }
      }
    }

    const now = new Date();
    const data = rows.map((r) => {
      const extra: Record<string, any> = {
        subjectCode: codeMap.get(r.subjectId) ?? null,
        teacherName: teacherMap.get(r.teacherId) ?? null,
      };
      if (isStudent) {
        const latest = subMap.get(r.id) ?? null;
        extra.mySubmission = latest ? this.serializeSubmission(latest) : null;
        extra.studentStatus = this.studentStatus(r, latest, now);
      }
      return this.serialize(r, nameMap.get(r.subjectId) ?? null, extra);
    });

    return {
      data,
      meta: { total, page, take, totalPages: Math.ceil(total / take) },
    };
  }

  async getOne(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const hw = await this.prisma.homework.findFirst({
      where: { id, collegeId },
    });
    if (!hw) throw new NotFoundException('Homework not found');
    await this.assertCanView(user, collegeId, hw);

    const subject = await this.prisma.subject.findFirst({
      where: { id: hw.subjectId, collegeId },
      select: { name: true, code: true },
    });
    const staff = await this.prisma.staff.findFirst({
      where: { id: hw.teacherId },
      select: { name: true },
    });
    const extra: Record<string, any> = {
      subjectCode: subject?.code ?? null,
      teacherName: staff?.name ?? null,
    };
    if (user.role === 'COLLEGE_STUDENT' || user.role === 'STUDENT') {
      const sid = await this.studentIdForUser(user.id);
      const latest = sid
        ? await this.prisma.homeworkSubmission.findFirst({
            where: { homeworkId: id, studentId: sid },
            orderBy: { attempt: 'desc' },
          })
        : null;
      extra.mySubmission = latest ? this.serializeSubmission(latest) : null;
      extra.studentStatus = this.studentStatus(hw, latest, new Date());
    }
    return this.serialize(hw, subject?.name ?? null, extra);
  }

  private async assertCanView(user: JwtUser, collegeId: string, hw: any) {
    if (this.isAdmin(user)) return;
    if (user.role === 'COLLEGE_FACULTY') {
      const staffId = await this.staffIdForUser(user.id);
      if (staffId && hw.teacherId === staffId) return;
      throw new ForbiddenException('You cannot view this homework');
    }
    if (user.role === 'COLLEGE_STUDENT' || user.role === 'STUDENT') {
      const sid = await this.studentIdForUser(user.id);
      if (!sid) throw new ForbiddenException('No student record');
      const enr = await this.prisma.studentEnrollment.findFirst({
        where: {
          studentId: sid,
          collegeId,
          semesterId: hw.semesterId,
          isActive: true,
        },
        select: { id: true },
      });
      if (!enr)
        throw new ForbiddenException('You are not enrolled in this class');
      return;
    }
    throw new ForbiddenException('You cannot view this homework');
  }

  // ── PUBLISH / CLOSE / ARCHIVE ───────────────────────────────────────────────
  async publish(user: JwtUser, id: string, overrideCollegeId?: string) {
    return this.setStatus(
      user,
      id,
      HomeworkStatus.PUBLISHED,
      overrideCollegeId,
    );
  }
  async close(user: JwtUser, id: string, overrideCollegeId?: string) {
    return this.setStatus(user, id, HomeworkStatus.CLOSED, overrideCollegeId);
  }
  async archive(user: JwtUser, id: string, overrideCollegeId?: string) {
    return this.setStatus(user, id, HomeworkStatus.ARCHIVED, overrideCollegeId);
  }

  private async setStatus(
    user: JwtUser,
    id: string,
    status: HomeworkStatus,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const hw = await this.prisma.homework.findFirst({
      where: { id, collegeId },
    });
    if (!hw) throw new NotFoundException('Homework not found');
    await this.assertCanManage(user, hw);
    const updated = await this.prisma.homework.update({
      where: { id },
      data: { status },
    });
    return this.serialize(
      updated,
      await this.subjectName(collegeId, updated.subjectId),
    );
  }

  // ── UPDATE / DELETE ─────────────────────────────────────────────────────────
  async update(
    user: JwtUser,
    id: string,
    dto: UpdateHomeworkDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const hw = await this.prisma.homework.findFirst({
      where: { id, collegeId },
    });
    if (!hw) throw new NotFoundException('Homework not found');
    await this.assertCanManage(user, hw);
    const data: any = {};
    if (dto.title !== undefined) data.title = dto.title;
    if (dto.description !== undefined) data.description = dto.description;
    if (dto.instructions !== undefined) data.instructions = dto.instructions;
    if (dto.dueDate !== undefined) data.dueDate = new Date(dto.dueDate);
    if (dto.closeAt !== undefined)
      data.closeAt = dto.closeAt ? new Date(dto.closeAt) : null;
    if (dto.allowLate !== undefined) data.allowLate = dto.allowLate;
    if (dto.latePenaltyPercent !== undefined)
      data.latePenaltyPercent = dto.latePenaltyPercent;
    if (dto.maxResubmits !== undefined) data.maxResubmits = dto.maxResubmits;
    if (dto.attachmentUrls !== undefined)
      data.attachmentUrls = dto.attachmentUrls;
    const updated = await this.prisma.homework.update({ where: { id }, data });
    return this.serialize(
      updated,
      await this.subjectName(collegeId, updated.subjectId),
    );
  }

  async remove(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const hw = await this.prisma.homework.findFirst({
      where: { id, collegeId },
    });
    if (!hw) throw new NotFoundException('Homework not found');
    await this.assertCanManage(user, hw);
    await this.prisma.homework.delete({ where: { id } });
    return { success: true };
  }

  // ── SUBMIT (student) ─────────────────────────────────────────────────────────
  async submit(
    user: JwtUser,
    id: string,
    dto: SubmitHomeworkDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (user.role !== 'COLLEGE_STUDENT' && user.role !== 'STUDENT') {
      throw new ForbiddenException('Only students can submit homework');
    }
    const hw = await this.prisma.homework.findFirst({
      where: { id, collegeId },
    });
    if (!hw) throw new NotFoundException('Homework not found');
    await this.assertCanView(user, collegeId, hw);

    if (
      hw.status !== HomeworkStatus.PUBLISHED &&
      hw.status !== HomeworkStatus.CLOSED
    ) {
      throw new BadRequestException('Homework is not open for submission');
    }
    const now = new Date();
    if (hw.closeAt && now > hw.closeAt) {
      throw new BadRequestException('Submission window is closed');
    }
    const late = now > hw.dueDate;
    if (late && !hw.allowLate) {
      throw new BadRequestException('Late submissions are not allowed');
    }

    const sid = (await this.studentIdForUser(user.id))!;
    const last = await this.prisma.homeworkSubmission.findFirst({
      where: { homeworkId: id, studentId: sid },
      orderBy: { attempt: 'desc' },
      select: { attempt: true },
    });
    const attempt = (last?.attempt ?? 0) + 1;
    if (attempt > hw.maxResubmits + 1) {
      throw new BadRequestException('No resubmissions left for this homework');
    }

    const created = await this.prisma.homeworkSubmission.create({
      data: {
        homeworkId: id,
        studentId: sid,
        attempt,
        content: dto.content ?? null,
        attachmentUrls: dto.attachmentUrls ?? [],
        status: late ? SubmissionStatus.LATE : SubmissionStatus.SUBMITTED,
      },
    });
    return this.serializeSubmission(created);
  }

  // ── SUBMISSIONS LIST (teacher/admin) ──────────────────────────────────────────
  async listSubmissions(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const hw = await this.prisma.homework.findFirst({
      where: { id, collegeId },
    });
    if (!hw) throw new NotFoundException('Homework not found');
    await this.assertCanManage(user, hw);
    const subs = await this.prisma.homeworkSubmission.findMany({
      where: { homeworkId: id },
      orderBy: { submittedAt: 'desc' },
    });
    const studentIds = Array.from(new Set(subs.map((s) => s.studentId)));
    const students = await this.prisma.student.findMany({
      where: { id: { in: studentIds } },
      select: { id: true, name: true },
    });
    const nameMap = new Map(students.map((s) => [s.id, s.name]));
    const data = subs.map((s) =>
      this.serializeSubmission(s, nameMap.get(s.studentId) ?? null),
    );
    const graded = data.filter((s) => s.status === 'GRADED').length;
    return {
      total: data.length,
      graded,
      pending: data.length - graded,
      data,
    };
  }

  // ── GRADE (teacher) ───────────────────────────────────────────────────────────
  async grade(
    user: JwtUser,
    id: string,
    submissionId: string,
    dto: GradeSubmissionDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const hw = await this.prisma.homework.findFirst({
      where: { id, collegeId },
    });
    if (!hw) throw new NotFoundException('Homework not found');
    await this.assertCanManage(user, hw);
    const sub = await this.prisma.homeworkSubmission.findFirst({
      where: { id: submissionId, homeworkId: id },
    });
    if (!sub) throw new NotFoundException('Submission not found');
    const updated = await this.prisma.homeworkSubmission.update({
      where: { id: submissionId },
      data: {
        grade: dto.grade ?? null,
        feedback: dto.feedback ?? null,
        status: (dto.status as SubmissionStatus) ?? SubmissionStatus.GRADED,
        gradedById: user.id,
        gradedAt: new Date(),
      },
    });
    return this.serializeSubmission(updated);
  }

  // ── MY SUBMISSIONS (student) ──────────────────────────────────────────────────
  async mySubmissions(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const hw = await this.prisma.homework.findFirst({
      where: { id, collegeId },
    });
    if (!hw) throw new NotFoundException('Homework not found');
    await this.assertCanView(user, collegeId, hw);
    const sid = await this.studentIdForUser(user.id);
    if (!sid) return [];
    const subs = await this.prisma.homeworkSubmission.findMany({
      where: { homeworkId: id, studentId: sid },
      orderBy: { attempt: 'desc' },
    });
    return subs.map((s) => this.serializeSubmission(s));
  }

  // ── STATS ───────────────────────────────────────────────────────────────────
  async stats(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const where: any = { collegeId };
    if (user.role === 'COLLEGE_FACULTY') {
      const staffId = await this.staffIdForUser(user.id);
      if (!staffId)
        return {
          total: 0,
          published: 0,
          closed: 0,
          submissions: 0,
          pendingGrading: 0,
        };
      where.teacherId = staffId;
    }
    const [total, published, closed, submissions, pendingGrading] =
      await Promise.all([
        this.prisma.homework.count({ where }),
        this.prisma.homework.count({
          where: { ...where, status: HomeworkStatus.PUBLISHED },
        }),
        this.prisma.homework.count({
          where: { ...where, status: HomeworkStatus.CLOSED },
        }),
        this.prisma.homeworkSubmission.count({
          where: {
            homework: {
              collegeId,
              ...(where.teacherId ? { teacherId: where.teacherId } : {}),
            },
          },
        }),
        this.prisma.homeworkSubmission.count({
          where: {
            status: { in: [SubmissionStatus.SUBMITTED, SubmissionStatus.LATE] },
            homework: {
              collegeId,
              ...(where.teacherId ? { teacherId: where.teacherId } : {}),
            },
          },
        }),
      ]);
    return { total, published, closed, submissions, pendingGrading };
  }

  // ── SERIALIZE ────────────────────────────────────────────────────────────────
  private async subjectName(
    collegeId: string,
    subjectId: string,
  ): Promise<string | null> {
    const s = await this.prisma.subject.findFirst({
      where: { id: subjectId, collegeId },
      select: { name: true },
    });
    return s?.name ?? null;
  }

  private serialize(hw: any, subjectName: string | null, extra: Record<string, any> = {}) {
    return {
      id: hw.id,
      collegeId: hw.collegeId,
      courseOfferingId: hw.courseOfferingId,
      semesterId: hw.semesterId,
      subjectId: hw.subjectId,
      subjectName,
      teacherId: hw.teacherId,
      title: hw.title,
      description: hw.description,
      instructions: hw.instructions,
      assignedAt:
        hw.assignedAt instanceof Date
          ? hw.assignedAt.toISOString()
          : hw.assignedAt,
      dueDate:
        hw.dueDate instanceof Date ? hw.dueDate.toISOString() : hw.dueDate,
      closeAt:
        hw.closeAt instanceof Date ? hw.closeAt.toISOString() : hw.closeAt,
      allowLate: hw.allowLate,
      latePenaltyPercent: hw.latePenaltyPercent,
      maxResubmits: hw.maxResubmits,
      status: hw.status,
      attachmentUrls: hw.attachmentUrls ?? [],
      createdAt:
        hw.createdAt instanceof Date
          ? hw.createdAt.toISOString()
          : hw.createdAt,
      ...extra,
    };
  }

  /** Student-facing status derived from the latest submission + due date. */
  private studentStatus(hw: any, latest: any, now: Date): string {
    if (latest) {
      if (latest.status === 'GRADED') return 'EVALUATED';
      if (latest.status === 'RETURNED') return 'RETURNED';
      return 'SUBMITTED';
    }
    if (now > hw.dueDate) return 'OVERDUE';
    const assigned =
      hw.assignedAt instanceof Date ? hw.assignedAt : new Date(hw.assignedAt);
    if (now.getTime() - assigned.getTime() < 48 * 3600 * 1000) return 'ASSIGNED';
    return 'PENDING';
  }

  private serializeSubmission(s: any, studentName: string | null = null) {
    return {
      id: s.id,
      homeworkId: s.homeworkId,
      studentId: s.studentId,
      studentName,
      attempt: s.attempt,
      content: s.content,
      attachmentUrls: s.attachmentUrls ?? [],
      submittedAt:
        s.submittedAt instanceof Date
          ? s.submittedAt.toISOString()
          : s.submittedAt,
      status: s.status,
      grade: s.grade,
      feedback: s.feedback,
      gradedById: s.gradedById,
      gradedAt:
        s.gradedAt instanceof Date ? s.gradedAt.toISOString() : s.gradedAt,
    };
  }
}
