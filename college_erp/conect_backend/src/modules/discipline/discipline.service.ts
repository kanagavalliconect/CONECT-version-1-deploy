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
  ReplyDto,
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
      childId?: string;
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
    if (query?.childId) where.studentId = query.childId;

    if (user.role === 'COLLEGE_FACULTY') {
      where.reportedById = user.id;
    } else if (user.role === 'COLLEGE_STUDENT' || user.role === 'STUDENT') {
      const sid = await this.studentIdForUser(user);
      if (!sid)
        return { data: [], meta: { total: 0, page, take, totalPages: 0 } };
      where.studentId = sid;
    } else if (user.role === 'PARENT') {
      const children = await this.prisma.parentChild.findMany({
        where: { parentUserId: user.id },
        select: { studentId: true },
      });
      // Also include legacy parentOf link (dashboard returns children from both)
      const me = await this.prisma.user.findUnique({
        where: { id: user.id },
        select: { parentOf: true },
      });
      const legacyChildId = me?.parentOf ?? null;
      const childIds = [...new Set([...children.map((c) => c.studentId), legacyChildId].filter(Boolean))];
      if (childIds.length === 0) {
        return { data: [], meta: { total: 0, page, take, totalPages: 0 } };
      }
      if (query?.childId) {
        if (!childIds.includes(query.childId)) {
          return { data: [], meta: { total: 0, page, take, totalPages: 0 } };
        }
        where.studentId = query.childId;
      } else {
        where.studentId = childIds.length === 1 ? childIds[0] : { in: childIds };
      }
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
        replies: { orderBy: { createdAt: 'asc' } },
      },
    });
    if (!c) throw new NotFoundException('Case not found');
    await this.assertCanView(user, c);

    // Attach author names to replies (no User relation on DisciplineReply model)
    const replyUserIds = [...new Set((c.replies ?? []).map((r: any) => r.userId))];
    if (replyUserIds.length > 0) {
      const users = await this.prisma.user.findMany({
        where: { id: { in: replyUserIds } },
        select: { id: true, name: true },
      });
      const userMap = Object.fromEntries(users.map((u: any) => [u.id, u.name]));
      c.replies = (c.replies ?? []).map((r: any) => ({
        ...r,
        userName: userMap[r.userId] ?? 'Unknown',
      }));
    }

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
    if (user.role === 'PARENT') {
      const child = await this.prisma.parentChild.findFirst({
        where: { parentUserId: user.id, studentId: c.studentId },
      });
      if (child) return;
      // Legacy parentOf link
      const me = await this.prisma.user.findUnique({
        where: { id: user.id },
        select: { parentOf: true },
      });
      if (me?.parentOf === c.studentId) return;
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

  // ── ANALYTICS (admin dashboard charts) ─────────────────────────────────────
  async analytics(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const where: any = { collegeId };

    const [severityRows, categoryRows, monthlyRows, statusRows] =
      await Promise.all([
        this.prisma.disciplineCase.groupBy({
          by: ['severity'],
          where,
          _count: { severity: true },
        }),
        this.prisma.disciplineCase.groupBy({
          by: ['category'],
          where,
          _count: { category: true },
        }),
        this.prisma.disciplineCase.groupBy({
          by: ['incidentDate'],
          where,
          _count: { incidentDate: true },
        }),
        this.prisma.disciplineCase.groupBy({
          by: ['status'],
          where,
          _count: { status: true },
        }),
      ]);

    const severity = Object.values(DisciplineSeverity).map((s) => {
      const found = severityRows.find((r) => r.severity === s);
      return { severity: s, count: found?._count.severity ?? 0 };
    });

    const category = categoryRows.map((r) => ({
      category: r.category,
      count: r._count.category,
    }));

    const monthly: { month: string; count: number }[] = [];
    const now = new Date();
    for (let i = 5; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
      const label = d.toLocaleString('en-US', { month: 'short' });
      const found = monthlyRows.find(
        (r) =>
          new Date(r.incidentDate).getMonth() === d.getMonth() &&
          new Date(r.incidentDate).getFullYear() === d.getFullYear(),
      );
      monthly.push({ month: label, count: found?._count.incidentDate ?? 0 });
    }

    const status = Object.values(DisciplineStatus).map((s) => {
      const found = statusRows.find((r) => r.status === s);
      return { status: s, count: found?._count.status ?? 0 };
    });

    const total = severity.reduce((a, b) => a + b.count, 0);

    return {
      total,
      severity,
      category,
      monthly,
      status,
    };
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
        replies: (c.replies ?? []).map((r: any) => ({
          id: r.id,
          userId: r.userId,
          message: r.message,
          userName: r.user?.name ?? r.userName ?? 'Unknown',
          createdAt:
            r.createdAt instanceof Date
              ? r.createdAt.toISOString()
              : r.createdAt,
        })),
      };
    }
    return base;
  }

  // ── PARENT REPLY/ACKNOWLEDGE ────────────────────────────────────────────────
  async reply(user: JwtUser, id: string, dto: ReplyDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const c = await this.prisma.disciplineCase.findFirst({
      where: { id, collegeId },
    });
    if (!c) {
      throw new NotFoundException('Case not found');
    }
    // Parent can only reply to their own child's case
    if (user.role === 'PARENT') {
      const child = await this.prisma.parentChild.findFirst({
        where: { parentUserId: user.id, studentId: c.studentId },
      });
      if (child) {
        // linked via parentChild
      } else {
        // Legacy parentOf link
        const me = await this.prisma.user.findUnique({
          where: { id: user.id },
          select: { parentOf: true },
        });
        if (me?.parentOf !== c.studentId) {
          throw new ForbiddenException('You are not linked to this student');
        }
      }
    }

    const reply = await this.prisma.disciplineReply.create({
      data: {
        caseId: id,
        userId: user.id,
        message: dto.message,
      },
    });

    return {
      id: reply.id,
      caseId: reply.caseId,
      userId: reply.userId,
      userName: user.name,
      message: reply.message,
      createdAt: reply.createdAt instanceof Date ? reply.createdAt.toISOString() : reply.createdAt,
    };
  }

  // ── DELETE (admin only) ────────────────────────────────────────────────────
  async delete(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const c = await this.prisma.disciplineCase.findFirst({
      where: { id, collegeId },
    });
    if (!c) throw new NotFoundException('Case not found');

    await this.prisma.disciplineCase.delete({ where: { id } });
    return { id, deleted: true };
  }
}
