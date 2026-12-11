import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  DisciplineStatus,
  DisciplineSeverity,
  DisciplineActionType,
  ReviewDecision,
  AppealStatus,
} from '@prisma/client';
import {
  CreateCaseDto,
  ReviewCaseDto,
  AddActionDto,
  AppealDto,
  AppealDecisionDto,
} from './dto/discipline.dto';

const SEVERITIES = new Set(Object.values(DisciplineSeverity));

@Injectable()
export class DisciplineService {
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

  private async studentIdForUser(user: JwtUser): Promise<string | null> {
    const student = await this.prisma.student.findFirst({
      where: { userId: user.id },
      select: { id: true },
    });
    return student?.id ?? null;
  }

  private genCaseNo(): string {
    const d = new Date();
    const ymd =
      d.getFullYear().toString() +
      String(d.getMonth() + 1).padStart(2, '0') +
      String(d.getDate()).padStart(2, '0');
    const rand = Math.floor(1000 + Math.random() * 9000);
    return `DC-${ymd}-${rand}`;
  }

  // ── CREATE ───────────────────────────────────────────────────────────────
  async create(user: JwtUser, dto: CreateCaseDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const student = await this.prisma.student.findFirst({
      where: { id: dto.studentId, collegeId },
      include: { departmentRef: { select: { name: true } } },
    });
    if (!student)
      throw new NotFoundException('Student not found in this college');

    const severity = (dto.severity?.toUpperCase() ??
      'LOW') as DisciplineSeverity;
    if (!SEVERITIES.has(severity)) {
      throw new BadRequestException(`Invalid severity "${dto.severity}"`);
    }

    const created = await this.prisma.disciplineCase.create({
      data: {
        collegeId,
        caseNo: this.genCaseNo(),
        studentId: student.id,
        studentName: student.name,
        departmentId: student.departmentId ?? null,
        departmentName:
          student.departmentRef?.name ?? student.department ?? null,
        reportedById: user.id,
        category: dto.category ?? 'GENERAL',
        severity,
        title: dto.title,
        description: dto.description,
        place: dto.place,
        incidentDate: new Date(dto.incidentDate),
        status: DisciplineStatus.SUBMITTED,
        attachmentUrls: dto.attachmentUrls ?? [],
      },
      include: { reviews: true, actions: true, appeals: true },
    });

    return this.serialize(created, true);
  }

  // ── LIST ─────────────────────────────────────────────────────────────────
  async list(
    user: JwtUser,
    query?: {
      overrideCollegeId?: string;
      status?: string;
      severity?: string;
      departmentId?: string;
      page?: number;
      take?: number;
    },
  ) {
    const collegeId = this.resolveCollege(user, query?.overrideCollegeId);
    const page = Math.max(query?.page ?? 1, 1);
    const take = Math.min(Math.max(query?.take ?? 20, 1), 100);
    const skip = (page - 1) * take;

    const where: any = { collegeId };
    if (query?.status) where.status = query.status;
    if (query?.severity) where.severity = query.severity;
    if (query?.departmentId) where.departmentId = query.departmentId;

    if (user.role === 'COLLEGE_FACULTY') {
      where.reportedById = user.id;
    } else if (user.role === 'COLLEGE_STUDENT' || user.role === 'STUDENT') {
      const sid = await this.studentIdForUser(user);
      if (!sid)
        return { data: [], meta: { total: 0, page, take, totalPages: 0 } };
      where.studentId = sid;
    }

    const [rows, total] = await Promise.all([
      this.prisma.disciplineCase.findMany({
        where,
        include: { reviews: true, actions: true, appeals: true },
        orderBy: { createdAt: 'desc' },
        skip,
        take,
      }),
      this.prisma.disciplineCase.count({ where }),
    ]);

    return {
      data: rows.map((c) => this.serialize(c, false)),
      meta: { total, page, take, totalPages: Math.ceil(total / take) },
    };
  }

  async getOne(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const c = await this.prisma.disciplineCase.findFirst({
      where: { id, collegeId },
      include: {
        reviews: { orderBy: { createdAt: 'asc' } },
        actions: { orderBy: { decidedAt: 'asc' } },
        appeals: { orderBy: { createdAt: 'desc' } },
      },
    });
    if (!c) throw new NotFoundException('Case not found');
    await this.assertCanView(user, c);
    return this.serialize(c, true);
  }

