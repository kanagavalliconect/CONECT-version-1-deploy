import {
  Injectable,
  NotFoundException,
  ForbiddenException,
  BadRequestException,
  Logger,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  CreateLessonPlanDto,
  UpdateLessonPlanDto,
  LessonPlanQueryDto,
  ApproveLessonPlanDto,
  LessonPlanProgressDto,
} from './dto/lesson-plan.dto';
import * as fs from 'fs';
import * as path from 'path';

const UPLOAD_DIR = path.resolve(process.cwd(), 'uploads/lesson-plans');

@Injectable()
export class LessonPlanService {
  private readonly logger = new Logger(LessonPlanService.name);

  constructor(private prisma: PrismaService) {}

  // ─────────────────────────────────────────────
  // Helpers
  // ─────────────────────────────────────────────

  private resolveCollege(user: JwtUser): string {
    if (user.role === 'SUPER_ADMIN') return user.collegeId;
    if (!user.collegeId) throw new ForbiddenException('No college assigned');
    return user.collegeId;
  }

  private assertCollegeAccess(user: JwtUser, collegeId: string): void {
    if (user.role === 'SUPER_ADMIN') return;
    if (user.collegeId !== collegeId) {
      throw new ForbiddenException('Cross-college access denied');
    }
  }

  private ensureUploadDir() {
    if (!fs.existsSync(UPLOAD_DIR)) {
      fs.mkdirSync(UPLOAD_DIR, { recursive: true });
    }
  }

  private saveFile(
    buffer: Buffer,
    originalName: string,
  ): { fileName: string; fileUrl: string; fileSize: number; mimeType: string } {
    this.ensureUploadDir();
    const unique = Date.now() + '-' + Math.round(Math.random() * 1e9);
    const ext = path.extname(originalName);
    const fileName = unique + ext;
    const filePath = path.join(UPLOAD_DIR, fileName);
    fs.writeFileSync(filePath, buffer);
    return {
      fileName: originalName,
      fileUrl: `/uploads/lesson-plans/${fileName}`,
      fileSize: buffer.length,
      mimeType: this.mimeType(ext),
    };
  }

  private mimeType(ext: string): string {
    const map: Record<string, string> = {
      '.pdf': 'application/pdf',
      '.doc': 'application/msword',
      '.docx':
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      '.ppt': 'application/vnd.ms-powerpoint',
      '.pptx':
        'application/vnd.openxmlformats-officedocument.presentationml.presentation',
      '.xls': 'application/vnd.ms-excel',
      '.xlsx':
        'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
      '.jpg': 'image/jpeg',
      '.jpeg': 'image/jpeg',
      '.png': 'image/png',
      '.txt': 'text/plain',
    };
    return map[ext.toLowerCase()] || 'application/octet-stream';
  }

  private async recordHistory(
    tx: any,
    lessonPlanId: string,
    action: string,
    user: JwtUser | null,
    metadata?: any,
  ) {
    await tx.lessonPlanHistory.create({
      data: {
        lessonPlanId,
        action,
        actorId: user?.id ?? null,
        actorName: user?.name ?? null,
        actorRole: user?.role ?? null,
        metadata: metadata ?? null,
      },
    });
  }

  // ─────────────────────────────────────────────
  // CREATE (Faculty)
  // ─────────────────────────────────────────────

