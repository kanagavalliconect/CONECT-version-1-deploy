import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { ExamType, ExamStatus, ResultStatus } from '@prisma/client';
import {
  CreateExamDto,
  UpdateExamDto,
  CreatePaperDto,
  UpdatePaperDto,
  SaveMarksDto,
  GradeScaleDto,
} from './dto/exam.dto';

const EXAM_TYPES = new Set(Object.values(ExamType));

@Injectable()
export class ExamsService {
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

  private async staffIdForUser(userId: string): Promise<string | null> {
    const staff = await this.prisma.staff.findFirst({
      where: { userId },
      select: { id: true },
    });
    return staff?.id ?? null;
  }

  /** Subject IDs a teacher (staff) is assigned to for a given offering/semester. */
  private async assignedSubjectIds(
    staffId: string,
    courseOfferingId: string,
    semesterId: string,
  ): Promise<Set<string>> {
    const rows = await this.prisma.teachingAssignment.findMany({
      where: { staffId, courseOfferingId, semesterId },
      select: { subjectId: true },
    });
    return new Set(rows.map((r) => r.subjectId));
  }

  private parseType(t?: string): ExamType {
    if (!t) return ExamType.INTERNAL;
    const up = t.toUpperCase();
    if (!EXAM_TYPES.has(up as ExamType)) {
      throw new BadRequestException(`Invalid exam type "${t}"`);
    }
    return up as ExamType;
  }

  private async buildSnapshot(
    collegeId: string,
    courseOfferingId: string,
    semesterId: string,
  ) {
    const offering = await this.prisma.courseOffering.findFirst({
      where: { id: courseOfferingId, collegeId },
      include: { course: { select: { name: true } } },
    });
    if (!offering)
      throw new NotFoundException('Course offering not found in this college');

    const semester = await this.prisma.semester.findFirst({
      where: { id: semesterId, collegeId, courseOfferingId },
    });
    if (!semester) {
      throw new BadRequestException(
        'Semester does not belong to the selected offering',
      );
    }

    return {
      courseName: offering.course?.name ?? null,
      semesterName: semester.name,
    };
  }

  private async subjectSnapshot(collegeId: string, subjectId?: string | null) {
    if (!subjectId) return { subjectName: null, subjectCode: null };
    const subject = await this.prisma.subject.findFirst({
      where: { id: subjectId, collegeId },
      select: { name: true, code: true },
    });
    if (!subject)
      throw new NotFoundException('Subject not found in this college');
    return { subjectName: subject.name, subjectCode: subject.code };
  }

  /**
   * Ensure a subject is actually assigned to the offering + semester
   * (CourseSubject). Prevents creating papers for subjects outside the class.
   */
  private async assertSubjectAssigned(
    collegeId: string,
    courseOfferingId: string,
    semesterId: string,
    subjectId: string,
  ) {
    const assigned = await this.prisma.courseSubject.findFirst({
      where: { collegeId, courseOfferingId, semesterId, subjectId },
      select: { id: true },
    });
    if (!assigned) {
      throw new BadRequestException(
        'Selected subject is not assigned to this class and semester',
      );
    }
  }