  private async assertCanView(user: JwtUser, c: any) {
    if (this.isAdmin(user)) return;
    if (user.role === 'COLLEGE_FACULTY' && c.reportedById === user.id) return;
    if (user.role === 'COLLEGE_STUDENT' || user.role === 'STUDENT') {
      const sid = await this.studentIdForUser(user);
      if (sid && c.studentId === sid) return;
      throw new ForbiddenException('You cannot view this case');
    }
    throw new ForbiddenException('You cannot view this case');
  }

  // ── REVIEW (admin) ───────────────────────────────────────────────────────
  async review(
    user: JwtUser,
    id: string,
    dto: ReviewCaseDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can review');
    const c = await this.prisma.disciplineCase.findFirst({
      where: { id, collegeId },
    });
    if (!c) throw new NotFoundException('Case not found');

    const decision = dto.decision as ReviewDecision;
    let status: DisciplineStatus;
    if (decision === ReviewDecision.APPROVE) status = DisciplineStatus.APPROVED;
    else if (decision === ReviewDecision.REJECT)
      status = DisciplineStatus.REJECTED;
    else status = DisciplineStatus.REQUEST_INFO;

    await this.prisma.disciplineReview.create({
      data: {
        caseId: id,
        reviewerId: user.id,
        decision,
        remarks: dto.remarks ?? null,
      },
    });
    const updated = await this.prisma.disciplineCase.update({
      where: { id },
      data: { status },
      include: { reviews: true, actions: true, appeals: true },
    });
    return this.serialize(updated, true);
  }

  // ── ACTION (admin) ───────────────────────────────────────────────────────
  async addAction(
    user: JwtUser,
    id: string,
    dto: AddActionDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can add actions');
    const c = await this.prisma.disciplineCase.findFirst({
      where: { id, collegeId },
    });
    if (!c) throw new NotFoundException('Case not found');

    await this.prisma.disciplineAction.create({
      data: {
        caseId: id,
        type: dto.type as DisciplineActionType,
        details: dto.details ?? null,
        durationDays: dto.durationDays ?? null,
        fineAmount: dto.fineAmount ?? null,
        decidedById: user.id,
      },
    });
    const updated = await this.prisma.disciplineCase.update({
      where: { id },
      data: { status: DisciplineStatus.ACTIONED },
      include: { reviews: true, actions: true, appeals: true },
    });
    return this.serialize(updated, true);
  }

  async close(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can close');
    const c = await this.prisma.disciplineCase.findFirst({
      where: { id, collegeId },
    });
    if (!c) throw new NotFoundException('Case not found');
    const updated = await this.prisma.disciplineCase.update({
      where: { id },
      data: { status: DisciplineStatus.CLOSED },
      include: { reviews: true, actions: true, appeals: true },
    });
    return this.serialize(updated, true);
  }

  // ── APPEAL (student) ─────────────────────────────────────────────────────
  async appeal(
    user: JwtUser,
    id: string,
    dto: AppealDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const c = await this.prisma.disciplineCase.findFirst({
      where: { id, collegeId },
    });
    if (!c) throw new NotFoundException('Case not found');
    const sid = await this.studentIdForUser(user);
    if (!sid || c.studentId !== sid) {
      throw new ForbiddenException('You can only appeal your own cases');
    }
    await this.prisma.disciplineAppeal.create({
      data: { caseId: id, studentId: sid, reason: dto.reason },
    });
    const updated = await this.prisma.disciplineCase.update({
      where: { id },
      data: { status: DisciplineStatus.APPEALED },
      include: { reviews: true, actions: true, appeals: true },
    });
    return this.serialize(updated, true);
  }