  async create(user: JwtUser, dto: CreateLessonPlanDto) {
    const collegeId = this.resolveCollege(user);
    this.assertCollegeAccess(user, collegeId);
    const staffId = await this.resolveStaffId(user, collegeId);

    // Validate the subject belongs to the course offering & semester
    const courseOffering = await this.prisma.courseOffering.findFirst({
      where: { id: dto.courseOfferingId, collegeId },
      include: {
        courseSubjects: {
          where: { subjectId: dto.subjectId, semesterId: dto.semesterId },
        },
      },
    });
    if (!courseOffering) {
      throw new NotFoundException('Course offering not found for this college');
    }
    if (courseOffering.courseSubjects.length === 0) {
      throw new BadRequestException(
        'Subject is not assigned to this course offering / semester',
      );
    }

    // Validate faculty teaching assignment for this subject/semester
    const teaching = await this.prisma.teachingAssignment.findFirst({
      where: {
        collegeId,
        staffId,
        courseOfferingId: dto.courseOfferingId,
        semesterId: dto.semesterId,
        subjectId: dto.subjectId,
      },
    });
    if (!teaching) {
      throw new ForbiddenException(
        'You are not assigned to teach this subject in this semester',
      );
    }

    const plannedStart = new Date(dto.plannedStartDate);
    const plannedEnd = new Date(dto.plannedEndDate);
    if (plannedEnd < plannedStart) {
      throw new BadRequestException(
        'Planned end date must be after start date',
      );
    }

    return this.prisma.$transaction(async (tx) => {
      const lessonPlan = await tx.lessonPlan.create({
        data: {
          collegeId,
          academicYearId: dto.academicYearId,
          termId: dto.termId ?? null,
          courseOfferingId: dto.courseOfferingId,
          semesterId: dto.semesterId,
          subjectId: dto.subjectId,
          staffId,
          batchDivision: dto.batchDivision,
          unit: dto.unit ?? null,
          chapter: dto.chapter ?? null,
          topic: dto.topic,
          lessonTitle: dto.lessonTitle ?? null,
          learningObjectives: dto.learningObjectives ?? null,
          previousKnowledge: dto.previousKnowledge ?? null,
          teachingMethodology: dto.teachingMethodology ?? null,
          teachingAids: dto.teachingAids ?? null,
          learningMaterials: dto.learningMaterials ?? null,
          classroomActivities: dto.classroomActivities ?? null,
          studentActivities: dto.studentActivities ?? null,
          homework: dto.homework ?? null,
          assessmentMethod: dto.assessmentMethod ?? null,
          expectedLearningOutcomes: dto.expectedLearningOutcomes ?? null,
          plannedStartDate: plannedStart,
          plannedEndDate: plannedEnd,
          numberOfPeriods: dto.numberOfPeriods ?? null,
          referenceMaterials: dto.referenceMaterials ?? null,
          approvalStatus: 'DRAFT',
          executionStatus: 'NOT_STARTED',
          isPublished: false,
        },
        include: {
          objectives: true,
          resources: true,
          activities: true,
          assessments: true,
        },
      });

      const nest = (arr: any[] | undefined, createFn: (x: any) => any) =>
        (arr ?? []).map(createFn);

      await tx.lessonPlanObjective.createMany({
        data: nest(dto.objectives, (o) => ({
          lessonPlanId: lessonPlan.id,
          description: o.description,
          order: o.order ?? 1,
        })),
        skipDuplicates: true,
      });
      await tx.lessonPlanResource.createMany({
        data: nest(dto.resources, (r) => ({
          lessonPlanId: lessonPlan.id,
          title: r.title,
          type: r.type ?? null,
          url: r.url ?? null,
        })),
        skipDuplicates: true,
      });
      await tx.lessonPlanActivity.createMany({
        data: nest(dto.activities, (a) => ({
          lessonPlanId: lessonPlan.id,
          title: a.title,
          description: a.description ?? null,
          order: a.order ?? 1,
        })),
        skipDuplicates: true,
      });
      await tx.lessonPlanAssessment.createMany({
        data: nest(dto.assessments, (a) => ({
          lessonPlanId: lessonPlan.id,
          type: a.type ?? null,
          description: a.description ?? null,
          marks: a.marks ?? null,
        })),
        skipDuplicates: true,
      });

      await tx.lessonPlanProgress.create({
        data: {
          lessonPlanId: lessonPlan.id,
          status: 'NOT_STARTED',
        },
      });

      await this.recordHistory(tx, lessonPlan.id, 'created', user, {
        topic: lessonPlan.topic,
        status: 'DRAFT',
      });

      return tx.lessonPlan.findUnique({
        where: { id: lessonPlan.id },
        include: {
          objectives: true,
          resources: true,
          activities: true,
          assessments: true,
          progress: true,
        },
      });
    });
  }