  // ── EVENTS: LIST / GET ───────────────────────────────────────────────────
  async list(
    user: JwtUser,
    query?: {
      overrideCollegeId?: string;
      courseOfferingId?: string;
      semesterId?: string;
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
    if (query?.status) where.status = query.status as ExamStatus;

    const [rows, total] = await Promise.all([
      this.prisma.exam.findMany({
        where,
        include: { papers: { select: { id: true } } },
        orderBy: [{ createdAt: 'desc' }],
        skip,
        take,
      }),
      this.prisma.exam.count({ where }),
    ]);

    return {
      data: rows.map((e) => this.serializeEvent(e)),
      meta: {
        total,
        page,
        take,
        totalPages: Math.ceil(total / take),
        hasNext: page * take < total,
        hasPrev: page > 1,
      },
    };
  }

  async getOne(user: JwtUser, id: string, overrideCollegeId?: string) {
    try {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({
      where: { id, collegeId },
      include: {
        papers: {
          orderBy: { examDate: 'asc' },
          include: { marks: true },
        },
      },
    });
    if (!exam) throw new NotFoundException('Exam not found');

    // Teachers may only value their assigned subjects.
    let editableSet: Set<string> | null = null;
    if (user.role === 'COLLEGE_FACULTY') {
      const staffId = await this.staffIdForUser(user.id);
      editableSet = staffId
        ? await this.assignedSubjectIds(
            staffId,
            exam.courseOfferingId,
            exam.semesterId,
          )
        : new Set<string>();
    }

    const result: any = this.serializeEvent(exam, true);
    if (editableSet) {
      const resultsOut = exam.resultStatus === ResultStatus.PUBLISHED;
      result.papers = (result.papers as any[]).map((p) => ({
        ...p,
        editable:
          !resultsOut && p.subjectId != null && editableSet!.has(p.subjectId),
      }));
    }
    return result;
    } catch (err) {
      // eslint-disable-next-line no-console
      console.error('[ExamsService.getOne] failed for id=%s college=%s', id, overrideCollegeId, err);
      throw err;
    }
  }

  // ── EVENTS: CREATE / UPDATE / DELETE ─────────────────────────────────────
  async create(user: JwtUser, dto: CreateExamDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const snap = await this.buildSnapshot(
      collegeId,
      dto.courseOfferingId,
      dto.semesterId,
    );

    const created = await this.prisma.exam.create({
      data: {
        collegeId,
        courseOfferingId: dto.courseOfferingId,
        semesterId: dto.semesterId,
        ...snap,
        name: dto.name,
        type: this.parseType(dto.type),
        status: ExamStatus.DRAFT,
        createdBy: user.id,
      },
    });

    await this.audit(user, 'exam.created', created.id, { name: created.name });
    return this.serializeEvent(created);
  }

  async update(
    user: JwtUser,
    id: string,
    dto: UpdateExamDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({ where: { id, collegeId } });
    if (!exam) throw new NotFoundException('Exam not found');
    if (exam.status === ExamStatus.CLOSED) {
      throw new ForbiddenException('Cannot edit a closed exam');
    }

    const data: any = {};
    if (dto.name !== undefined) data.name = dto.name;
    if (dto.type !== undefined) data.type = this.parseType(dto.type);

    const updated = await this.prisma.exam.update({ where: { id }, data });
    await this.audit(user, 'exam.updated', id, {});
    return this.serializeEvent(updated);
  }

  async remove(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({
      where: { id, collegeId },
      select: { id: true, name: true },
    });
    if (!exam) throw new NotFoundException('Exam not found');
    await this.prisma.exam.delete({ where: { id } });
    await this.audit(user, 'exam.deleted', id, { name: exam.name });
    return { message: 'Exam deleted' };
  }

  // ── EVENTS: STATUS ───────────────────────────────────────────────────────
  async publish(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({ where: { id, collegeId } });
    if (!exam) throw new NotFoundException('Exam not found');
    const updated = await this.prisma.exam.update({
      where: { id },
      data: { status: ExamStatus.PUBLISHED, publishedAt: new Date() },
    });
    await this.audit(user, 'exam.published', id, {});
    return this.serializeEvent(updated);
  }

  async close(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({ where: { id, collegeId } });
    if (!exam) throw new NotFoundException('Exam not found');
    const updated = await this.prisma.exam.update({
      where: { id },
      data: { status: ExamStatus.CLOSED },
    });
    await this.audit(user, 'exam.closed', id, {});
    return this.serializeEvent(updated);
  }

  // ── PAPERS (per subject) ─────────────────────────────────────────────────
  async addPaper(
    user: JwtUser,
    examId: string,
    dto: CreatePaperDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({
      where: { id: examId, collegeId },
    });
    if (!exam) throw new NotFoundException('Exam not found');
    if (exam.status === ExamStatus.CLOSED) {
      throw new ForbiddenException('Cannot add a paper to a closed exam');
    }

    const subj = await this.subjectSnapshot(collegeId, dto.subjectId);
    if (dto.subjectId) {
      await this.assertSubjectAssigned(
        collegeId,
        exam.courseOfferingId,
        exam.semesterId,
        dto.subjectId,
      );
    }
    const totalMarks = dto.totalMarks ?? 100;
    const internalMax = dto.internalMaxMarks ?? 0;
    const practicalMax = dto.practicalMaxMarks ?? 0;
    if (internalMax + practicalMax > totalMarks) {
      throw new BadRequestException(
        'Internal + practical max marks cannot exceed total marks',
      );
    }
    const created = await this.prisma.examPaper.create({
      data: {
        examId,
        subjectId: dto.subjectId ?? null,
        ...subj,
        examDate: new Date(dto.examDate),
        startTime: dto.startTime ?? '09:00',
        durationMins: dto.durationMins ?? 180,
        totalMarks,
        passingMarks: dto.passingMarks ?? 35,
        internalMaxMarks: internalMax,
        practicalMaxMarks: practicalMax,
        room: dto.room ?? null,
      },
    });
    await this.audit(user, 'exam.paper_added', created.id, { examId });
    return this.serializePaper(created);
  }

  async updatePaper(
    user: JwtUser,
    examId: string,
    paperId: string,
    dto: UpdatePaperDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({
      where: { id: examId, collegeId },
    });
    if (!exam) throw new NotFoundException('Exam not found');
    if (exam.status === ExamStatus.CLOSED) {
      throw new ForbiddenException('Cannot edit a paper in a closed exam');
    }
    const paper = await this.prisma.examPaper.findFirst({
      where: { id: paperId, examId },
    });
    if (!paper) throw new NotFoundException('Paper not found');

    const data: any = {};
    if (dto.subjectId !== undefined) {
      if (dto.subjectId) {
        await this.assertSubjectAssigned(
          collegeId,
          exam.courseOfferingId,
          exam.semesterId,
          dto.subjectId,
        );
      }
      Object.assign(data, await this.subjectSnapshot(collegeId, dto.subjectId));
      data.subjectId = dto.subjectId ?? null;
    }
    if (dto.examDate !== undefined) data.examDate = new Date(dto.examDate);
    if (dto.startTime !== undefined) data.startTime = dto.startTime;
    if (dto.durationMins !== undefined) data.durationMins = dto.durationMins;
    if (dto.totalMarks !== undefined) data.totalMarks = dto.totalMarks;
    if (dto.passingMarks !== undefined) data.passingMarks = dto.passingMarks;
    if (dto.internalMaxMarks !== undefined)
      data.internalMaxMarks = dto.internalMaxMarks;
    if (dto.practicalMaxMarks !== undefined)
      data.practicalMaxMarks = dto.practicalMaxMarks;
    if (dto.room !== undefined) data.room = dto.room;

    // Validate component maxes against the (possibly updated) total.
    const total = data.totalMarks ?? paper.totalMarks;
    const internalMax = data.internalMaxMarks ?? paper.internalMaxMarks ?? 0;
    const practicalMax =
      data.practicalMaxMarks ?? paper.practicalMaxMarks ?? 0;
    if (internalMax + practicalMax > total) {
      throw new BadRequestException(
        'Internal + practical max marks cannot exceed total marks',
      );
    }

    const updated = await this.prisma.examPaper.update({
      where: { id: paperId },
      data,
    });
    await this.audit(user, 'exam.paper_updated', paperId, { examId });
    return this.serializePaper(updated);
  }

  async removePaper(
    user: JwtUser,
    examId: string,
    paperId: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({
      where: { id: examId, collegeId },
    });
    if (!exam) throw new NotFoundException('Exam not found');
    if (exam.status === ExamStatus.CLOSED) {
      throw new ForbiddenException('Cannot remove a paper from a closed exam');
    }
    const paper = await this.prisma.examPaper.findFirst({
      where: { id: paperId, examId },
    });
    if (!paper) throw new NotFoundException('Paper not found');
    await this.prisma.examPaper.delete({ where: { id: paperId } });
    await this.audit(user, 'exam.paper_removed', paperId, { examId });
    return { message: 'Paper removed' };
  }

  // ── MARKS ────────────────────────────────────────────────────────────────
  async roster(user: JwtUser, examId: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({
      where: { id: examId, collegeId },
    });
    if (!exam) throw new NotFoundException('Exam not found');

    const enrollments = await this.prisma.studentEnrollment.findMany({
      where: { collegeId, semesterId: exam.semesterId, isActive: true },
      include: {
        student: {
          select: { id: true, name: true, rollNumber: true, studentId: true },
        },
      },
      orderBy: { enrollmentDate: 'asc' },
    });

    return enrollments.map((e) => ({
      studentId: e.student.id,
      name: e.student.name,
      rollNumber: e.student.rollNumber,
      code: e.student.studentId,
    }));
  }

  async saveMarks(
    user: JwtUser,
    paperId: string,
    dto: SaveMarksDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const paper = await this.prisma.examPaper.findFirst({
      where: { id: paperId },
      include: { exam: true },
    });
    if (!paper) throw new NotFoundException('Paper not found');
    if (paper.exam.collegeId !== collegeId) {
      throw new ForbiddenException('Cross-college access denied');
    }
    if (paper.exam.resultStatus === ResultStatus.PUBLISHED) {
      throw new ForbiddenException(
        'Results are published. Reopen before editing marks.',
      );
    }
    // Teachers may only enter marks for subjects assigned to them.
    if (user.role === 'COLLEGE_FACULTY') {
      if (paper.subjectId == null) {
        throw new ForbiddenException(
          'This paper has no subject assigned to you',
        );
      }
      const staffId = await this.staffIdForUser(user.id);
      const assigned = staffId
        ? await this.prisma.teachingAssignment.findFirst({
            where: {
              collegeId,
              staffId,
              courseOfferingId: paper.exam.courseOfferingId,
              semesterId: paper.exam.semesterId,
              subjectId: paper.subjectId,
            },
            select: { id: true },
          })
        : null;
      if (!assigned) {
        throw new ForbiddenException(
          'You can only enter marks for your assigned subjects',
        );
      }
    }
    if (!Array.isArray(dto.marks) || dto.marks.length === 0) {
      throw new BadRequestException('marks is required');
    }

    const iMax = paper.internalMaxMarks ?? 0;
    const pMax = paper.practicalMaxMarks ?? 0;
    const eMax = Math.max(0, paper.totalMarks - iMax - pMax);

    let saved = 0;
    for (const m of dto.marks) {
      if (!m.studentId) continue;
      const internal = m.internalMarks ?? null;
      const practical = m.practicalMarks ?? null;
      const external = m.externalMarks ?? null;

      // Clamp each component to its maximum (when a max is configured).
      const ci =
          internal == null ? null : (iMax > 0 ? Math.min(internal, iMax) : internal);
      const cp =
          practical == null
            ? null
            : (pMax > 0 ? Math.min(practical, pMax) : practical);
      const ce =
          external == null ? null : (eMax > 0 ? Math.min(external, eMax) : external);

      // Total = sum of components when provided, else the single marks value.
      const hasComponents = ci != null || cp != null || ce != null;
      let obtained = hasComponents
        ? (ci ?? 0) + (cp ?? 0) + (ce ?? 0)
        : Number(m.marksObtained) || 0;
      obtained = Math.max(0, Math.min(obtained, paper.totalMarks));

      const student = await this.prisma.student.findFirst({
        where: { id: m.studentId, collegeId },
        select: { name: true },
      });
      const passed = obtained >= paper.passingMarks;
      const grade = await this.resolveGrade(collegeId, obtained);
      const payload = {
        studentName: student?.name ?? null,
        marksObtained: obtained,
        internalMarks: ci,
        practicalMarks: cp,
        passed,
        grade,
        markedBy: user.id,
      };
      await this.prisma.examMark.upsert({
        where: {
          examPaperId_studentId: {
            examPaperId: paperId,
            studentId: m.studentId,
          },
        },
        update: payload,
        create: { examPaperId: paperId, studentId: m.studentId, ...payload },
      });
      saved++;
    }

    await this.prisma.exam.update({
      where: { id: paper.examId },
      data: { resultStatus: ResultStatus.IN_PROGRESS },
    });
    await this.audit(user, 'exam.marks_saved', paperId, { count: saved });
    return { saved, message: `${saved} mark(s) saved` };
  }

  async publishResults(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({ where: { id, collegeId } });
    if (!exam) throw new NotFoundException('Exam not found');
    const updated = await this.prisma.exam.update({
      where: { id },
      data: { resultStatus: ResultStatus.PUBLISHED, publishedAt: new Date() },
    });
    await this.audit(user, 'exam.results_published', id, {});
    return this.serializeEvent(updated);
  }

  async reopenResults(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const exam = await this.prisma.exam.findFirst({ where: { id, collegeId } });
    if (!exam) throw new NotFoundException('Exam not found');
    const updated = await this.prisma.exam.update({
      where: { id },
      data: { resultStatus: ResultStatus.IN_PROGRESS },
    });
    await this.audit(user, 'exam.results_reopened', id, {});
    return this.serializeEvent(updated);
  }

  // ── RESULTS (admin/staff view, aggregated across papers) ─────────────────
  async results(
    user: JwtUser,
    query?: {
      overrideCollegeId?: string;
      courseOfferingId?: string;
      semesterId?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);
    const where: any = { collegeId, resultStatus: ResultStatus.PUBLISHED };
    if (query?.courseOfferingId)
      where.courseOfferingId = query.courseOfferingId;
    if (query?.semesterId) where.semesterId = query.semesterId;

    const exams = await this.prisma.exam.findMany({
      where,
      include: {
        papers: {
          orderBy: { examDate: 'asc' },
          include: { marks: { select: { marksObtained: true, passed: true } } },
        },
      },
      orderBy: [{ createdAt: 'desc' }],
    });

    return exams.map((e) => {
      const allMarks = e.papers.flatMap((p) => p.marks);
      const total = allMarks.length;
      const passed = allMarks.filter((m) => m.passed).length;
      const avg =
        total > 0
          ? Math.round(
              allMarks.reduce((s, m) => s + m.marksObtained, 0) / total,
            )
          : 0;
      return {
        ...this.serializeEvent(e, true),
        stats: {
          appeared: total,
          passed,
          failed: total - passed,
          passPercent: total > 0 ? Math.round((passed / total) * 100) : 0,
          average: avg,
        },
      };
    });
  }

  // ── GRADE SCALE ──────────────────────────────────────────────────────────
  async listGradeScales(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    return this.prisma.gradeScale.findMany({
      where: { collegeId },
      orderBy: { minMarks: 'asc' },
    });
  }

  async createGradeScale(
    user: JwtUser,
    dto: GradeScaleDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const created = await this.prisma.gradeScale.create({
      data: {
        collegeId,
        name: dto.name,
        minMarks: dto.minMarks,
        maxMarks: dto.maxMarks,
        grade: dto.grade,
        points: dto.points ?? 0,
      },
    });
    await this.audit(user, 'exam.grade_scale_created', created.id, {});
    return created;
  }

  // ── HELPERS ──────────────────────────────────────────────────────────────
  private async resolveGrade(
    collegeId: string,
    marks: number,
  ): Promise<string | null> {
    const scale = await this.prisma.gradeScale.findFirst({
      where: { collegeId, minMarks: { lte: marks }, maxMarks: { gte: marks } },
      orderBy: { minMarks: 'asc' },
    });
    return scale?.grade ?? null;
  }

  private serializeEvent(e: any, withPapers = false) {
    const base = {
      id: e.id,
      collegeId: e.collegeId,
      courseOfferingId: e.courseOfferingId,
      semesterId: e.semesterId,
      courseName: e.courseName,
      semesterName: e.semesterName,
      name: e.name,
      type: e.type,
      status: e.status,
      resultStatus: e.resultStatus,
      publishedAt: e.publishedAt
        ? e.publishedAt instanceof Date
          ? e.publishedAt.toISOString()
          : e.publishedAt
        : null,
      papersCount: e.papers?.length ?? e._count?.papers ?? 0,
      createdAt:
        e.createdAt instanceof Date ? e.createdAt.toISOString() : e.createdAt,
    };
    if (withPapers && e.papers) {
      return {
        ...base,
        papers: e.papers.map((p: any) => this.serializePaper(p, true)),
      };
    }
    return base;
  }

  private serializePaper(p: any, withMarks = false) {
    const base = {
      id: p.id,
      examId: p.examId,
      subjectId: p.subjectId,
      subjectName: p.subjectName,
      subjectCode: p.subjectCode,
      examDate:
        p.examDate instanceof Date ? p.examDate.toISOString() : p.examDate,
      startTime: p.startTime,
      durationMins: p.durationMins,
      totalMarks: p.totalMarks,
      passingMarks: p.passingMarks,
      internalMaxMarks: p.internalMaxMarks ?? 0,
      practicalMaxMarks: p.practicalMaxMarks ?? 0,
      externalMaxMarks: Math.max(
        0,
        p.totalMarks - (p.internalMaxMarks ?? 0) - (p.practicalMaxMarks ?? 0),
      ),
      room: p.room,
      marksCount: p.marks?.length ?? p._count?.marks ?? 0,
    };
    if (withMarks && p.marks) {
      return {
        ...base,
        marks: p.marks.map((m: any) => ({
          id: m.id,
          studentId: m.studentId,
          studentName: m.studentName,
          marksObtained: m.marksObtained,
          internalMarks: m.internalMarks,
          practicalMarks: m.practicalMarks,
          grade: m.grade,
          passed: m.passed,
        })),
      };
    }
    return base;
  }

  private async audit(
    user: JwtUser,
    action: string,
    targetId: string,
    metadata: any,
  ) {
    try {
      await this.prisma.auditLog.create({
        data: {
          actorId: user.id,
          action,
          targetType: 'Exam',
          targetId,
          metadata,
        },
      });
    } catch {
      // Audit is best-effort; never block the operation.
    }
  }

  // ── RESULTS (SGPA / CGPA) + TRANSCRIPT (P1.5) ──────────────────────────────
  private async assertStudentInCollege(studentId: string, collegeId: string) {
    const student = await this.prisma.student.findFirst({
      where: { id: studentId, collegeId },
      select: { id: true },
    });
    if (!student) throw new NotFoundException('Student not found in college');
  }

  async upsertResult(user: JwtUser, dto: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    if (!dto?.studentId || !dto?.academicYear || dto?.semester == null)
      throw new BadRequestException(
        'studentId, academicYear and semester are required',
      );
    await this.assertStudentInCollege(dto.studentId, collegeId);
    const semester = Number(dto.semester);
    const sgpa = dto.sgpa != null ? Number(dto.sgpa) : null;
    const cgpa = dto.cgpa != null ? Number(dto.cgpa) : null;
    // Resolve canonical academic year FK (scoped); report, never force-assign.
    const academicYear = await this.prisma.academicYear.findFirst({
      where: { collegeId, name: dto.academicYear },
      select: { id: true },
    });
    const academicYearId = academicYear?.id ?? null;
    return this.prisma.resultSummary.upsert({
      where: {
        collegeId_studentId_academicYear_semester: {
          collegeId,
          studentId: dto.studentId,
          academicYear: dto.academicYear,
          semester,
        },
      },
      update: { academicYearId, sgpa, cgpa },
      create: {
        collegeId,
        academicYearId,
        studentId: dto.studentId,
        academicYear: dto.academicYear,
        semester,
        sgpa,
        cgpa,
      },
    });
  }

  async listResults(user: JwtUser, studentId: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    await this.assertStudentInCollege(studentId, collegeId);
    return this.prisma.resultSummary.findMany({
      where: { collegeId, studentId },
      orderBy: [{ academicYear: 'desc' }, { semester: 'asc' }],
    });
  }

  async transcript(user: JwtUser, studentId: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const student = await this.prisma.student.findFirst({
      where: { id: studentId, collegeId },
      select: { id: true, name: true, studentId: true, course: true },
    });
    if (!student) throw new NotFoundException('Student not found in college');
    const results = await this.prisma.resultSummary.findMany({
      where: { collegeId, studentId },
      orderBy: [{ academicYear: 'asc' }, { semester: 'asc' }],
    });
    const cgpa = results.length
      ? results[results.length - 1].cgpa ?? null
      : null;
    return {
      student: {
        id: student.id,
        name: student.name,
        studentId: student.studentId,
        course: student.course,
      },
      results: results.map((r) => ({
        academicYear: r.academicYear,
        semester: r.semester,
        sgpa: r.sgpa,
        cgpa: r.cgpa,
      })),
      cgpa,
    };
  }
}