  async decideAppeal(
    user: JwtUser,
    appealId: string,
    dto: AppealDecisionDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    if (!this.isAdmin(user))
      throw new ForbiddenException('Only admins can decide appeals');
    const appeal = await this.prisma.disciplineAppeal.findFirst({
      where: { id: appealId },
      include: { case: true },
    });
    if (!appeal || appeal.case.collegeId !== collegeId) {
      throw new NotFoundException('Appeal not found');
    }
    const status =
      dto.decision === 'UPHELD' ? AppealStatus.UPHELD : AppealStatus.OVERRULED;
    await this.prisma.disciplineAppeal.update({
      where: { id: appealId },
      data: { status, decidedById: user.id, decidedAt: new Date() },
    });
    const nextStatus =
      dto.decision === 'UPHELD'
        ? DisciplineStatus.UNDER_REVIEW
        : DisciplineStatus.ACTIONED;
    const updated = await this.prisma.disciplineCase.update({
      where: { id: appeal.caseId },
      data: { status: nextStatus },
      include: { reviews: true, actions: true, appeals: true },
    });
    return this.serialize(updated, true);
  }

  // ── STATS (admin dashboard) ──────────────────────────────────────────────
  async stats(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const where: any = { collegeId };
    if (user.role === 'COLLEGE_FACULTY') {
      where.reportedById = user.id;
    } else if (user.role === 'COLLEGE_STUDENT' || user.role === 'STUDENT') {
      const sid = await this.studentIdForUser(user);
      if (!sid) {
        return { total: 0, pending: 0, approved: 0, actioned: 0, appeals: 0 };
      }
      where.studentId = sid;
    }
    const [total, pending, approved, actioned, appeals] = await Promise.all([
      this.prisma.disciplineCase.count({ where }),
      this.prisma.disciplineCase.count({
        where: {
          ...where,
          status: {
            in: [DisciplineStatus.SUBMITTED, DisciplineStatus.UNDER_REVIEW],
          },
        },
      }),
      this.prisma.disciplineCase.count({
        where: { ...where, status: DisciplineStatus.APPROVED },
      }),
      this.prisma.disciplineCase.count({
        where: { ...where, status: DisciplineStatus.ACTIONED },
      }),
      this.prisma.disciplineCase.count({
        where: { ...where, status: DisciplineStatus.APPEALED },
      }),
    ]);
    return { total, pending, approved, actioned, appeals };
  }

  // ── SERIALIZE ────────────────────────────────────────────────────────────
  private serialize(c: any, withDetail: boolean) {
    const base = {
      id: c.id,
      caseNo: c.caseNo,
      collegeId: c.collegeId,
      studentId: c.studentId,
      studentName: c.studentName,
      departmentId: c.departmentId,
      departmentName: c.departmentName,
      reportedById: c.reportedById,
      category: c.category,
      severity: c.severity,
      title: c.title,
      description: c.description,
      place: c.place,
      incidentDate:
        c.incidentDate instanceof Date
          ? c.incidentDate.toISOString()
          : c.incidentDate,
      status: c.status,
      attachmentUrls: c.attachmentUrls ?? [],
      reviewsCount: c.reviews?.length ?? 0,
      actionsCount: c.actions?.length ?? 0,
      appealsCount: c.appeals?.length ?? 0,
      createdAt:
        c.createdAt instanceof Date ? c.createdAt.toISOString() : c.createdAt,
    };
    if (withDetail) {
      return {
        ...base,
        reviews: (c.reviews ?? []).map((r: any) => ({
          id: r.id,
          reviewerId: r.reviewerId,
          decision: r.decision,
          remarks: r.remarks,
          createdAt:
            r.createdAt instanceof Date
              ? r.createdAt.toISOString()
              : r.createdAt,
        })),
        actions: (c.actions ?? []).map((a: any) => ({
          id: a.id,
          type: a.type,
          details: a.details,
          durationDays: a.durationDays,
          fineAmount: a.fineAmount,
          decidedById: a.decidedById,
          decidedAt:
            a.decidedAt instanceof Date
              ? a.decidedAt.toISOString()
              : a.decidedAt,
        })),
        appeals: (c.appeals ?? []).map((ap: any) => ({
          id: ap.id,
          studentId: ap.studentId,
          reason: ap.reason,
          status: ap.status,
          decidedById: ap.decidedById,
          decidedAt:
            ap.decidedAt instanceof Date
              ? ap.decidedAt.toISOString()
              : ap.decidedAt,
          createdAt:
            ap.createdAt instanceof Date
              ? ap.createdAt.toISOString()
              : ap.createdAt,
        })),
      };
    }
    return base;
  }
}