  // ─────────────────────────────────────────────
  // TEACHER OPTIONS — dropdown data for create form
  // ─────────────────────────────────────────────

  private async resolveStaffId(user: JwtUser, collegeId: string): Promise<string> {
    const staff = await this.prisma.staff.findFirst({
      where: { collegeId, userId: user.id },
      select: { id: true },
    });
    if (!staff) throw new ForbiddenException('No staff record linked to your account');
    return staff.id;
  }

  async getTeacherOptions(user: JwtUser) {
    const collegeId = this.resolveCollege(user);
    this.assertCollegeAccess(user, collegeId);
    const staffId = await this.resolveStaffId(user, collegeId);

    // Try resolved staffId first; fall back to user.id for legacy data
    let assignments = await this.prisma.teachingAssignment.findMany({
      where: { collegeId, staffId },
      include: {
        courseOffering: { include: { course: true, academicYear: true } },
        semester: true,
        subject: true,
      },
    });
    if (assignments.length === 0) {
      assignments = await this.prisma.teachingAssignment.findMany({
        where: { collegeId, staffId: user.id },
        include: {
          courseOffering: { include: { course: true, academicYear: true } },
          semester: true,
          subject: true,
        },
      });
    }

    // Distinct lists for cascading dropdowns
    const academicYearMap = new Map<string, any>();
    const courseOfferingMap = new Map<string, any>();
    const semesterMap = new Map<string, any>();
    const subjectMap = new Map<string, any>();

    for (const a of assignments) {
      academicYearMap.set(a.courseOffering.academicYear.id, a.courseOffering.academicYear);
      courseOfferingMap.set(a.courseOffering.id, a.courseOffering);
      semesterMap.set(a.semester.id, a.semester);
      subjectMap.set(a.subject.id, a.subject);
    }

    return {
      assignments,
      academicYears: Array.from(academicYearMap.values()),
      courseOfferings: Array.from(courseOfferingMap.values()),
      semesters: Array.from(semesterMap.values()),
      subjects: Array.from(subjectMap.values()),
    };
  }

  async getTeacherBatchDivisions(user: JwtUser) {
    const collegeId = this.resolveCollege(user);
    this.assertCollegeAccess(user, collegeId);
    const staffId = await this.resolveStaffId(user, collegeId);

    // Try resolved staffId first; fall back to user.id for legacy data
    let plans = await this.prisma.lessonPlan.findMany({
      where: { collegeId, staffId },
      select: { batchDivision: true },
    });
    if (plans.length === 0) {
      plans = await this.prisma.lessonPlan.findMany({
        where: { collegeId, staffId: user.id },
        select: { batchDivision: true },
      });
    }

    const divisions = [...new Set(plans.map((p) => p.batchDivision).filter(Boolean))];
    return { batchDivisions: divisions };
  }

  // ─────────────────────────────────────────────
  // LIST (Admin / Faculty / Student / Parent)
  // ─────────────────────────────────────────────

