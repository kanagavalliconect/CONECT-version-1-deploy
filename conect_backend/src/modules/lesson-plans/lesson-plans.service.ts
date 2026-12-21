import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { NotificationsService } from '../notifications/notifications.service';
import { CreateLessonHomeworkDto, LessonPlanTemplateDto, LessonPlanTermDto, ReviewLessonPlanDto, SaveLessonPlanDto, UpdateLessonProgressDto } from './dto/lesson-plan.dto';
import PDFDocument = require('pdfkit');
import * as XLSX from 'xlsx';

const LESSON_PLAN_INCLUDE = {
  classRoom: true,
  subject: true,
  teacher: { select: { id: true, name: true } },
  objectives: { orderBy: { sortOrder: 'asc' } },
  resources: { orderBy: [{ kind: 'asc' }, { sortOrder: 'asc' }] },
  activities: { orderBy: [{ category: 'asc' }, { sortOrder: 'asc' }] },
  assessments: { orderBy: { sortOrder: 'asc' } },
  attachments: { orderBy: { createdAt: 'asc' } },
  homeworkAssignments: { orderBy: { createdAt: 'desc' }, select: { id: true, title: true, description: true, subject: true, dueDate: true } },
} satisfies Prisma.LessonPlanInclude;

@Injectable()
export class LessonPlansService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly schoolScope: SchoolScopeService,
    private readonly notifications: NotificationsService,
  ) {}

  private async schoolId(user: JwtUser): Promise<string> {
    const { schoolId } = this.schoolScope.scope(user);
    // School roles are routed to the school database by InstitutionContext.
    // Some existing school rows predate institutionType (or carry stale data),
    // so this feature must not reject a valid school-scoped user based on that
    // optional classification field. The controller role guard and schoolId
    // scope continue to prevent College accounts and cross-school access.
    const school = await this.prisma.school.findUnique({ where: { id: schoolId }, select: { id: true } });
    if (!school) throw new ForbiddenException('The school linked to this account could not be found');
    return school.id;
  }

  private async teacherProfile(user: JwtUser, schoolId: string) {
    const teacher = await this.prisma.teacherProfile.findFirst({ where: { userId: user.id, schoolId, status: 'ACTIVE' } });
    if (!teacher) throw new ForbiddenException('Active teacher profile not found');
    return teacher;
  }

  private async validateAssignment(user: JwtUser, dto: SaveLessonPlanDto, schoolId: string) {
    if (![dto.academicYear, dto.topic, dto.title].every((value) => value?.trim())) {
      throw new BadRequestException('Academic year, topic, and title are required');
    }
    const teacher = await this.teacherProfile(user, schoolId);
    const classSubject = await this.prisma.classSubject.findFirst({
      where: {
        classRoomId: dto.classRoomId,
        subjectId: dto.subjectId,
        isActive: true,
        classRoom: { schoolId },
        subject: { schoolId, isActive: true },
        teacherProfileId: teacher.id,
      },
      select: { id: true },
    });
    if (!classSubject) throw new ForbiddenException('This class and subject are not assigned to you');
    if (new Date(dto.plannedEndDate) < new Date(dto.plannedStartDate)) {
      throw new BadRequestException('Planned end date must be on or after the start date');
    }
    return teacher;
  }

  private splitEntries(value: unknown): string[] {
    if (typeof value !== 'string') return [];
    return value.split(/\r?\n/).map((item) => item.replace(/^\s*(?:[-*•]|\d+[.)])\s*/, '').trim()).filter(Boolean);
  }

  private normalizeContent(content: Record<string, unknown>, attachmentUrls: string[]) {
    const relationalKeys = new Set(['learningObjectives', 'objectives', 'classroomActivities', 'studentActivities', 'teachingAids', 'learningMaterials', 'referenceMaterials', 'assessmentMethod']);
    const base = Object.fromEntries(Object.entries(content).filter(([key]) => !relationalKeys.has(key)));
    const objectives = this.splitEntries(content.learningObjectives ?? content.objectives).map((description, sortOrder) => ({ description, sortOrder }));
    const activities = ([['classroomActivities', 'CLASSROOM'], ['studentActivities', 'STUDENT']] as const).flatMap(([key, category]) =>
      this.splitEntries(content[key]).map((description, sortOrder) => ({ category, description, sortOrder })),
    );
    const resources = ([['teachingAids', 'TEACHING_AID'], ['learningMaterials', 'LEARNING_MATERIAL'], ['referenceMaterials', 'REFERENCE']] as const).flatMap(([key, kind]) =>
      this.splitEntries(content[key]).map((title, sortOrder) => ({ kind, title, sortOrder })),
    );
    const assessments = this.splitEntries(content.assessmentMethod).map((method, sortOrder) => ({ method, sortOrder }));
    const attachments = attachmentUrls.map((fileUrl) => {
      const encodedName = fileUrl.split('/').pop()?.split('?')[0] ?? 'learning-resource';
      let fileName = encodedName;
      try { fileName = decodeURIComponent(encodedName); } catch { /* Keep the encoded filename. */ }
      return { fileUrl, fileName };
    });
    return { content: base, objectives, activities, resources, assessments, attachments };
  }

  private withRelationalContent<T extends {
    content: Prisma.JsonValue;
    objectives: { description: string }[];
    activities: { category: string; description: string }[];
    resources: { kind: string; title: string }[];
    assessments: { method: string }[];
    attachments: { fileUrl: string }[];
  }>(plan: T) {
    const content = plan.content && typeof plan.content === 'object' && !Array.isArray(plan.content)
      ? { ...(plan.content as Record<string, unknown>) }
      : {};
    content.learningObjectives = plan.objectives.map((item) => item.description).join('\n');
    content.classroomActivities = plan.activities.filter((item) => item.category === 'CLASSROOM').map((item) => item.description).join('\n');
    content.studentActivities = plan.activities.filter((item) => item.category === 'STUDENT').map((item) => item.description).join('\n');
    content.teachingAids = plan.resources.filter((item) => item.kind === 'TEACHING_AID').map((item) => item.title).join('\n');
    content.learningMaterials = plan.resources.filter((item) => item.kind === 'LEARNING_MATERIAL').map((item) => item.title).join('\n');
    content.referenceMaterials = plan.resources.filter((item) => item.kind === 'REFERENCE').map((item) => item.title).join('\n');
    content.assessmentMethod = plan.assessments.map((item) => item.method).join('\n');
    return { ...plan, content, attachmentUrls: plan.attachments.map((item) => item.fileUrl) };
  }

  private async accessibleWhere(user: JwtUser, schoolId: string, requestedChildId?: string) {
    if (user.role === 'ADMIN' || user.role === 'SUPER_ADMIN') return { schoolId };
    if (user.role === 'TEACHER') return { schoolId, teacherId: user.id };
    if (user.role === 'STUDENT') {
      const profile = await this.prisma.studentProfile.findFirst({ where: { userId: user.id, schoolId, status: 'ACTIVE' }, select: { classRoomId: true } });
      if (!profile?.classRoomId) return { schoolId, id: '__none__' };
      return { schoolId, classRoomId: profile.classRoomId, approvalStatus: 'APPROVED' };
    }
    if (user.role === 'PARENT') {
      const links = await this.prisma.parentChild.findMany({
        where: { parentId: user.id, ...(requestedChildId ? { childId: requestedChildId } : {}), child: { studentProfile: { is: { schoolId, status: 'ACTIVE' } } } },
        select: { child: { select: { studentProfile: { select: { classRoomId: true } } } } },
      });
      const classRoomIds = [...new Set(links.map((link) => link.child.studentProfile?.classRoomId).filter((id): id is string => Boolean(id)))];
      return { schoolId, classRoomId: { in: classRoomIds.length ? classRoomIds : ['__none__'] }, approvalStatus: 'APPROVED' };
    }
    throw new ForbiddenException('Role cannot access lesson plans');
  }

  async list(user: JwtUser, query: Record<string, string>) {
    const schoolId = await this.schoolId(user);
    const page = Math.max(1, Number.parseInt(query.page ?? '1', 10) || 1);
    const limit = Math.min(100, Math.max(1, Number.parseInt(query.limit ?? '25', 10) || 25));
    const scope = await this.accessibleWhere(user, schoolId, query.childId);
    const where: Prisma.LessonPlanWhereInput = {
      ...scope,
      ...(query.academicYear ? { academicYear: query.academicYear } : {}),
      ...(query.term ? { term: query.term } : {}),
      ...(query.section && (user.role === 'ADMIN' || user.role === 'SUPER_ADMIN') ? { classRoom: { section: query.section } } : {}),
      ...(query.classRoomId && (user.role === 'ADMIN' || user.role === 'SUPER_ADMIN') ? { classRoomId: query.classRoomId } : {}),
      ...(query.subjectId && (user.role === 'ADMIN' || user.role === 'SUPER_ADMIN') ? { subjectId: query.subjectId } : {}),
      ...(query.teacherId && (user.role === 'ADMIN' || user.role === 'SUPER_ADMIN') ? { teacherId: query.teacherId } : {}),
      ...(query.status && (user.role === 'ADMIN' || user.role === 'SUPER_ADMIN') ? { approvalStatus: query.status } : {}),
      ...(query.fromDate || query.toDate ? { plannedStartDate: { ...(query.fromDate ? { gte: new Date(query.fromDate) } : {}), ...(query.toDate ? { lte: new Date(query.toDate) } : {}) } } : {}),
      ...(query.search ? { OR: [
        { title: { contains: query.search, mode: 'insensitive' } },
        { topic: { contains: query.search, mode: 'insensitive' } },
        { chapterName: { contains: query.search, mode: 'insensitive' } },
        { unitName: { contains: query.search, mode: 'insensitive' } },
        { subject: { is: { name: { contains: query.search, mode: 'insensitive' } } } },
      ] } : {}),
    };
    const [items, total] = await this.prisma.$transaction([
      this.prisma.lessonPlan.findMany({ where, include: LESSON_PLAN_INCLUDE, orderBy: [{ plannedStartDate: 'asc' }, { createdAt: 'desc' }], skip: (page - 1) * limit, take: limit }),
      this.prisma.lessonPlan.count({ where }),
    ]);
    return { data: items.map((plan) => this.withRelationalContent(plan)), meta: { page, limit, total, pages: Math.ceil(total / limit) } };
  }

  async summary(user: JwtUser, childId?: string) {
    const schoolId = await this.schoolId(user);
    const where = await this.accessibleWhere(user, schoolId, childId);
    const [total, drafts, submitted, approved, revisions, rejected, completed, overdue] = await Promise.all([
      this.prisma.lessonPlan.count({ where }),
      this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: 'DRAFT' } }),
      this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: { in: ['SUBMITTED', 'UNDER_REVIEW'] } } }),
      this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: 'APPROVED' } }),
      this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: 'REVISION_REQUESTED' } }),
      this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: 'REJECTED' } }),
      this.prisma.lessonPlan.count({ where: { ...where, executionStatus: 'COMPLETED' } }),
      this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: 'APPROVED', executionStatus: { not: 'COMPLETED' }, plannedEndDate: { lt: new Date() } } }),
    ]);
    const summary: Record<string, unknown> = { total, drafts, submitted, approved, revisions, rejected, completed, overdue };
    const now = new Date();
    const todayStart = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const tomorrow = new Date(todayStart.getTime() + 24 * 60 * 60 * 1000);
    if (user.role === 'TEACHER') {
      summary.upcoming = await this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: 'APPROVED', plannedStartDate: { gte: todayStart } } });
    } else if (user.role === 'ADMIN' || user.role === 'SUPER_ADMIN') {
      const term = await this.prisma.lessonPlanTerm.findFirst({ where: { schoolId, isActive: true, startDate: { lte: now }, endDate: { gte: now } }, orderBy: { startDate: 'desc' } });
      if (term) {
        const [teachers, submittedTeachers] = await Promise.all([
          this.prisma.teacherProfile.findMany({ where: { schoolId, status: 'ACTIVE', classSubjects: { some: { isActive: true, classRoom: { schoolId, academicYear: term.academicYear } } } }, select: { userId: true } }),
          this.prisma.lessonPlan.findMany({ where: { schoolId, academicYear: term.academicYear, term: term.name, submittedAt: { not: null } }, distinct: ['teacherId'], select: { teacherId: true } }),
        ]);
        const submittedIds = new Set(submittedTeachers.map((item) => item.teacherId));
        summary.teachersYetToSubmit = teachers.filter((teacher) => !submittedIds.has(teacher.userId)).length;
      } else summary.teachersYetToSubmit = 0;
    } else {
      const studentIds = user.role === 'STUDENT' ? [user.id] : (await this.prisma.parentChild.findMany({ where: { parentId: user.id, ...(childId ? { childId } : {}), child: { studentProfile: { is: { schoolId, status: 'ACTIVE' } } } }, select: { childId: true } })).map((link) => link.childId);
      const students = studentIds.length ? await this.prisma.studentProfile.findMany({ where: { schoolId, userId: { in: studentIds }, status: 'ACTIVE' }, select: { userId: true, classRoomId: true } }) : [];
      const classRoomIds = [...new Set(students.map((student) => student.classRoomId).filter((id): id is string => Boolean(id)))];
      summary.today = await this.prisma.lessonPlan.count({ where: { ...where, plannedStartDate: { gte: todayStart, lt: tomorrow } } });
      summary.upcoming = await this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: 'APPROVED', plannedStartDate: { gte: tomorrow } } });
      if (classRoomIds.length && studentIds.length) {
        const assignments = await this.prisma.homeworkAssignment.findMany({
          where: { schoolId, classRoomId: { in: classRoomIds } },
          select: { submissions: { where: { studentId: { in: studentIds } }, select: { studentId: true } } },
        });
        summary.pendingHomework = assignments.reduce((total, assignment) => {
          const submittedBy = new Set(assignment.submissions.map((submission) => submission.studentId));
          return total + studentIds.filter((studentId) => !submittedBy.has(studentId)).length;
        }, 0);
      } else summary.pendingHomework = 0;
      const [plannedBySubject, completedBySubject] = await Promise.all([
        this.prisma.lessonPlan.groupBy({ by: ['subjectId'], where, _count: { _all: true } }),
        this.prisma.lessonPlan.groupBy({ by: ['subjectId'], where: { ...where, executionStatus: 'COMPLETED' }, _count: { _all: true } }),
      ]);
      const subjectIds = plannedBySubject.map((item) => item.subjectId);
      const subjectRows = subjectIds.length ? await this.prisma.subject.findMany({ where: { schoolId, id: { in: subjectIds } }, select: { id: true, name: true } }) : [] as { id: string; name: string }[];
      const completedById = new Map(completedBySubject.map((item) => [item.subjectId, item._count._all] as const));
      summary.coverageBySubject = plannedBySubject.map((item) => {
        const done = completedById.get(item.subjectId) ?? 0;
        return { subjectId: item.subjectId, subject: subjectRows.find((subject) => subject.id === item.subjectId)?.name ?? 'Subject', planned: item._count._all, completed: done, coveragePercent: item._count._all ? Math.round(done * 100 / item._count._all) : 0 };
      });
    }
    return summary;
  }

  async options(user: JwtUser) {
    const schoolId = await this.schoolId(user);
    if (user.role === 'TEACHER') {
      const teacher = await this.teacherProfile(user, schoolId);
      const assignments = await this.prisma.classSubject.findMany({
        where: { teacherProfileId: teacher.id, isActive: true, classRoom: { schoolId }, subject: { schoolId, isActive: true } },
        select: { classRoom: { select: { id: true, name: true, section: true, academicYear: true } }, subject: { select: { id: true, name: true } } },
        orderBy: [{ classRoom: { name: 'asc' } }, { subject: { name: 'asc' } }],
      });
      const [school, templates, schedule, terms] = await Promise.all([
        this.prisma.school.findUnique({ where: { id: schoolId }, select: { academicYear: true } }),
        this.prisma.lessonPlanTemplate.findMany({ where: { schoolId }, select: { id: true, name: true, description: true, content: true }, orderBy: { name: 'asc' } }),
        this.prisma.timetable.findMany({ where: { schoolId, teacherId: user.id }, include: { classRoom: { select: { name: true, section: true } } }, orderBy: [{ dayOfWeek: 'asc' }, { period: 'asc' }] }),
        this.prisma.lessonPlanTerm.findMany({ where: { schoolId, isActive: true }, select: { id: true, name: true, academicYear: true }, orderBy: { startDate: 'asc' } }),
      ]);
      return { assignments, templates, schedule, terms, academicYear: school?.academicYear };
    }
    if (user.role === 'STUDENT') {
      const profile = await this.prisma.studentProfile.findFirst({ where: { userId: user.id, schoolId, status: 'ACTIVE' }, include: { classRoom: { select: { id: true, name: true, section: true, academicYear: true } } } });
      return { classRoom: profile?.classRoom ?? null, academicYear: profile?.classRoom?.academicYear };
    }
    if (user.role === 'PARENT') {
      const links = await this.prisma.parentChild.findMany({ where: { parentId: user.id, child: { studentProfile: { is: { schoolId, status: 'ACTIVE' } } } }, select: { child: { select: { id: true, name: true, studentProfile: { select: { classRoom: { select: { name: true, section: true } } } } } } } });
      return { children: links.map((link) => ({ id: link.child.id, name: link.child.name, class: link.child.studentProfile?.classRoom ? `${link.child.studentProfile.classRoom.name} ${link.child.studentProfile.classRoom.section}` : '' })) };
    }
    const [classes, subjects, teachers, terms, school] = await Promise.all([
      this.prisma.classRoom.findMany({ where: { schoolId }, select: { id: true, name: true, section: true, academicYear: true }, orderBy: [{ name: 'asc' }, { section: 'asc' }] }),
      this.prisma.subject.findMany({ where: { schoolId, isActive: true }, select: { id: true, name: true }, orderBy: { name: 'asc' } }),
      this.prisma.teacherProfile.findMany({ where: { schoolId, status: 'ACTIVE' }, select: { userId: true, user: { select: { name: true } } }, orderBy: { user: { name: 'asc' } } }),
      this.prisma.lessonPlanTerm.findMany({ where: { schoolId }, select: { id: true, name: true, academicYear: true, startDate: true, endDate: true, submissionDeadline: true }, orderBy: [{ academicYear: 'desc' }, { startDate: 'asc' }] }),
      this.prisma.school.findUnique({ where: { id: schoolId }, select: { academicYear: true } }),
    ]);
    return { classes, subjects, teachers: teachers.map((teacher) => ({ id: teacher.userId, name: teacher.user.name })), terms, academicYear: school?.academicYear, academicYears: [...new Set(classes.map((item) => item.academicYear))] };
  }

  async terms(user: JwtUser) {
    const schoolId = await this.schoolId(user);
    return this.prisma.lessonPlanTerm.findMany({ where: { schoolId }, orderBy: [{ academicYear: 'desc' }, { startDate: 'asc' }] });
  }

  async createTerm(user: JwtUser, dto: LessonPlanTermDto) {
    const schoolId = await this.schoolId(user);
    if (!dto.academicYear.trim() || !dto.name.trim()) throw new BadRequestException('Academic year and term name are required');
    this.validateTermDates(dto);
    return this.prisma.lessonPlanTerm.upsert({
      where: { schoolId_academicYear_name: { schoolId, academicYear: dto.academicYear, name: dto.name } },
      create: { schoolId, academicYear: dto.academicYear, name: dto.name, startDate: new Date(dto.startDate), endDate: new Date(dto.endDate), submissionDeadline: dto.submissionDeadline ? new Date(dto.submissionDeadline) : null },
      update: { startDate: new Date(dto.startDate), endDate: new Date(dto.endDate), submissionDeadline: dto.submissionDeadline ? new Date(dto.submissionDeadline) : null, isActive: true },
    });
  }

  async updateTerm(user: JwtUser, id: string, dto: LessonPlanTermDto) {
    const schoolId = await this.schoolId(user);
    if (!dto.academicYear.trim() || !dto.name.trim()) throw new BadRequestException('Academic year and term name are required');
    this.validateTermDates(dto);
    const result = await this.prisma.lessonPlanTerm.updateMany({ where: { id, schoolId }, data: { academicYear: dto.academicYear, name: dto.name, startDate: new Date(dto.startDate), endDate: new Date(dto.endDate), submissionDeadline: dto.submissionDeadline ? new Date(dto.submissionDeadline) : null } });
    if (!result.count) throw new NotFoundException('Academic term not found');
    return this.prisma.lessonPlanTerm.findUnique({ where: { id } });
  }

  async templates(user: JwtUser) {
    const schoolId = await this.schoolId(user);
    return this.prisma.lessonPlanTemplate.findMany({ where: { schoolId }, orderBy: { name: 'asc' } });
  }

  async createTemplate(user: JwtUser, dto: LessonPlanTemplateDto) {
    const schoolId = await this.schoolId(user);
    if (!dto.name.trim()) throw new BadRequestException('Template name is required');
    return this.prisma.lessonPlanTemplate.upsert({
      where: { schoolId_name: { schoolId, name: dto.name.trim() } },
      create: { schoolId, createdById: user.id, name: dto.name.trim(), description: dto.description?.trim(), content: dto.content as Prisma.InputJsonValue },
      update: { description: dto.description?.trim(), content: dto.content as Prisma.InputJsonValue },
    });
  }

  private reportWhere(schoolId: string, query: Record<string, string> = {}): Prisma.LessonPlanWhereInput {
    const fromDate = query.fromDate ? new Date(query.fromDate) : undefined;
    const toDate = query.toDate ? new Date(query.toDate) : undefined;
    if ((fromDate && Number.isNaN(fromDate.getTime())) || (toDate && Number.isNaN(toDate.getTime()))) {
      throw new BadRequestException('Date filters must be valid ISO dates');
    }
    return {
      schoolId,
      ...(query.academicYear ? { academicYear: query.academicYear } : {}),
      ...(query.term ? { term: query.term } : {}),
      ...(query.classRoomId ? { classRoomId: query.classRoomId } : {}),
      ...(query.section ? { classRoom: { section: query.section } } : {}),
      ...(query.subjectId ? { subjectId: query.subjectId } : {}),
      ...(query.teacherId ? { teacherId: query.teacherId } : {}),
      ...(query.status ? { approvalStatus: query.status } : {}),
      ...(fromDate || toDate ? { plannedStartDate: { ...(fromDate ? { gte: fromDate } : {}), ...(toDate ? { lte: toDate } : {}) } } : {}),
      ...(query.search ? { OR: [
        { title: { contains: query.search, mode: 'insensitive' } },
        { topic: { contains: query.search, mode: 'insensitive' } },
        { chapterName: { contains: query.search, mode: 'insensitive' } },
        { subject: { is: { name: { contains: query.search, mode: 'insensitive' } } } },
      ] } : {}),
    };
  }

  async reports(user: JwtUser, query: Record<string, string> = {}) {
    const schoolId = await this.schoolId(user);
    const where = this.reportWhere(schoolId, query);
    const today = new Date();
    const [total, submitted, approved, completed, overdue, upcoming, byClass, completedByClass, bySubject, completedBySubject, byTeacher, teachers, plansWithDeadline] = await Promise.all([
      this.prisma.lessonPlan.count({ where }),
      this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: { in: ['SUBMITTED', 'UNDER_REVIEW'] } } }),
      this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: 'APPROVED' } }),
      this.prisma.lessonPlan.count({ where: { ...where, executionStatus: 'COMPLETED' } }),
      this.prisma.lessonPlan.count({ where: { ...where, approvalStatus: 'APPROVED', executionStatus: { not: 'COMPLETED' }, plannedEndDate: { lt: today } } }),
      this.prisma.lessonPlan.findMany({ where: { ...where, approvalStatus: 'APPROVED', executionStatus: { not: 'COMPLETED' }, plannedStartDate: { gte: today } }, include: { classRoom: { select: { name: true, section: true } }, subject: { select: { name: true } }, teacher: { select: { name: true } } }, orderBy: { plannedStartDate: 'asc' }, take: 10 }),
      this.prisma.lessonPlan.groupBy({ by: ['classRoomId'], where, _count: { _all: true } }),
      this.prisma.lessonPlan.groupBy({ by: ['classRoomId'], where: { ...where, executionStatus: 'COMPLETED' }, _count: { _all: true } }),
      this.prisma.lessonPlan.groupBy({ by: ['subjectId'], where, _count: { _all: true } }),
      this.prisma.lessonPlan.groupBy({ by: ['subjectId'], where: { ...where, executionStatus: 'COMPLETED' }, _count: { _all: true } }),
      this.prisma.lessonPlan.groupBy({ by: ['teacherId'], where, _count: { _all: true } }),
      this.prisma.teacherProfile.findMany({ where: { schoolId, status: 'ACTIVE', classSubjects: { some: { isActive: true, classRoom: { schoolId } } } }, select: { userId: true, user: { select: { name: true } } } }),
      this.prisma.lessonPlanTerm.findFirst({ where: { schoolId, isActive: true, submissionDeadline: { lte: today } }, orderBy: { submissionDeadline: 'desc' } }),
    ]);
    const classIds = byClass.map((item) => item.classRoomId);
    const subjectIds = bySubject.map((item) => item.subjectId);
    const teacherIds = byTeacher.map((item) => item.teacherId);
    const [classes, subjects, teacherUsers, submittedTeachers] = await Promise.all([
      classIds.length ? this.prisma.classRoom.findMany({ where: { id: { in: classIds }, schoolId }, select: { id: true, name: true, section: true } }) : [] as { id: string; name: string; section: string }[],
      subjectIds.length ? this.prisma.subject.findMany({ where: { id: { in: subjectIds }, schoolId }, select: { id: true, name: true } }) : [] as { id: string; name: string }[],
      teacherIds.length ? this.prisma.user.findMany({ where: { id: { in: teacherIds }, schoolId }, select: { id: true, name: true } }) : [],
      plansWithDeadline ? this.prisma.lessonPlan.findMany({ where: { schoolId, academicYear: plansWithDeadline.academicYear, term: plansWithDeadline.name, submittedAt: { not: null } }, select: { teacherId: true }, distinct: ['teacherId'] }) : [],
    ]);
    const teacherNames = new Map(teacherUsers.map((item) => [item.id, item.name] as const));
    const submittedIds = new Set(submittedTeachers.map((item) => item.teacherId));
    const completedClasses = new Map(completedByClass.map((item) => [item.classRoomId, item._count._all]));
    const completedSubjects = new Map(completedBySubject.map((item) => [item.subjectId, item._count._all]));
    return {
      totals: { total, submitted, approved, completed, overdue },
      classWise: byClass.map((item) => { const done = completedClasses.get(item.classRoomId) ?? 0; return { ...classes.find((row) => row.id === item.classRoomId), plans: item._count._all, completed: done, coveragePercent: item._count._all ? Math.round(done * 100 / item._count._all) : 0 }; }),
      subjectWise: bySubject.map((item) => { const done = completedSubjects.get(item.subjectId) ?? 0; return { ...subjects.find((row) => row.id === item.subjectId), plans: item._count._all, completed: done, coveragePercent: item._count._all ? Math.round(done * 100 / item._count._all) : 0 }; }),
      teacherWise: byTeacher.map((item) => ({ teacherId: item.teacherId, teacher: teacherNames.get(item.teacherId) ?? 'Teacher', plans: item._count._all })),
      teachersYetToSubmit: plansWithDeadline ? teachers.filter((teacher) => !submittedIds.has(teacher.userId)).map((teacher) => ({ id: teacher.userId, name: teacher.user.name })) : [],
      upcoming,
    };
  }

  async exportReport(user: JwtUser, format: string, query: Record<string, string> = {}) {
    if (!format || !['pdf', 'xlsx'].includes(format.toLowerCase())) throw new BadRequestException('Choose pdf or xlsx format');
    const schoolId = await this.schoolId(user);
    const where = this.reportWhere(schoolId, query);
    const count = await this.prisma.lessonPlan.count({ where });
    if (count > 5000) throw new BadRequestException('The export is limited to 5,000 plans. Apply filters or export a smaller academic period.');
    const [school, plans] = await Promise.all([
      this.prisma.school.findUnique({ where: { id: schoolId }, select: { name: true, academicYear: true } }),
      this.prisma.lessonPlan.findMany({ where, include: { classRoom: { select: { name: true, section: true } }, subject: { select: { name: true } }, teacher: { select: { name: true } } }, orderBy: { plannedStartDate: 'asc' }, take: 5000 }),
    ]);
    const rows = plans.map((plan) => ({
      Teacher: plan.teacher.name,
      Class: `${plan.classRoom.name} ${plan.classRoom.section}`,
      Subject: plan.subject.name,
      Unit: plan.unitName ?? '',
      Chapter: plan.chapterName ?? '',
      Topic: plan.topic,
      Title: plan.title,
      'Planned Start': plan.plannedStartDate.toISOString().slice(0, 10),
      'Planned End': plan.plannedEndDate.toISOString().slice(0, 10),
      Approval: plan.approvalStatus,
      Progress: plan.executionStatus,
      'Review Remarks': plan.reviewRemarks ?? '',
    }));
    const safeDate = new Date().toISOString().slice(0, 10);
    if (format.toLowerCase() === 'xlsx') {
      const sheet = XLSX.utils.json_to_sheet(rows);
      const workbook = XLSX.utils.book_new();
      XLSX.utils.book_append_sheet(workbook, sheet, 'Lesson Plans');
      return { buffer: XLSX.write(workbook, { type: 'buffer', bookType: 'xlsx' }) as Buffer, contentType: 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet', fileName: `lesson-plans-${safeDate}.xlsx` };
    }
    const buffer = await new Promise<Buffer>((resolve, reject) => {
      const document = new PDFDocument({ size: 'A4', layout: 'landscape', margin: 28 });
      const chunks: Buffer[] = [];
      document.on('data', (chunk: Buffer) => chunks.push(chunk));
      document.on('end', () => resolve(Buffer.concat(chunks)));
      document.on('error', reject);
      document.fontSize(16).font('Helvetica-Bold').text(school?.name ?? 'School');
      document.fontSize(12).text(`Lesson plan report · AY ${school?.academicYear ?? ''}`);
      document.fontSize(8).fillColor('#555').text(`Generated ${new Date().toISOString()} · ${rows.length} plans`);
      document.moveDown();
      const columns: [keyof (typeof rows)[number], string, number][] = [
        ['Teacher', 'Teacher', 75], ['Class', 'Class', 55], ['Subject', 'Subject', 65], ['Title', 'Title', 110], ['Topic', 'Topic', 115], ['Planned Start', 'Start', 60], ['Planned End', 'End', 60], ['Approval', 'Approval', 70], ['Progress', 'Progress', 65],
      ];
      const drawRow = (values: string[], bold = false) => {
        if (document.y > 540) document.addPage();
        let x = 28;
        const y = document.y;
        document.font(bold ? 'Helvetica-Bold' : 'Helvetica').fontSize(7).fillColor('#111');
        for (let i = 0; i < columns.length; i++) {
          document.text(values[i] ?? '', x, y, { width: columns[i][2], height: 25, ellipsis: true });
          x += columns[i][2];
        }
        document.y = y + 22;
        document.moveTo(28, document.y).lineTo(814, document.y).strokeColor('#ddd').stroke();
      };
      drawRow(columns.map((column) => column[1]), true);
      for (const row of rows) drawRow(columns.map((column) => String(row[column[0]] ?? '')));
      document.end();
    });
    return { buffer, contentType: 'application/pdf', fileName: `lesson-plans-${safeDate}.pdf` };
  }

  private validateTermDates(dto: LessonPlanTermDto) {
    if (new Date(dto.endDate) < new Date(dto.startDate)) throw new BadRequestException('Term end date must be on or after its start date');
    if (dto.submissionDeadline && new Date(dto.submissionDeadline) > new Date(dto.endDate)) throw new BadRequestException('Submission deadline cannot be after the term end date');
  }

  async create(user: JwtUser, dto: SaveLessonPlanDto) {
    const schoolId = await this.schoolId(user);
    await this.validateAssignment(user, dto, schoolId);
    const normalized = this.normalizeContent(dto.content, dto.attachmentUrls ?? []);
    const plan = await this.prisma.lessonPlan.create({ data: {
      schoolId, classRoomId: dto.classRoomId, subjectId: dto.subjectId, teacherId: user.id,
      academicYear: dto.academicYear, term: dto.term, unitName: dto.unitName, chapterName: dto.chapterName,
      topic: dto.topic, title: dto.title, content: normalized.content as Prisma.InputJsonValue,
      attachmentUrls: dto.attachmentUrls ?? [], plannedStartDate: new Date(dto.plannedStartDate), plannedEndDate: new Date(dto.plannedEndDate), periods: dto.periods ?? 1,
      objectives: { create: normalized.objectives },
      activities: { create: normalized.activities },
      resources: { create: normalized.resources },
      assessments: { create: normalized.assessments },
      attachments: { create: normalized.attachments.map((attachment) => ({ ...attachment, uploaderId: user.id })) },
    }, include: LESSON_PLAN_INCLUDE });
    await this.record(plan.id, user.id, 'CREATED', null, plan as unknown as Prisma.InputJsonValue);
    return this.withRelationalContent(plan);
  }

  async update(user: JwtUser, id: string, dto: SaveLessonPlanDto) {
    const schoolId = await this.schoolId(user);
    await this.validateAssignment(user, dto, schoolId);
    const existing = await this.prisma.lessonPlan.findFirst({ where: { id, schoolId, teacherId: user.id } });
    if (!existing) throw new NotFoundException('Lesson plan not found');
    if (!['DRAFT', 'REVISION_REQUESTED'].includes(existing.approvalStatus)) throw new BadRequestException('Only drafts and plans returned for correction can be edited');
    const normalized = this.normalizeContent(dto.content, dto.attachmentUrls ?? []);
    const plan = await this.prisma.lessonPlan.update({ where: { id }, data: {
      classRoomId: dto.classRoomId, subjectId: dto.subjectId, academicYear: dto.academicYear, term: dto.term,
      unitName: dto.unitName, chapterName: dto.chapterName, topic: dto.topic, title: dto.title,
      content: normalized.content as Prisma.InputJsonValue, attachmentUrls: dto.attachmentUrls ?? [],
      plannedStartDate: new Date(dto.plannedStartDate), plannedEndDate: new Date(dto.plannedEndDate), periods: dto.periods ?? 1,
      approvalStatus: 'DRAFT', reviewRemarks: null,
      submittedAt: null,
      reviewedAt: null,
      reviewedById: null,
      objectives: { deleteMany: {}, create: normalized.objectives },
      activities: { deleteMany: {}, create: normalized.activities },
      resources: { deleteMany: {}, create: normalized.resources },
      assessments: { deleteMany: {}, create: normalized.assessments },
      attachments: { deleteMany: {}, create: normalized.attachments.map((attachment) => ({ ...attachment, uploaderId: user.id })) },
    }, include: LESSON_PLAN_INCLUDE });
    await this.record(id, user.id, 'UPDATED', null, plan as unknown as Prisma.InputJsonValue);
    return this.withRelationalContent(plan);
  }

  async submit(user: JwtUser, id: string) {
    const schoolId = await this.schoolId(user);
    const plan = await this.prisma.lessonPlan.findFirst({ where: { id, schoolId, teacherId: user.id } });
    if (!plan) throw new NotFoundException('Lesson plan not found');
    if (!['DRAFT', 'REVISION_REQUESTED'].includes(plan.approvalStatus)) throw new BadRequestException('This plan cannot be submitted in its current status');
    const updated = await this.prisma.lessonPlan.update({ where: { id }, data: { approvalStatus: 'SUBMITTED', submittedAt: new Date(), reviewRemarks: null } });
    await this.record(id, user.id, 'SUBMITTED');
    const admins = await this.prisma.user.findMany({ where: { schoolId, role: 'ADMIN', status: 'ACTIVE' }, select: { id: true } });
    await this.notifications.createNotifications(admins.map((admin) => admin.id), { actorId: user.id, type: 'LESSON_PLAN_SUBMITTED', title: 'Lesson plan submitted', message: `${plan.title} is ready for approval.`, entityId: id, entityType: 'LESSON_PLAN' });
    return updated;
  }

  async review(user: JwtUser, id: string, dto: ReviewLessonPlanDto) {
    const schoolId = await this.schoolId(user);
    if (!['APPROVED', 'REVISION_REQUESTED', 'REJECTED'].includes(dto.decision)) throw new BadRequestException('Invalid review decision');
    if (dto.decision !== 'APPROVED' && !dto.remarks?.trim()) throw new BadRequestException('Remarks are required for corrections or rejection');
    const plan = await this.prisma.lessonPlan.findFirst({ where: { id, schoolId, approvalStatus: { in: ['SUBMITTED', 'UNDER_REVIEW'] } } });
    if (!plan) throw new NotFoundException('Submitted lesson plan not found');
    const updated = await this.prisma.lessonPlan.update({ where: { id }, data: {
      approvalStatus: dto.decision,
      reviewedAt: new Date(),
      reviewedById: user.id,
      reviewRemarks: dto.remarks?.trim() ?? null,
      approvals: { create: { reviewerId: user.id, decision: dto.decision, remarks: dto.remarks?.trim() ?? null } },
    } });
    await this.record(id, user.id, dto.decision, dto.remarks);
    if (dto.decision === 'APPROVED') await this.notifyClass(plan.classRoomId, schoolId, user.id, plan, 'LESSON_PLAN_PUBLISHED', 'New lesson plan', 'A new approved lesson plan is available.');
    else await this.notifications.createNotification({ recipientId: plan.teacherId, actorId: user.id, type: 'LESSON_PLAN_REVIEW', title: dto.decision === 'REJECTED' ? 'Lesson plan rejected' : 'Corrections requested', message: dto.remarks!.trim(), entityId: id, entityType: 'LESSON_PLAN' });
    return updated;
  }

  async progress(user: JwtUser, id: string, dto: UpdateLessonProgressDto) {
    const schoolId = await this.schoolId(user);
    if (!['IN_PROGRESS', 'COMPLETED'].includes(dto.status)) throw new BadRequestException('Invalid lesson progress status');
    const plan = await this.prisma.lessonPlan.findFirst({ where: { id, schoolId, teacherId: user.id, approvalStatus: 'APPROVED' } });
    if (!plan) throw new NotFoundException('Approved lesson plan not found');
    const updated = await this.prisma.lessonPlan.update({ where: { id }, data: {
      executionStatus: dto.status,
      teachingNotes: [dto.teachingNotes, dto.studentUnderstanding ? `Student understanding: ${dto.studentUnderstanding}` : null, dto.learningDifficulties ? `Learning difficulties: ${dto.learningDifficulties}` : null].filter(Boolean).join('\n') || undefined,
      actualCompletedAt: dto.status === 'COMPLETED' ? new Date() : null,
      progressRecords: { create: { teacherId: user.id, status: dto.status, actualCompletedAt: dto.status === 'COMPLETED' ? new Date() : null, teachingNotes: dto.teachingNotes, studentUnderstanding: dto.studentUnderstanding, learningDifficulties: dto.learningDifficulties } },
    } });
    await this.record(id, user.id, dto.status, dto.teachingNotes);
    if (dto.status === 'COMPLETED') await this.notifyClass(plan.classRoomId, schoolId, user.id, plan, 'LESSON_PLAN_COMPLETED', 'Lesson completed', `${plan.title} has been marked completed.`);
    return updated;
  }

  async createHomework(user: JwtUser, id: string, dto: CreateLessonHomeworkDto) {
    const schoolId = await this.schoolId(user);
    const plan = await this.prisma.lessonPlan.findFirst({
      where: { id, schoolId, teacherId: user.id, approvalStatus: 'APPROVED' },
      include: { subject: { select: { name: true } } },
    });
    if (!plan) throw new NotFoundException('Approved lesson plan not found');
    const dueDate = new Date(dto.dueDate);
    if (Number.isNaN(dueDate.getTime())) throw new BadRequestException('Invalid homework due date');
    const teacher = await this.teacherProfile(user, schoolId);
    const assigned = await this.prisma.classSubject.findFirst({ where: { teacherProfileId: teacher.id, classRoomId: plan.classRoomId, subjectId: plan.subjectId, isActive: true } });
    if (!assigned) throw new ForbiddenException('This class and subject are not assigned to you');
    const assignment = await this.prisma.homeworkAssignment.create({ data: {
      schoolId, classRoomId: plan.classRoomId, lessonPlanId: plan.id, teacherId: user.id,
      assignedTeacherId: user.id, subject: plan.subject.name, title: dto.title.trim(),
      description: dto.description.trim(), dueDate,
    } });
    const students = await this.prisma.studentProfile.findMany({ where: { schoolId, classRoomId: plan.classRoomId, status: 'ACTIVE' }, select: { userId: true } });
    const studentIds = students.map((student) => student.userId);
    const parents = studentIds.length ? await this.prisma.parentChild.findMany({ where: { childId: { in: studentIds } }, select: { parentId: true } }) : [];
    await this.notifications.createNotifications([...new Set([...studentIds, ...parents.map((parent) => parent.parentId)])], {
      actorId: user.id, type: 'HOMEWORK_ASSIGNED', title: `New homework: ${assignment.title}`,
      message: `${assignment.subject} is linked to ${plan.title}. Due ${dueDate.toLocaleDateString('en-US')}.`,
      entityId: assignment.id, entityType: 'HOMEWORK',
    });
    await this.record(plan.id, user.id, 'HOMEWORK_ASSIGNED', assignment.title);
    return assignment;
  }

  async history(user: JwtUser, id: string) {
    const schoolId = await this.schoolId(user);
    const scope = await this.accessibleWhere(user, schoolId);
    const plan = await this.prisma.lessonPlan.findFirst({ where: { id, ...scope }, select: { id: true } });
    if (!plan) throw new NotFoundException('Lesson plan not found');
    const [history, approvals, progress] = await Promise.all([
      this.prisma.lessonPlanHistory.findMany({ where: { lessonPlanId: id }, include: { actor: { select: { id: true, name: true, role: true } } }, orderBy: { createdAt: 'desc' } }),
      this.prisma.lessonPlanApproval.findMany({ where: { lessonPlanId: id }, include: { reviewer: { select: { id: true, name: true, role: true } } }, orderBy: { decidedAt: 'desc' } }),
      this.prisma.lessonPlanProgress.findMany({ where: { lessonPlanId: id }, include: { teacher: { select: { id: true, name: true, role: true } } }, orderBy: { createdAt: 'desc' } }),
    ]);
    return [
      ...history.map((item) => ({ id: item.id, action: item.action, remarks: item.remarks, createdAt: item.createdAt, actor: item.actor })),
      ...approvals.map((item) => ({ id: item.id, action: item.decision, remarks: item.remarks, createdAt: item.decidedAt, actor: item.reviewer })),
      ...progress.map((item) => ({ id: item.id, action: item.status, remarks: item.teachingNotes, createdAt: item.createdAt, actor: item.teacher })),
    ].sort((a, b) => b.createdAt.getTime() - a.createdAt.getTime());
  }

  private async notifyClass(classRoomId: string, schoolId: string, actorId: string, plan: { id: string; title: string }, type: string, title: string, message: string) {
    const students = await this.prisma.studentProfile.findMany({ where: { schoolId, classRoomId, status: 'ACTIVE' }, select: { userId: true } });
    const studentIds = students.map((student) => student.userId);
    const parentLinks = studentIds.length ? await this.prisma.parentChild.findMany({ where: { childId: { in: studentIds } }, select: { parentId: true } }) : [];
    await this.notifications.createNotifications([...studentIds, ...parentLinks.map((link) => link.parentId)], { actorId, type, title, message, entityId: plan.id, entityType: 'LESSON_PLAN' });
  }

  private async record(lessonPlanId: string, actorId: string, action: string, remarks?: string | null, snapshot?: Prisma.InputJsonValue) {
    const jsonSnapshot = snapshot === undefined
      ? undefined
      : JSON.parse(JSON.stringify(snapshot)) as Prisma.InputJsonValue;
    return this.prisma.lessonPlanHistory.create({ data: { lessonPlanId, actorId, action, remarks: remarks ?? null, snapshot: jsonSnapshot } });
  }
}