  async list(user: JwtUser, query: LessonPlanQueryDto) {
    const collegeId = this.resolveCollege(user);
    const role = user.role;
    const page = Math.max(parseInt(String(query.page ?? '1')), 1);
    const take = Math.min(
      Math.max(parseInt(String(query.take ?? '20')), 1),
      100,
    );

    const where: any = { collegeId };

    // Role-based scoping
    if (role === 'COLLEGE_FACULTY') {
      const staffId = await this.resolveStaffId(user, collegeId);
      where.staffId = staffId;
    } else if (
      role === 'COLLEGE_STUDENT' ||
      role === 'PARENT' ||
      role === 'STUDENT'
    ) {
      where.approvalStatus = 'APPROVED';
      where.isPublished = true;
      // Student/parent see only their enrolled course/semester/subjects - resolved via enrollment
      // For now scope by college + approved published; the frontend further filters by child's enrollment
    }

    // Filters
    if (query.search) {
      where.OR = [
        { topic: { contains: query.search, mode: 'insensitive' } },
        { lessonTitle: { contains: query.search, mode: 'insensitive' } },
        { subject: { name: { contains: query.search, mode: 'insensitive' } } },
        { staff: { name: { contains: query.search, mode: 'insensitive' } } },
        { batchDivision: { contains: query.search, mode: 'insensitive' } },
        { chapter: { contains: query.search, mode: 'insensitive' } },
        { unit: { contains: query.search, mode: 'insensitive' } },
      ];
    }
    if (query.academicYearId) where.academicYearId = query.academicYearId;
    if (query.termId) where.termId = query.termId;
    if (query.courseOfferingId) where.courseOfferingId = query.courseOfferingId;
    if (query.semesterId) where.semesterId = query.semesterId;
    if (query.subjectId) where.subjectId = query.subjectId;
    if (query.staffId) where.staffId = query.staffId;
    if (query.approvalStatus) where.approvalStatus = query.approvalStatus;
    if (query.executionStatus) where.executionStatus = query.executionStatus;
    if (query.startDate || query.endDate) {
      where.plannedStartDate = {};
      if (query.startDate)
        where.plannedStartDate.gte = new Date(query.startDate);
      if (query.endDate) where.plannedStartDate.lte = new Date(query.endDate);
    }

    const [data, total] = await Promise.all([
      this.prisma.lessonPlan.findMany({
        where,
        distinct: ['id'],
        orderBy: { updatedAt: 'desc' },
        skip: (page - 1) * take,
        take,
        include: {
          subject: { select: { id: true, name: true, code: true } },
          staff: { select: { id: true, name: true, employeeId: true } },
          semester: { select: { id: true, name: true, semesterNumber: true } },
          progress: true,
          _count: { select: { attachments: true, approvals: true } },
        },
      }),
      this.prisma.lessonPlan.count({ where }),
    ]);

    return {
      data,
      meta: {
        total,
        page,
        take,
        totalPages: Math.ceil(total / take),
        hasNext: page * take < total,
      },
    };
  }

  // ─────────────────────────────────────────────
  // GET ONE
  // ─────────────────────────────────────────────

  async getOne(user: JwtUser, id: string) {
    const collegeId = this.resolveCollege(user);
    const role = user.role;

    const lp = await this.prisma.lessonPlan.findFirst({
      where: { id, collegeId },
      include: {
        objectives: { orderBy: { order: 'asc' } },
        resources: true,
        activities: { orderBy: { order: 'asc' } },
        assessments: true,
        attachments: { orderBy: { uploadedAt: 'desc' } },
        approvals: { orderBy: { createdAt: 'desc' } },
        progress: true,
        subject: true,
        staff: {
          select: { id: true, name: true, employeeId: true, email: true },
        },
        semester: true,
        courseOffering: { include: { course: true } },
        histories: { orderBy: { createdAt: 'desc' }, take: 50 },
      },
    });
    if (!lp) throw new NotFoundException('Lesson plan not found');

    // Role-based visibility
    if (role === 'COLLEGE_FACULTY') {
      const staffId = await this.resolveStaffId(user, collegeId);
      if (lp.staffId !== staffId) {
        throw new ForbiddenException('You can only view your own lesson plans');
      }
    }
    if (role === 'COLLEGE_STUDENT' || role === 'PARENT' || role === 'STUDENT') {
      if (lp.approvalStatus !== 'APPROVED' || !lp.isPublished) {
        throw new ForbiddenException('Lesson plan is not published');
      }
    }

    return lp;
  }

  // ─────────────────────────────────────────────
  // UPDATE (Faculty - own draft/submitted)
  // ─────────────────────────────────────────────

  async update(user: JwtUser, id: string, dto: UpdateLessonPlanDto) {
    const collegeId = this.resolveCollege(user);
    const staffId = await this.resolveStaffId(user, collegeId);

    const existing = await this.prisma.lessonPlan.findFirst({
      where: { id, collegeId },
    });
    if (!existing) throw new NotFoundException('Lesson plan not found');
    if (existing.staffId !== staffId) {
      throw new ForbiddenException('You can only edit your own lesson plans');
    }
    if (
      !['DRAFT', 'REVISION_REQUESTED', 'REJECTED'].includes(
        existing.approvalStatus,
      )
    ) {
      throw new BadRequestException(
        'Lesson plan cannot be edited in current status',
      );
    }

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.lessonPlan.update({
        where: { id },
        data: {
          academicYearId: dto.academicYearId,
          termId: dto.termId ?? null,
          courseOfferingId: dto.courseOfferingId,
          semesterId: dto.semesterId,
          subjectId: dto.subjectId,
          batchDivision: dto.batchDivision,
          unit: dto.unit ?? null,
          chapter: dto.chapter ?? null,
          topic: dto.topic,
          lessonTitle: dto.lessonTitle ?? null,
          learningObjectives: dto.learningObjectives ?? null,
          previousKnowledge: dto.previousKnowledge ?? null,
          teachingMethodology: dto.teachingMethodology ?? null,
          teachingAids: dto.teachingAids ?? null,
          learningMaterials: dto.learningMaterials ?? null,
          classroomActivities: dto.classroomActivities ?? null,
          studentActivities: dto.studentActivities ?? null,
          homework: dto.homework ?? null,
          assessmentMethod: dto.assessmentMethod ?? null,
          expectedLearningOutcomes: dto.expectedLearningOutcomes ?? null,
          plannedStartDate: new Date(dto.plannedStartDate),
          plannedEndDate: new Date(dto.plannedEndDate),
          numberOfPeriods: dto.numberOfPeriods ?? null,
          referenceMaterials: dto.referenceMaterials ?? null,
          // reset to draft when faculty resubmits after correction
          approvalStatus:
            existing.approvalStatus === 'REVISION_REQUESTED'
              ? 'DRAFT'
              : existing.approvalStatus,
        },
        include: {
          objectives: true,
          resources: true,
          activities: true,
          assessments: true,
        },
      });

      // Replace nested items
      await tx.lessonPlanObjective.deleteMany({ where: { lessonPlanId: id } });
      await tx.lessonPlanResource.deleteMany({ where: { lessonPlanId: id } });
      await tx.lessonPlanActivity.deleteMany({ where: { lessonPlanId: id } });
      await tx.lessonPlanAssessment.deleteMany({ where: { lessonPlanId: id } });

      const nest = (arr: any[] | undefined, createFn: (x: any) => any) =>
        (arr ?? []).map(createFn);
      if (dto.objectives?.length)
        await tx.lessonPlanObjective.createMany({
          data: nest(dto.objectives, (o) => ({
            lessonPlanId: id,
            description: o.description,
            order: o.order ?? 1,
          })),
        });
      if (dto.resources?.length)
        await tx.lessonPlanResource.createMany({
          data: nest(dto.resources, (r) => ({
            lessonPlanId: id,
            title: r.title,
            type: r.type ?? null,
            url: r.url ?? null,
          })),
        });
      if (dto.activities?.length)
        await tx.lessonPlanActivity.createMany({
          data: nest(dto.activities, (a) => ({
            lessonPlanId: id,
            title: a.title,
            description: a.description ?? null,
            order: a.order ?? 1,
          })),
        });
      if (dto.assessments?.length)
        await tx.lessonPlanAssessment.createMany({
          data: nest(dto.assessments, (a) => ({
            lessonPlanId: id,
            type: a.type ?? null,
            description: a.description ?? null,
            marks: a.marks ?? null,
          })),
        });

      await this.recordHistory(tx, id, 'updated', user, {
        status: updated.approvalStatus,
      });

      return tx.lessonPlan.findUnique({
        where: { id },
        include: {
          objectives: true,
          resources: true,
          activities: true,
          assessments: true,
        },
      });
    });
  }

  // ─────────────────────────────────────────────
  // SUBMIT FOR APPROVAL (Faculty)
  // ─────────────────────────────────────────────

  async submit(user: JwtUser, id: string) {
    const collegeId = this.resolveCollege(user);
    const staffId = await this.resolveStaffId(user, collegeId);
    const existing = await this.prisma.lessonPlan.findFirst({
      where: { id, collegeId },
    });
    if (!existing) throw new NotFoundException('Lesson plan not found');
    if (existing.staffId !== staffId) {
      throw new ForbiddenException('You can only submit your own lesson plans');
    }
    if (existing.approvalStatus !== 'DRAFT') {
      throw new BadRequestException('Only drafts can be submitted');
    }

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.lessonPlan.update({
        where: { id },
        data: {
          approvalStatus: 'SUBMITTED',
          submissionDate: new Date(),
        },
      });
      await this.recordHistory(tx, id, 'submitted', user, {
        from: 'DRAFT',
        to: 'SUBMITTED',
      });
      return updated;
    });
  }

  // ─────────────────────────────────────────────
  // APPROVE / REJECT / REQUEST CORRECTION (Admin)
  // ─────────────────────────────────────────────

  async review(user: JwtUser, id: string, dto: ApproveLessonPlanDto) {
    const collegeId = this.resolveCollege(user);
    if (user.role !== 'COLLEGE_ADMIN' && user.role !== 'SUPER_ADMIN') {
      throw new ForbiddenException('Only admins can review lesson plans');
    }

    const existing = await this.prisma.lessonPlan.findFirst({
      where: { id, collegeId },
      include: { staff: true },
    });
    if (!existing) throw new NotFoundException('Lesson plan not found');
    if (
      !['SUBMITTED', 'UNDER_REVIEW', 'REVISION_REQUESTED'].includes(
        existing.approvalStatus,
      )
    ) {
      throw new BadRequestException('Lesson plan is not in a reviewable state');
    }

    const isRejected = dto.status === 'REJECTED';
    const isRevision = dto.status === 'REVISION_REQUESTED';

    return this.prisma.$transaction(async (tx) => {
      const updated = await tx.lessonPlan.update({
        where: { id },
        data: {
          approvalStatus: dto.status,
          adminComments: dto.remarks ?? null,
          submissionDate: new Date(),
          ...(isRejected || isRevision ? {} : { isPublished: true }),
        },
      });
      await tx.lessonPlanApproval.create({
        data: {
          lessonPlanId: id,
          status: dto.status,
          remarks: dto.remarks ?? null,
          reviewedBy: user.id,
          reviewedByName: user.name,
          reviewedAt: new Date(),
        },
      });
      await this.recordHistory(tx, id, dto.status.toLowerCase(), user, {
        from: existing.approvalStatus,
        to: dto.status,
        remarks: dto.remarks ?? null,
      });

      return { lessonPlan: updated, decision: dto.status };
    });
  }

  // ─────────────────────────────────────────────
  // EXECUTION STATUS (Faculty - start/complete)
  // ─────────────────────────────────────────────

  async updateProgress(user: JwtUser, id: string, dto: LessonPlanProgressDto) {
    const collegeId = this.resolveCollege(user);
    const staffId = await this.resolveStaffId(user, collegeId);
    const existing = await this.prisma.lessonPlan.findFirst({
      where: { id, collegeId },
    });
    if (!existing) throw new NotFoundException('Lesson plan not found');
    if (existing.staffId !== staffId) {
      throw new ForbiddenException('You can only update your own lesson plans');
    }

    const now = new Date();
    const updateData: any = {
      status: dto.status,
      teachingNotes: dto.teachingNotes ?? null,
      studentUnderstanding: dto.studentUnderstanding ?? null,
      learningDifficulties: dto.learningDifficulties ?? null,
    };
    if (dto.status === 'COMPLETED') {
      updateData.completedAt = now;
      updateData.actualCompletionDate = dto.actualCompletionDate
        ? new Date(dto.actualCompletionDate)
        : now;
    }

    const createData: any = {
      lessonPlanId: id,
      ...updateData,
    };
    if (dto.status === 'IN_PROGRESS') {
      createData.startedAt = now;
    }

    const updated = await this.prisma.lessonPlanProgress.upsert({
      where: { lessonPlanId: id },
      update: updateData,
      create: createData,
    });

    // Sync execution status on lesson plan
    await this.prisma.lessonPlan.update({
      where: { id },
      data: {
        executionStatus: dto.status,
        ...(dto.status === 'COMPLETED'
          ? { actualCompletionDate: updateData.actualCompletionDate }
          : {}),
      },
    });

    await this.prisma.lessonPlanHistory.create({
      data: {
        lessonPlanId: id,
        action: 'progress_' + dto.status.toLowerCase(),
        actorId: user.id,
        actorName: user.name,
        actorRole: user.role,
        metadata: { status: dto.status },
      },
    });

    return updated;
  }

  // ─────────────────────────────────────────────
  // UPLOAD ATTACHMENT (Faculty)
  // ─────────────────────────────────────────────

  async uploadAttachment(
    user: JwtUser,
    lessonPlanId: string,
    file: Express.Multer.File,
  ) {
    const collegeId = this.resolveCollege(user);
    const staffId = await this.resolveStaffId(user, collegeId);
    const existing = await this.prisma.lessonPlan.findFirst({
      where: { id: lessonPlanId, collegeId },
    });
    if (!existing) throw new NotFoundException('Lesson plan not found');
    if (existing.staffId !== staffId) {
      throw new ForbiddenException(
        'You can only attach to your own lesson plans',
      );
    }

    const saved = this.saveFile(file.buffer, file.originalname);

    const attachment = await this.prisma.lessonPlanAttachment.create({
      data: {
        lessonPlanId,
        fileName: saved.fileName,
        fileUrl: saved.fileUrl,
        fileSize: saved.fileSize,
        mimeType: saved.mimeType,
      },
    });

    await this.prisma.lessonPlanHistory.create({
      data: {
        lessonPlanId,
        action: 'attachment_uploaded',
        actorId: user.id,
        actorName: user.name,
        actorRole: user.role,
        metadata: { fileName: saved.fileName },
      },
    });

    return attachment;
  }

  async deleteAttachment(user: JwtUser, attachmentId: string) {
    const collegeId = this.resolveCollege(user);
    const staffId = await this.resolveStaffId(user, collegeId);
    const attachment = await this.prisma.lessonPlanAttachment.findFirst({
      where: { id: attachmentId },
      include: { lessonPlan: true },
    });
    if (!attachment) throw new NotFoundException('Attachment not found');
    if (attachment.lessonPlan.collegeId !== collegeId) {
      throw new ForbiddenException('Cross-college access denied');
    }
    if (
      attachment.lessonPlan.staffId !== staffId &&
      user.role !== 'COLLEGE_ADMIN'
    ) {
      throw new ForbiddenException('Not your attachment');
    }

    try {
      const filePath = path.join(UPLOAD_DIR, path.basename(attachment.fileUrl));
      if (fs.existsSync(filePath)) fs.unlinkSync(filePath);
    } catch {}

    await this.prisma.lessonPlanAttachment.delete({
      where: { id: attachmentId },
    });
    return { success: true };
  }

  // ─────────────────────────────────────────────
  // DASHBOARD SUMMARY (Admin / Faculty)
  // ─────────────────────────────────────────────

  async dashboardStats(user: JwtUser) {
    const collegeId = this.resolveCollege(user);
    const role = user.role;

    const where: any = { collegeId };
    if (role === 'COLLEGE_FACULTY') {
      const staffId = await this.resolveStaffId(user, collegeId);
      where.staffId = staffId;
    }

    const [
      total,
      draft,
      submitted,
      underReview,
      approved,
      revisionRequested,
      rejected,
      completed,
      notStarted,
    ] = await Promise.all([
      this.prisma.lessonPlan.count({ where }),
      this.prisma.lessonPlan.count({
        where: { ...where, approvalStatus: 'DRAFT' },
      }),
      this.prisma.lessonPlan.count({
        where: { ...where, approvalStatus: 'SUBMITTED' },
      }),
      this.prisma.lessonPlan.count({
        where: { ...where, approvalStatus: 'UNDER_REVIEW' },
      }),
      this.prisma.lessonPlan.count({
        where: { ...where, approvalStatus: 'APPROVED' },
      }),
      this.prisma.lessonPlan.count({
        where: { ...where, approvalStatus: 'REVISION_REQUESTED' },
      }),
      this.prisma.lessonPlan.count({
        where: { ...where, approvalStatus: 'REJECTED' },
      }),
      this.prisma.lessonPlan.count({
        where: { ...where, executionStatus: 'COMPLETED' },
      }),
      this.prisma.lessonPlan.count({
        where: { ...where, executionStatus: 'NOT_STARTED' },
      }),
    ]);

    // overdue = plannedEndDate < now and not completed
    const now = new Date();
    const overdueCount = await this.prisma.lessonPlan.count({
      where: {
        ...where,
        executionStatus: { not: 'COMPLETED' },
        plannedEndDate: { lt: now },
      },
    });

    // faculties yet to submit: distinct staff with teaching assignments but no lesson plan this year
    const currentYear = await this.prisma.academicYear.findFirst({
      where: { collegeId, isCurrent: true },
      select: { id: true },
    });
    let facultiesYetToSubmit = 0;
    if (currentYear && role === 'COLLEGE_ADMIN') {
      const assignedStaff = await this.prisma.teachingAssignment.findMany({
        where: {
          collegeId,
          courseOffering: { academicYearId: currentYear.id },
        },
        select: { staffId: true },
        distinct: ['staffId'],
      });
      const submittedStaff = await this.prisma.lessonPlan.findMany({
        where: { collegeId, academicYearId: currentYear.id },
        select: { staffId: true },
        distinct: ['staffId'],
      });
      const submittedSet = new Set(submittedStaff.map((s) => s.staffId));
      facultiesYetToSubmit = assignedStaff.filter(
        (a) => !submittedSet.has(a.staffId),
      ).length;
    }

    return {
      total,
      drafts: draft,
      submittedForApproval: submitted,
      underReview: underReview,
      approved,
      revisionRequested,
      rejected,
      completed,
      overdue: overdueCount,
      pending: notStarted,
      facultiesYetToSubmit,
    };
  }

  // ─────────────────────────────────────────────
  // DELETE (Admin / owner faculty draft)
  // ─────────────────────────────────────────────

  async remove(user: JwtUser, id: string) {
    const collegeId = this.resolveCollege(user);
    const role = user.role;
    const staffId = await this.resolveStaffId(user, collegeId);
    const existing = await this.prisma.lessonPlan.findFirst({
      where: { id, collegeId },
    });
    if (!existing) throw new NotFoundException('Lesson plan not found');
    if (role === 'COLLEGE_FACULTY') {
      if (existing.staffId !== staffId || existing.approvalStatus !== 'DRAFT') {
        throw new ForbiddenException('You can only delete your own drafts');
      }
    }
    await this.prisma.lessonPlan.delete({ where: { id } });
    return { success: true };
  }
}
