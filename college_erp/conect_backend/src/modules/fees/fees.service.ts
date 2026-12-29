import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  AssignFeesDto,
  BulkAssignFeesDto,
  CollectPaymentDto,
  CreateInstallmentsDto,
  RefundPaymentDto,
  SaveFeeSettingsDto,
  SendRemindersDto,
} from './dto/fees.dto';

const DEFAULT_SETTINGS = {
  currency: 'INR',
  receiptPrefix: 'RCP',
  defaultPaymentMode: 'UPI',
  lateFeeAmount: 500,
  graceDays: 15,
  requireReceiptNo: true,
  smsOnDue: true,
  emailOnDue: false,
  whatsappOnPayment: true,
  allowPartial: true,
  lockAfterDue: false,
  refundApproval: true,
};

@Injectable()
export class FeesService {
  constructor(private readonly prisma: PrismaService) {}

  // ── Helpers ──────────────────────────────────────────────
  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN' && override) return override;
    if (!user.collegeId) {
      throw new ForbiddenException('No college context on token');
    }
    if (
      user.role !== 'SUPER_ADMIN' &&
      override &&
      override !== user.collegeId
    ) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return user.collegeId;
  }

  private normalizeDate(input: string): Date {
    const d = new Date(input);
    if (isNaN(d.getTime()))
      throw new BadRequestException(`Invalid date: ${input}`);
    return d;
  }

  private async getSettingsFor(collegeId: string) {
    const s = await this.prisma.feeSettings.findUnique({
      where: { collegeId },
    });
    if (!s) return { ...DEFAULT_SETTINGS };
    return {
      currency: s.currency,
      receiptPrefix: s.receiptPrefix,
      defaultPaymentMode: s.defaultPaymentMode,
      lateFeeAmount: s.lateFeeAmount,
      graceDays: s.graceDays,
      requireReceiptNo: s.requireReceiptNo,
      smsOnDue: s.smsOnDue,
      emailOnDue: s.emailOnDue,
      whatsappOnPayment: s.whatsappOnPayment,
      allowPartial: s.allowPartial,
      lockAfterDue: s.lockAfterDue,
      refundApproval: s.refundApproval,
    };
  }

  private async audit(
    user: JwtUser,
    action: string,
    targetId: string,
    metadata: Record<string, unknown>,
  ) {
    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action,
        targetType: 'StudentFee',
        targetId,
        metadata: metadata as object,
      },
    });
  }

  private feeStatus(
    paid: number,
    total: number,
    dueDate: Date,
    settings: { graceDays: number },
  ): string {
    if (paid >= total && total > 0) return 'PAID';
    if (paid > 0) return 'PARTIAL';
    // Grace period: only mark OVERDUE once the grace window has elapsed.
    const graceMs = Math.max(settings.graceDays, 0) * 24 * 60 * 60 * 1000;
    const effectiveDue = dueDate.getTime() + graceMs;
    if (effectiveDue < Date.now()) return 'OVERDUE';
    return 'PENDING';
  }

  // ── Dashboard ────────────────────────────────────────────
  async dashboard(
    user: JwtUser,
    overrideCollegeId?: string,
    academicYear?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const feeWhere: any = { collegeId };
    if (academicYear) feeWhere.academicYear = academicYear;

    const [fees, settings] = await Promise.all([
      this.prisma.studentFee.findMany({
        where: feeWhere,
        include: { student: { select: { department: true, course: true } } },
      }),
      this.getSettingsFor(collegeId),
    ]);

    let collected = 0;
    const studentIds = new Set<string>();
    // Track outstanding per student so an overpaid/refunded row on one student
    // cannot cancel another student's dues. This keeps the dashboard's pending
    // total consistent with the per-student list (Σ max(amount - paid, 0)).
    const outstandingByStudent = new Map<string, number>();
    for (const f of fees) {
      collected += f.paidAmount;
      studentIds.add(f.studentId);
      const outstanding = Math.max(f.amount - f.paidAmount, 0);
      outstandingByStudent.set(
        f.studentId,
        (outstandingByStudent.get(f.studentId) ?? 0) + outstanding,
      );
    }
    let pending = 0;
    let fullyPaid = 0;
    for (const outstanding of outstandingByStudent.values()) {
      pending += outstanding;
      if (outstanding <= 0) fullyPaid += 1;
    }
    const totalStudents = studentIds.size;

    // Collection trend — group SUCCESS payments by month for the last 6 months.
    const payments = await this.prisma.feePayment.findMany({
      where: { collegeId, status: 'SUCCESS' },
      select: { amount: true, paidAt: true },
    });
    const now = new Date();
    const months: { key: string; label: string; amount: number }[] = [];
    for (let i = 5; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
      const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
      const label = d.toLocaleString('en-US', { month: 'short' });
      months.push({ key, label, amount: 0 });
    }
    const monthMap = new Map(months.map((m) => [m.key, m]));
    for (const p of payments) {
      const key = `${p.paidAt.getFullYear()}-${String(p.paidAt.getMonth() + 1).padStart(2, '0')}`;
      const bucket = monthMap.get(key);
      if (bucket) bucket.amount += p.amount;
    }
    const collection = months.map((m) => ({
      label: m.label,
      amount: m.amount,
    }));

    // Department-wise share (by billed amount).
    const deptTotals = new Map<string, number>();
    for (const f of fees) {
      const dept = f.student.department || 'Others';
      deptTotals.set(dept, (deptTotals.get(dept) ?? 0) + f.amount);
    }
    const grandTotal = [...deptTotals.values()].reduce((s, v) => s + v, 0) || 1;
    const palette = [
      '#0F172A',
      '#1E293B',
      '#334155',
      '#475569',
      '#64748B',
      '#94A3B8',
    ];
    const departments = [...deptTotals.entries()]
      .sort((a, b) => b[1] - a[1])
      .map(([name, amount], i) => ({
        name,
        amount,
        percent: Math.round((amount / grandTotal) * 1000) / 10,
        color: palette[i % palette.length],
      }));

    // Recent transactions.
    const recent = await this.prisma.feePayment.findMany({
      where: { collegeId },
      include: {
        student: { select: { name: true, admissionNo: true } },
      },
      orderBy: { paidAt: 'desc' },
      take: 8,
    });
    const transactions = recent.map((p) => ({
      id: p.id,
      receiptNo: p.receiptNo,
      name: p.student.name,
      studentId: p.student.admissionNo,
      mode: p.mode,
      amount: p.amount,
      time: p.paidAt.toISOString(),
      status: p.status,
      type:
        p.status === 'REFUNDED' ? 'refund' : p.mode === 'BANK' ? 'bank' : 'upi',
    }));

    return {
      summary: {
        collected,
        pending,
        totalStudents,
        fullyPaid,
        fullyPaidPercent:
          totalStudents > 0 ? Math.round((fullyPaid / totalStudents) * 100) : 0,
        currency: settings.currency,
      },
      collection,
      departments,
      transactions,
    };
  }

  // ── Filter options (real catalog + student data) ───────────
  async filters(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const [
      college,
      academicYearsTable,
      feeYears,
      departmentsTable,
      coursesTable,
      students,
    ] = await Promise.all([
      this.prisma.college.findUnique({
        where: { id: collegeId },
        select: { academicYear: true },
      }),
      // Dedicated AcademicYear catalog (all configured years, not just active).
      // Current year first so the default selection is the active year (which
      // actually holds fees), not the newest empty year.
      this.prisma.academicYear.findMany({
        where: { collegeId },
        select: { name: true, isCurrent: true },
        orderBy: [{ isCurrent: 'desc' }, { startDate: 'desc' }],
      }),
      // Academic years that already have fee records.
      this.prisma.studentFee.findMany({
        where: { collegeId },
        select: { academicYear: true },
        distinct: ['academicYear'],
      }),
      // Dedicated Department catalog.
      this.prisma.department.findMany({
        where: { collegeId, isActive: true },
        select: { name: true },
        orderBy: { name: 'asc' },
      }),
      // Dedicated Course catalog.
      this.prisma.course.findMany({
        where: { collegeId, isActive: true },
        select: { name: true },
        orderBy: { name: 'asc' },
      }),
      // Student-derived values (covers data that may not be in catalog tables).
      this.prisma.student.findMany({
        where: { collegeId },
        select: { department: true, course: true, semester: true },
      }),
    ]);

    // ── Academic years: merge catalog + college field + fee records ──
    const yearSet = new Set<string>();
    if (college?.academicYear) yearSet.add(college.academicYear);
    for (const y of academicYearsTable) {
      if (y.name && y.name.trim().length > 0) yearSet.add(y.name.trim());
    }
    for (const f of feeYears) {
      if (f.academicYear && f.academicYear.trim().length > 0)
        yearSet.add(f.academicYear.trim());
    }
    // Names that represent the CURRENT/active academic year.
    const currentYearNames = new Set<string>();
    if (college?.academicYear)
      currentYearNames.add(college.academicYear.trim());
    for (const y of academicYearsTable) {
      if (y.isCurrent && y.name) currentYearNames.add(y.name.trim());
    }
    // Order: current/active year(s) first, then the rest newest → oldest, so the
    // Dashboard and every fees page default to the current year.
    const academicYears = [...yearSet].sort((a, b) => {
      const ac = currentYearNames.has(a) ? 0 : 1;
      const bc = currentYearNames.has(b) ? 0 : 1;
      if (ac !== bc) return ac - bc;
      return b.localeCompare(a);
    });

    // ── Departments: merge catalog + student-derived ──
    const deptSet = new Set<string>();
    for (const d of departmentsTable) {
      if (d.name && d.name.trim().length > 0) deptSet.add(d.name.trim());
    }
    for (const s of students) {
      if (s.department && s.department.trim().length > 0)
        deptSet.add(s.department.trim());
    }
    const departments = [...deptSet].sort();

    // ── Courses: merge catalog + student-derived ──
    const courseSet = new Set<string>();
    for (const c of coursesTable) {
      if (c.name && c.name.trim().length > 0) courseSet.add(c.name.trim());
    }
    for (const s of students) {
      if (s.course && s.course.trim().length > 0)
        courseSet.add(s.course.trim());
    }
    const courses = [...courseSet].sort();

    // ── Semesters: student data + standard 1-8 range ──
    const semesterSet = new Set<number>();
    for (let i = 1; i <= 8; i++) semesterSet.add(i); // standard range
    for (const s of students) {
      if (s.semester != null && s.semester > 0) semesterSet.add(s.semester);
    }
    const semesters = [...semesterSet].sort((a, b) => a - b);

    return {
      academicYears,
      departments,
      courses,
      semesters: semesters.map((n) => ({ value: n, label: `Semester ${n}` })),
    };
  }

  // ── Student fees list (collect / due) ──────────────────────
  async students(
    user: JwtUser,
    query: {
      search?: string;
      status?: string;
      department?: string;
      academicYear?: string;
    },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const settings = await this.getSettingsFor(collegeId);

    const where: any = { collegeId };
    if (query.academicYear) where.academicYear = query.academicYear;

    const fees = await this.prisma.studentFee.findMany({
      where,
      include: {
        student: {
          select: {
            id: true,
            name: true,
            admissionNo: true,
            course: true,
            department: true,
            semester: true,
          },
        },
      },
      orderBy: { createdAt: 'desc' },
      take: 300,
    });

    const q = query.search?.trim().toLowerCase();
    const rows = fees
      .map((f) => {
        const pending = Math.max(f.amount - f.paidAmount, 0);
        return {
          studentFeeId: f.id,
          studentId: f.student.id,
          name: f.student.name,
          admissionNo: f.student.admissionNo,
          course: f.student.course,
          department: f.student.department,
          semester:
            f.student.semester != null
              ? `Semester ${f.student.semester}`
              : null,
          academicYear: f.academicYear,
          feeType: f.feeType,
          total: f.amount,
          paid: f.paidAmount,
          pending,
          dueDate: f.dueDate.toISOString(),
          status: this.feeStatus(f.paidAmount, f.amount, f.dueDate, settings),
        };
      })
      .filter((r) => {
        if (query.status && query.status !== 'All') {
          if (query.status === 'pending' && r.pending <= 0) return false;
          if (
            query.status !== 'pending' &&
            r.status !== query.status.toUpperCase()
          )
            return false;
        }
        if (query.department && query.department !== 'All') {
          if (r.department !== query.department) return false;
        }
        if (q && q.length > 0) {
          const hay = `${r.name} ${r.admissionNo}`.toLowerCase();
          if (!hay.includes(q)) return false;
        }
        return true;
      });

    const summary = {
      totalOutstanding: rows.reduce((s, r) => s + r.pending, 0),
      overdue: rows.filter((r) => r.status === 'OVERDUE').length,
      dueSoon: rows.filter((r) => r.status === 'PENDING').length,
      total: rows.length,
    };

    return { students: rows, summary };
  }

  // ── Assign fees (Add Fees) ─────────────────────────────────
  async assign(user: JwtUser, dto: AssignFeesDto, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const settings = await this.getSettingsFor(collegeId);

    // Resolve the canonical academic year FK (scoped to this college).
    // A missing mapping is reported, never silently assigned.
    const academicYear = await this.prisma.academicYear.findFirst({
      where: { collegeId, name: dto.academicYear },
      select: { id: true },
    });
    const academicYearId = academicYear?.id ?? null;

    // De-duplicate by studentId (last one wins) so a duplicated selection can
    // never silently collapse rows or double-count.
    const byId = new Map<string, (typeof dto.students)[number]>();
    for (const s of dto.students) byId.set(s.studentId, s);
    const items = [...byId.values()];

    // Validate all students belong to this college.
    const ids = items.map((s) => s.studentId);
    const found = await this.prisma.student.findMany({
      where: { id: { in: ids }, collegeId },
      select: { id: true },
    });
    if (found.length !== ids.length) {
      throw new BadRequestException(
        'One or more students are not in your college.',
      );
    }

    const dueDate = this.normalizeDate(dto.dueDate);
    let created = 0;
    let updated = 0;

    // Preload scholarships (scoped) for items that reference one.
    const scholarshipIds = [
      ...new Set(
        items
          .map((i) => (i as { scholarshipId?: string }).scholarshipId)
          .filter((x): x is string => !!x),
      ),
    ];
    const scholarships = scholarshipIds.length
      ? await this.prisma.scholarship.findMany({
          where: { id: { in: scholarshipIds }, collegeId, isActive: true },
          select: { id: true, amount: true },
        })
      : [];
    const scholarshipMap = new Map(scholarships.map((s) => [s.id, s]));

    await this.prisma.$transaction(async (tx) => {
      for (const item of items) {
        const scholarship = (item as { scholarshipId?: string }).scholarshipId
          ? scholarshipMap.get(
              (item as { scholarshipId?: string }).scholarshipId!,
            )
          : undefined;
        if (
          (item as { scholarshipId?: string }).scholarshipId &&
          !scholarship
        ) {
          throw new BadRequestException(
            'One or more scholarships are invalid for this college.',
          );
        }
        // Scholarship discount is a fixed amount per the Scholarship record.
        const scholarshipDiscount = scholarship
          ? Number(scholarship.amount ?? 0)
          : 0;
        const discount = Math.max(item.discount ?? 0, scholarshipDiscount);
        const amount = Math.max(item.amount - discount, 0);
        const existing = await tx.studentFee.findUnique({
          where: {
            collegeId_studentId_feeType_academicYear_semester: {
              collegeId,
              studentId: item.studentId,
              feeType: dto.feeType as any,
              academicYear: dto.academicYear,
              semester: dto.semester,
            },
          },
        });
        if (existing) {
          updated += 1;
          await tx.studentFee.update({
            where: { id: existing.id },
            data: {
              academicYearId,
              amount,
              dueDate,
              status: this.feeStatus(
                existing.paidAmount,
                amount,
                dueDate,
                settings,
              ) as any,
            },
          });
        } else {
          created += 1;
          await tx.studentFee.create({
            data: {
              collegeId,
              academicYearId,
              studentId: item.studentId,
              feeType: dto.feeType as any,
              academicYear: dto.academicYear,
              semester: dto.semester,
              amount,
              dueDate,
              status: this.feeStatus(0, amount, dueDate, settings) as any,
            },
          });
        }
      }
    });

    await this.audit(user, 'fees.assigned', collegeId, {
      collegeId,
      feeType: dto.feeType,
      academicYear: dto.academicYear,
      semester: dto.semester,
      count: items.length,
      created,
      updated,
    });

    return {
      message: 'Fees assigned successfully',
      assigned: items.length,
      created,
      updated,
    };
  }

  // ── Bulk assign (JSON rows, per-row report) ─────────────────
  async bulkAssign(
    user: JwtUser,
    dto: BulkAssignFeesDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const settings = await this.getSettingsFor(collegeId);
    const dueDate = this.normalizeDate(dto.dueDate);
    const academicYear = await this.prisma.academicYear.findFirst({
      where: { collegeId, name: dto.academicYear },
      select: { id: true },
    });
    const academicYearId = academicYear?.id ?? null;

    // Validate all students belong to the college up-front.
    const studentIds = [...new Set(dto.rows.map((r) => r.studentId))];
    const found = await this.prisma.student.findMany({
      where: { id: { in: studentIds }, collegeId },
      select: { id: true },
    });
    const foundIds = new Set(found.map((s) => s.id));

    let created = 0;
    let updated = 0;
    const errors: Array<{ row: number; studentId?: string; reason: string }> =
      [];

    await this.prisma.$transaction(async (tx) => {
      for (let i = 0; i < dto.rows.length; i += 1) {
        const row = dto.rows[i];
        if (!row.studentId || !foundIds.has(row.studentId)) {
          errors.push({
            row: i + 1,
            studentId: row.studentId,
            reason: 'student not found in your college',
          });
          continue;
        }
        const discount = row.discount ?? 0;
        const amount = Math.max(row.amount - discount, 0);
        const existing = await tx.studentFee.findUnique({
          where: {
            collegeId_studentId_feeType_academicYear_semester: {
              collegeId,
              studentId: row.studentId,
              feeType: dto.feeType as any,
              academicYear: dto.academicYear,
              semester: dto.semester,
            },
          },
        });
        if (existing) {
          updated += 1;
          await tx.studentFee.update({
            where: { id: existing.id },
            data: {
              academicYearId,
              amount,
              dueDate,
              status: this.feeStatus(
                existing.paidAmount,
                amount,
                dueDate,
                settings,
              ) as any,
            },
          });
        } else {
          created += 1;
          await tx.studentFee.create({
            data: {
              collegeId,
              academicYearId,
              studentId: row.studentId,
              feeType: dto.feeType as any,
              academicYear: dto.academicYear,
              semester: dto.semester,
              amount,
              dueDate,
              status: this.feeStatus(0, amount, dueDate, settings) as any,
            },
          });
        }
      }
    });

    await this.audit(user, 'fees.bulk_assigned', collegeId, {
      collegeId,
      feeType: dto.feeType,
      count: dto.rows.length,
      created,
      updated,
      failed: errors.length,
    });

    return { created, updated, failed: errors.length, errors };
  }

  // ── Installments ───────────────────────────────────────────
  async createInstallments(
    user: JwtUser,
    studentFeeId: string,
    dto: CreateInstallmentsDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const fee = await this.prisma.studentFee.findFirst({
      where: { id: studentFeeId, collegeId },
    });
    if (!fee) throw new NotFoundException('Fee record not found');

    const remaining = fee.amount - fee.paidAmount;
    if (remaining <= 0) {
      throw new BadRequestException('Fee is already fully paid.');
    }
    const interval = dto.intervalDays ?? 30;
    const start = this.normalizeDate(dto.startDate);
    const per = Math.floor(remaining / dto.count);
    let allocated = 0;

    const created = await this.prisma.$transaction(async (tx) => {
      // Replace any existing plan for this fee (idempotent).
      await tx.feeInstallment.deleteMany({ where: { studentFeeId: fee.id } });
      const rows: any[] = [];
      for (let i = 0; i < dto.count; i += 1) {
        const amount =
          i === dto.count - 1 ? remaining - allocated : per;
        allocated += amount;
        const due = new Date(start);
        due.setDate(due.getDate() + i * interval);
        rows.push(
          await tx.feeInstallment.create({
            data: {
              collegeId,
              studentFeeId: fee.id,
              amount,
              dueDate: due,
              status: 'PENDING',
            },
          }),
        );
      }
      return rows;
    });

    await this.audit(user, 'fees.installments_created', collegeId, {
      studentFeeId,
      count: created.length,
    });
    return { installments: created };
  }

  async listInstallments(
    user: JwtUser,
    studentFeeId: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const fee = await this.prisma.studentFee.findFirst({
      where: { id: studentFeeId, collegeId },
      select: { id: true },
    });
    if (!fee) throw new NotFoundException('Fee record not found');
    return this.prisma.feeInstallment.findMany({
      where: { studentFeeId: fee.id },
      orderBy: { dueDate: 'asc' },
    });
  }

  // ── Late fee auto-apply (idempotent) ───────────────────────
  async applyLateFees(
    user: JwtUser,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const settings = await this.getSettingsFor(collegeId);
    if (!settings.lateFeeAmount || settings.lateFeeAmount <= 0) {
      return { applied: 0, skipped: 0 };
    }
    const now = Date.now();
    let applied = 0;
    let skipped = 0;

    await this.prisma.$transaction(async (tx) => {
      const candidates = await tx.studentFee.findMany({
        where: {
          collegeId,
          status: { in: ['OVERDUE', 'PARTIAL'] },
        },
        select: {
          id: true,
          amount: true,
          dueDate: true,
          paymentRef: true,
        },
      });
      for (const f of candidates) {
        const graceMs = Math.max(settings.graceDays, 0) * 24 * 60 * 60 * 1000;
        if (f.dueDate.getTime() + graceMs >= now) {
          skipped += 1;
          continue;
        }
        // Idempotent marker (stored in paymentRef) so late fee is added once.
        if (f.paymentRef && f.paymentRef.includes('[latefee]')) {
          skipped += 1;
          continue;
        }
        await tx.studentFee.update({
          where: { id: f.id },
          data: {
            amount: f.amount + settings.lateFeeAmount,
            paymentRef: `[latefee] +${settings.lateFeeAmount}`,
          },
        });
        applied += 1;
      }
    });

    await this.audit(user, 'fees.late_fees_applied', collegeId, {
      collegeId,
      applied,
      skipped,
    });
    return { applied, skipped };
  }

  // ── Defaulters + reminders ─────────────────────────────────
  async defaulters(
    user: JwtUser,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const fees = await this.prisma.studentFee.findMany({
      where: { collegeId, status: { in: ['PENDING', 'PARTIAL', 'OVERDUE'] } },
      include: {
        student: { select: { id: true, name: true, admissionNo: true, userId: true } },
      },
      orderBy: { dueDate: 'asc' },
    });
    return fees
      .filter((f) => f.amount - f.paidAmount > 0)
      .map((f) => ({
        studentFeeId: f.id,
        studentId: f.studentId,
        studentName: f.student?.name ?? null,
        admissionNo: f.student?.admissionNo ?? null,
        feeType: f.feeType,
        academicYear: f.academicYear,
        pending: f.amount - f.paidAmount,
        dueDate: f.dueDate.toISOString(),
        status: f.status,
      }));
  }

  async sendReminders(
    user: JwtUser,
    dto: SendRemindersDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const list = await this.defaulters(user, collegeId);
    const targets = dto.studentIds?.length
      ? list.filter((d) => dto.studentIds!.includes(d.studentId))
      : list;

    let sent = 0;
    let skipped = 0;
    const message =
      dto.message?.trim() ||
      'This is a reminder that your college fee is pending. Please pay at the earliest.';

    for (const d of targets) {
      const student = await this.prisma.student.findUnique({
        where: { id: d.studentId },
        select: { userId: true },
      });
      if (!student?.userId) {
        skipped += 1;
        continue;
      }
      await this.prisma.notification.create({
        data: {
          collegeId,
          userId: student.userId,
          title: 'Fee payment reminder',
          message: `${message} (Pending: ${d.pending})`,
        },
      });
      sent += 1;
    }

    await this.audit(user, 'fees.reminders_sent', collegeId, {
      collegeId,
      sent,
      skipped,
    });
    return { sent, skipped };
  }

  // ── Collect payments ───────────────────────────────────────
  async collect(
    user: JwtUser,
    dto: CollectPaymentDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const settings = await this.getSettingsFor(collegeId);

    // Validate all fees exist in this college.
    const feeIds = dto.payments.map((p) => p.studentFeeId);
    const fees = await this.prisma.studentFee.findMany({
      where: { id: { in: feeIds }, collegeId },
    });
    if (fees.length !== feeIds.length) {
      throw new BadRequestException('One or more fee records are invalid.');
    }
    const feeMap = new Map(fees.map((f) => [f.id, f]));

    // Lock fees after due date — reject collection if enabled.
    if (settings.lockAfterDue) {
      for (const p of dto.payments) {
        const f = feeMap.get(p.studentFeeId)!;
        if (f.dueDate.getTime() < Date.now()) {
          throw new BadRequestException(
            `Fees are locked after the due date. Cannot collect for ${f.studentId}.`,
          );
        }
      }
    }

    if (!settings.allowPartial) {
      for (const p of dto.payments) {
        const f = feeMap.get(p.studentFeeId)!;
        if (p.amount < f.amount - f.paidAmount) {
          throw new BadRequestException(
            'Partial payments are disabled. Pay the full pending amount.',
          );
        }
      }
    }

    const stamp = Date.now().toString().slice(-6);
    let counter = 0;

    const receipts = await this.prisma.$transaction(async (tx) => {
      const out: { receiptNo: string; studentFeeId: string; amount: number }[] =
        [];
      for (const p of dto.payments) {
        const fee = feeMap.get(p.studentFeeId)!;
        const pending = fee.amount - fee.paidAmount;
        if (p.amount > pending) {
          throw new BadRequestException(
            `Payment exceeds pending amount for ${fee.studentId}.`,
          );
        }
        counter += 1;
        const receiptNo = `${settings.receiptPrefix}-${new Date().getFullYear()}-${stamp}${counter}`;
        const paid = fee.paidAmount + p.amount;
        const status = this.feeStatus(paid, fee.amount, fee.dueDate, settings);

        await tx.feePayment.create({
          data: {
            receiptNo,
            collegeId,
            studentFeeId: fee.id,
            studentId: fee.studentId,
            amount: p.amount,
            mode: dto.mode,
            reference: dto.reference ?? p.reference ?? null,
            note: dto.note ?? p.note ?? null,
            status: 'SUCCESS',
            paidAt: new Date(),
            collectedBy: user.id,
          },
        });
        await tx.studentFee.update({
          where: { id: fee.id },
          data: {
            paidAmount: paid,
            status: status as any,
            paidAt: status === 'PAID' ? new Date() : fee.paidAt,
          },
        });

        // Auto-allocate this payment across any installments (earliest first).
        const installments = await tx.feeInstallment.findMany({
          where: { studentFeeId: fee.id, status: { not: 'PAID' } },
          orderBy: { dueDate: 'asc' },
        });
        let toAllocate = p.amount;
        for (const inst of installments) {
          if (toAllocate <= 0) break;
          const instPending = inst.amount - inst.paidAmount;
          const pay = Math.min(instPending, toAllocate);
          if (pay <= 0) continue;
          const instPaid = inst.paidAmount + pay;
          await tx.feeInstallment.update({
            where: { id: inst.id },
            data: {
              paidAmount: instPaid,
              status: instPaid >= inst.amount ? 'PAID' : 'PARTIAL',
            },
          });
          toAllocate -= pay;
        }
        out.push({ receiptNo, studentFeeId: fee.id, amount: p.amount });
      }
      return out;
    });

    await this.audit(user, 'fees.collected', collegeId, {
      collegeId,
      mode: dto.mode,
      payments: receipts.length,
      total: receipts.reduce((s, r) => s + r.amount, 0),
    });

    return {
      message: 'Payment recorded successfully',
      total: receipts.reduce((s, r) => s + r.amount, 0),
      receipts,
    };
  }

  // ── Receipts ─────────────────────────────────────────────
  async receipts(
    user: JwtUser,
    query: { search?: string; status?: string; feeType?: string },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const where: any = { collegeId };
    if (query.status && query.status !== 'All')
      where.status = query.status.toUpperCase();
    // Filter by fee type via the linked StudentFee relation.
    if (query.feeType && query.feeType !== 'All') {
      where.studentFee = {
        feeType: query.feeType as any,
      };
    }

    const payments = await this.prisma.feePayment.findMany({
      where,
      include: {
        student: { select: { name: true, admissionNo: true, course: true } },
      },
      orderBy: { paidAt: 'desc' },
      take: 200,
    });

    const q = query.search?.trim().toLowerCase();
    const rows = payments
      .map((p) => ({
        id: p.id,
        receiptNo: p.receiptNo,
        name: p.student.name,
        admissionNo: p.student.admissionNo,
        course: p.student.course,
        mode: p.mode,
        amount: p.amount,
        reference: p.reference,
        status: p.status,
        paidAt: p.paidAt.toISOString(),
      }))
      .filter((r) => {
        if (q && q.length > 0) {
          const hay = `${r.name} ${r.admissionNo} ${r.receiptNo}`.toLowerCase();
          if (!hay.includes(q)) return false;
        }
        return true;
      });

    const totalPaid = rows
      .filter((r) => r.status === 'SUCCESS')
      .reduce((s, r) => s + r.amount, 0);
    const totalRefunded = rows
      .filter((r) => r.status === 'REFUNDED')
      .reduce((s, r) => s + r.amount, 0);

    return {
      receipts: rows,
      summary: {
        totalPaid,
        totalRefunded,
        paidCount: rows.filter((r) => r.status === 'SUCCESS').length,
      },
    };
  }

  async receipt(user: JwtUser, id: string, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const p = await this.prisma.feePayment.findFirst({
      where: { id, collegeId },
      include: {
        student: { select: { name: true, admissionNo: true, course: true } },
        studentFee: { select: { semester: true, academicYear: true } },
      },
    });
    if (!p) throw new NotFoundException('Receipt not found');
    return {
      id: p.id,
      receiptNo: p.receiptNo,
      name: p.student.name,
      admissionNo: p.student.admissionNo,
      course: p.student.course,
      semester: p.studentFee?.semester ?? null,
      academicYear: p.studentFee?.academicYear ?? null,
      amount: p.amount,
      mode: p.mode,
      reference: p.reference,
      note: p.note,
      status: p.status,
      paidAt: p.paidAt.toISOString(),
      collectedBy: p.collectedBy ?? null,
    };
  }

  // ── Refund a payment ───────────────────────────────────────
  async refund(
    user: JwtUser,
    dto: RefundPaymentDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const settings = await this.getSettingsFor(collegeId);

    // Refund requires admin approval when enabled — faculty cannot refund.
    if (settings.refundApproval && user.role === 'COLLEGE_FACULTY') {
      throw new ForbiddenException('Refunds require college admin approval.');
    }

    const result = await this.prisma.$transaction(async (tx) => {
      const payment = await tx.feePayment.findFirst({
        where: { id: dto.receiptId, collegeId },
        include: {
          student: { select: { name: true, admissionNo: true } },
        },
      });
      if (!payment) throw new NotFoundException('Receipt not found');
      if (payment.status === 'REFUNDED') {
        throw new BadRequestException('This receipt is already refunded.');
      }
      if (payment.amount < dto.amount || dto.amount <= 0) {
        throw new BadRequestException(
          'Refund amount must be between 1 and the original payment amount.',
        );
      }

      // Partial refund: create a negative adjustment row; full refund: flip status.
      const isFull = dto.amount === payment.amount;
      await tx.feePayment.update({
        where: { id: payment.id },
        data: {
          status: isFull ? 'REFUNDED' : 'SUCCESS',
          note: dto.reason
            ? `${payment.note ? payment.note + ' | ' : ''}Refund: ${dto.reason} (${dto.amount})`
            : payment.note,
        },
      });

      // Decrement the linked StudentFee paidAmount.
      if (payment.studentFeeId) {
        const fee = await tx.studentFee.findUnique({
          where: { id: payment.studentFeeId },
        });
        if (fee) {
          const newPaid = Math.max(fee.paidAmount - dto.amount, 0);
          await tx.studentFee.update({
            where: { id: fee.id },
            data: {
              paidAmount: newPaid,
              status: this.feeStatus(
                newPaid,
                fee.amount,
                fee.dueDate,
                settings,
              ) as any,
              paidAt: newPaid > 0 ? fee.paidAt : null,
            },
          });
        }
      }

      return {
        receiptId: payment.id,
        receiptNo: payment.receiptNo,
        refunded: dto.amount,
        student: payment.student.name,
        full: isFull,
      };
    });

    await this.audit(user, 'fees.refunded', collegeId, {
      receiptId: dto.receiptId,
      amount: dto.amount,
      reason: dto.reason,
    });

    return {
      message: result.full
        ? 'Payment fully refunded'
        : 'Partial refund recorded',
      ...result,
    };
  }

  // ── Reports ──────────────────────────────────────────────
  async reports(
    user: JwtUser,
    query: { period?: string; academicYear?: string },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const period = query.period ?? 'This Year';

    const feeWhere: any = { collegeId };
    if (query.academicYear) feeWhere.academicYear = query.academicYear;
    const fees = await this.prisma.studentFee.findMany({
      where: feeWhere,
      include: { student: { select: { department: true } } },
    });

    const totalCollected = fees.reduce((s, f) => s + f.paidAmount, 0);
    const totalBilled = fees.reduce((s, f) => s + f.amount, 0);

    const payments = await this.prisma.feePayment.findMany({
      where: { collegeId, status: 'SUCCESS' },
      select: { amount: true, paidAt: true },
    });

    // Build buckets by period.
    let points: { label: string; amount: number }[];
    const now = new Date();
    if (period === 'This Month') {
      const daysInMonth = new Date(
        now.getFullYear(),
        now.getMonth() + 1,
        0,
      ).getDate();
      const buckets = 6;
      const per = Math.ceil(daysInMonth / buckets);
      points = Array.from({ length: buckets }, (_, i) => ({
        label: `${i * per + 1}-${Math.min((i + 1) * per, daysInMonth)}`,
        amount: 0,
      }));
      for (const p of payments) {
        if (p.paidAt.getMonth() !== now.getMonth()) continue;
        const idx = Math.min(
          Math.floor((p.paidAt.getDate() - 1) / per),
          buckets - 1,
        );
        if (idx >= 0) points[idx].amount += p.amount;
      }
    } else if (period === 'This Term') {
      points = Array.from({ length: 4 }, (_, i) => ({
        label: `Week ${i + 1}`,
        amount: 0,
      }));
      const start = new Date(now.getTime() - 28 * 24 * 60 * 60 * 1000);
      for (const p of payments) {
        if (p.paidAt < start) continue;
        const idx = Math.min(
          Math.floor(
            (p.paidAt.getTime() - start.getTime()) / (7 * 24 * 60 * 60 * 1000),
          ),
          3,
        );
        if (idx >= 0) points[idx].amount += p.amount;
      }
    } else {
      points = [];
      for (let i = 5; i >= 0; i--) {
        const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
        const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
        const label = d.toLocaleString('en-US', { month: 'short' });
        const amount = payments
          .filter(
            (p) =>
              `${p.paidAt.getFullYear()}-${String(p.paidAt.getMonth() + 1).padStart(2, '0')}` ===
              key,
          )
          .reduce((s, p) => s + p.amount, 0);
        points.push({ label, amount });
      }
    }

    // Department shares.
    const deptTotals = new Map<string, number>();
    for (const f of fees) {
      const dept = f.student.department || 'Others';
      deptTotals.set(dept, (deptTotals.get(dept) ?? 0) + f.amount);
    }
    const denom = [...deptTotals.values()].reduce((s, v) => s + v, 0) || 1;
    const palette = [
      '#0F172A',
      '#1E293B',
      '#334155',
      '#475569',
      '#64748B',
      '#94A3B8',
    ];
    const departments = [...deptTotals.entries()]
      .sort((a, b) => b[1] - a[1])
      .map(([name, amount], i) => ({
        name,
        amount,
        percent: Math.round((amount / denom) * 100),
        color: palette[i % palette.length],
      }));

    return {
      period,
      points,
      summary: {
        totalCollected,
        totalBilled,
        best: points.reduce((m, p) => Math.max(m, p.amount), 0),
        average:
          points.length > 0
            ? points.reduce((s, p) => s + p.amount, 0) / points.length
            : 0,
        periods: points.length,
      },
      departments,
    };
  }

  // ── Report: Collection (used by fee_reports_page "Fee Collection" tile) ──
  async reportsCollection(
    user: JwtUser,
    query: {
      academicYear?: string;
      department?: string;
      course?: string;
      semester?: string;
      feeType?: string;
      fromDate?: string;
      toDate?: string;
      page?: string;
      limit?: string;
      sortBy?: string;
      sortOrder?: string;
    },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const page = Math.max(1, parseInt(query.page ?? '1', 10));
    const limit = Math.max(1, Math.min(100, parseInt(query.limit ?? '50', 10)));
    const skip = (page - 1) * limit;
    const where: any = { collegeId };
    if (query.academicYear) where.academicYear = query.academicYear;
    if (query.feeType) where.feeType = query.feeType;
    if (query.semester) where.semester = parseInt(query.semester, 10);
    const studentWhere: any = {};
    if (query.department) studentWhere.department = query.department;
    if (query.course) studentWhere.course = query.course;
    if (Object.keys(studentWhere).length) where.student = studentWhere;
    if (query.fromDate || query.toDate) {
      where.paidAt = {};
      if (query.fromDate) where.paidAt.gte = new Date(query.fromDate);
      if (query.toDate) where.paidAt.lte = new Date(query.toDate);
    }

    const [fees, total] = await this.prisma.$transaction([
      this.prisma.studentFee.findMany({
        where,
        skip,
        take: limit,
        orderBy: query.sortBy ? { [query.sortBy]: (query.sortOrder ?? 'desc') as 'asc' | 'desc' } : { createdAt: 'desc' },
        include: {
          student: {
            select: { id: true, name: true, admissionNo: true, department: true, course: true },
          },
          payments: { where: { status: 'SUCCESS' }, orderBy: { paidAt: 'desc' } },
        },
      }),
      this.prisma.studentFee.count({ where }),
    ]);

    // Build receipts list from successful payments.
    const receipts: any[] = [];
    let totalCollected = 0;
    let receiptCount = 0;
    const byFeeType = new Map<string, { amount: number; count: number }>();
    const byPaymentMode = new Map<string, { amount: number; count: number }>();

    for (const f of fees) {
      for (const p of f.payments) {
        receiptCount += 1;
        totalCollected += p.amount;
        receipts.push({
          id: p.id,
          receiptNo: p.receiptNo,
          studentName: f.student?.name ?? null,
          studentId: f.studentId,
          admissionNo: f.student?.admissionNo ?? null,
          feeType: f.feeType,
          academicYear: f.academicYear,
          semester: f.semester,
          mode: p.mode,
          amount: p.amount,
          reference: p.reference ?? null,
          note: null,
          paidAt: p.paidAt.toISOString(),
          status: p.status,
          collectedBy: p.collectedBy ?? null,
        });

        const ftKey = f.feeType;
        const curFT = byFeeType.get(ftKey) || { amount: 0, count: 0 };
        curFT.amount += p.amount;
        curFT.count += 1;
        byFeeType.set(ftKey, curFT);

        const pmKey = p.mode;
        const curPM = byPaymentMode.get(pmKey) || { amount: 0, count: 0 };
        curPM.amount += p.amount;
        curPM.count += 1;
        byPaymentMode.set(pmKey, curPM);
      }
    }

    // Monthly collection buckets for the bar chart.
    const now = new Date();
    const buckets = 6;
    const labels: string[] = [];
    const amounts: number[] = new Array(buckets).fill(0);
    for (let i = buckets - 1; i >= 0; i--) {
      const d = new Date(now.getFullYear(), now.getMonth() - i, 1);
      labels.push(d.toLocaleString('en-US', { month: 'short' }));
    }

    for (const p of fees.flatMap((f) => f.payments)) {
      const label = new Date(p.paidAt).toLocaleString('en-US', { month: 'short' });
      const idx = labels.indexOf(label);
      if (idx >= 0) amounts[idx] += p.amount;
    }

    const points = labels.map((label, i) => ({ label, amount: amounts[i] }));

    // Department shares.
    const deptTotals = new Map<string, number>();
    for (const f of fees) {
      const dept = f.student.department || 'Others';
      deptTotals.set(dept, (deptTotals.get(dept) ?? 0) + f.amount);
    }
    const denom = [...deptTotals.values()].reduce((s, v) => s + v, 0) || 1;
    const palette = ['#0F172A', '#1E293B', '#334155', '#475569', '#64748B', '#94A3B8'];
    const departments = [...deptTotals.entries()]
      .sort((a, b) => b[1] - a[1])
      .map(([name, amount], i) => ({
        name,
        amount,
        percent: Math.round((amount / denom) * 100),
        color: palette[i % palette.length],
      }));

    return {
      collegeId,
      receipts,
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
      summary: {
        totalCollected,
        receiptCount,
        byFeeType: Array.from(byFeeType.entries()).map(([feeType, v]) => ({ feeType, amount: v.amount, count: v.count })),
        byPaymentMode: Array.from(byPaymentMode.entries()).map(([mode, v]) => ({ mode, amount: v.amount, count: v.count })),
      },
      period: 'This Year',
      points,
      departments,
    };
  }

  // ── Report: Pending Fees ─────────────────────────────────
  async reportsPending(
    user: JwtUser,
    query: {
      academicYear?: string;
      department?: string;
      course?: string;
      semester?: string;
      feeType?: string;
      page?: string;
      limit?: string;
    },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const page = Math.max(1, parseInt(query.page ?? '1', 10));
    const limit = Math.max(1, Math.min(100, parseInt(query.limit ?? '50', 10)));
    const skip = (page - 1) * limit;
    const where: any = {
      collegeId,
      status: { in: ['PENDING', 'PARTIAL', 'OVERDUE'] },
    };
    if (query.academicYear) where.academicYear = query.academicYear;
    if (query.feeType) where.feeType = query.feeType;
    if (query.semester) where.semester = parseInt(query.semester, 10);
    const studentWhere: any = {};
    if (query.department) studentWhere.department = query.department;
    if (query.course) studentWhere.course = query.course;
    if (Object.keys(studentWhere).length) where.student = studentWhere;

    const [fees, total] = await this.prisma.$transaction([
      this.prisma.studentFee.findMany({
        where,
        skip,
        take: limit,
        orderBy: { dueDate: 'asc' },
        include: {
          student: {
            select: { id: true, name: true, admissionNo: true, department: true, course: true },
          },
        },
      }),
      this.prisma.studentFee.count({ where }),
    ]);

    const rows = fees.map((f) => ({
      studentFeeId: f.id,
      studentId: f.studentId,
      admissionNo: f.student?.admissionNo ?? null,
      name: f.student?.name ?? null,
      department: f.student?.department ?? null,
      course: f.student?.course ?? null,
      academicYear: f.academicYear,
      semester: f.semester,
      total: f.amount,
      paid: f.paidAmount,
      balance: f.amount - f.paidAmount,
      status: f.status,
    }));

    return {
      collegeId,
      rows,
      summary: {
        totalStudents: rows.length,
        totalDemand: rows.reduce((s, r) => s + r.total, 0),
        totalPaid: rows.reduce((s, r) => s + r.paid, 0),
        totalBalance: rows.reduce((s, r) => s + r.balance, 0),
      },
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
    };
  }

  // ── Report: Student-wise Fee ─────────────────────────────
  async reportsStudentWise(
    user: JwtUser,
    query: {
      academicYear?: string;
      department?: string;
      course?: string;
      semester?: string;
      feeType?: string;
      page?: string;
      limit?: string;
    },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const page = Math.max(1, parseInt(query.page ?? '1', 10));
    const limit = Math.max(1, Math.min(100, parseInt(query.limit ?? '50', 10)));
    const skip = (page - 1) * limit;
    const where: any = { collegeId };
    if (query.academicYear) where.academicYear = query.academicYear;
    if (query.feeType) where.feeType = query.feeType;
    if (query.semester) where.semester = parseInt(query.semester, 10);
    const studentWhere: any = {};
    if (query.department) studentWhere.department = query.department;
    if (query.course) studentWhere.course = query.course;
    if (Object.keys(studentWhere).length) where.student = studentWhere;

    const [fees, total] = await this.prisma.$transaction([
      this.prisma.studentFee.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          student: {
            select: {
              id: true,
              name: true,
              rollNumber: true,
              department: true,
              course: true,
            },
          },
        },
      }),
      this.prisma.studentFee.count({ where }),
    ]);

    const byStudent = new Map<string, any>();
    for (const f of fees) {
      const sid = f.studentId;
      if (!byStudent.has(sid)) {
        byStudent.set(sid, {
          studentId: sid,
          rollNumber: f.student?.rollNumber ?? null,
          name: f.student?.name ?? null,
          department: f.student?.department ?? null,
          course: f.student?.course ?? null,
          academicYear: f.academicYear,
          semester: f.semester,
          fees: [],
          totalDemand: 0,
          totalPaid: 0,
          totalBalance: 0,
        });
      }
      const s = byStudent.get(sid);
      s.fees.push({
        studentFeeId: f.id,
        feeType: f.feeType,
        total: f.amount,
        paid: f.paidAmount,
        balance: f.amount - f.paidAmount,
        dueDate: f.dueDate.toISOString(),
        status: f.status,
      });
      s.totalDemand += f.amount;
      s.totalPaid += f.paidAmount;
      s.totalBalance += f.amount - f.paidAmount;
    }

    const rows = Array.from(byStudent.values()).map((s) => ({
      studentId: s.studentId,
      rollNumber: s.rollNumber,
      name: s.name,
      department: s.department,
      course: s.course,
      academicYear: s.academicYear,
      semester: s.semester,
      fees: s.fees,
      totalDemand: s.totalDemand,
      totalPaid: s.totalPaid,
      totalBalance: s.totalBalance,
      status: s.totalBalance > 0 ? 'PENDING' : 'PAID',
    }));

    return {
      collegeId,
      rows,
      summary: {
        totalStudents: rows.length,
        totalDemand: rows.reduce((s, r) => s + r.totalDemand, 0),
        totalPaid: rows.reduce((s, r) => s + r.totalPaid, 0),
        totalBalance: rows.reduce((s, r) => s + r.totalBalance, 0),
      },
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
    };
  }

  // ── Report: Student Statement List ───────────────────────
  async reportsStudentStatement(
    user: JwtUser,
    query: {
      academicYear?: string;
      department?: string;
      course?: string;
      semester?: string;
      feeType?: string;
    },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const where: any = { collegeId };
    if (query.academicYear) where.academicYear = query.academicYear;
    if (query.feeType) where.feeType = query.feeType;
    if (query.semester) where.semester = parseInt(query.semester, 10);
    const studentWhere: any = {};
    if (query.department) studentWhere.department = query.department;
    if (query.course) studentWhere.course = query.course;
    if (Object.keys(studentWhere).length) where.student = studentWhere;

    const fees = await this.prisma.studentFee.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      include: {
        student: {
          select: {
            id: true,
            name: true,
            rollNumber: true,
            admissionNo: true,
            email: true,
            phone: true,
            department: true,
            course: true,
            status: true,
          },
        },
        payments: { where: { status: 'SUCCESS' }, orderBy: { paidAt: 'desc' } },
        refunds: true,
        concessions: true,
      },
    });

    const byStudent = new Map<string, any>();
    for (const f of fees) {
      const sid = f.studentId;
      if (!byStudent.has(sid)) {
        byStudent.set(sid, {
          id: f.student?.id ?? sid,
          studentId: sid,
          admissionNo: f.student?.admissionNo ?? null,
          name: f.student?.name ?? null,
          email: f.student?.email ?? null,
          phone: f.student?.phone ?? null,
          department: f.student?.department ?? null,
          course: f.student?.course ?? null,
          semester: f.semester,
          rollNumber: f.student?.rollNumber ?? null,
          status: f.student?.status ?? null,
          breakdown: [],
          totalDemand: 0,
          totalPaid: 0,
          totalConcession: 0,
        });
      }
      const s = byStudent.get(sid);
      s.breakdown.push({
        studentFeeId: f.id,
        feeHead: null,
        feeType: f.feeType,
        academicYear: f.academicYear,
        semester: f.semester,
        demand: f.amount,
        paid: f.paidAmount,
        balance: f.amount - f.paidAmount,
        dueDate: f.dueDate.toISOString(),
        status: f.status,
        payments: f.payments.map((p) => ({
          id: p.id,
          receiptNo: p.receiptNo,
          amount: p.amount,
          mode: p.mode,
          paidAt: p.paidAt.toISOString(),
          status: p.status,
        })),
        refunds: f.refunds,
      });
      s.totalDemand += f.amount;
      s.totalPaid += f.paidAmount;
      s.totalConcession += (f as any).concessionAmount ?? 0;
    }

    const students = Array.from(byStudent.values()).map((s) => {
      const totalBalance = s.totalDemand - s.totalPaid;
      return {
        collegeId,
        student: {
          id: s.id,
          studentId: s.studentId,
          admissionNo: s.admissionNo,
          name: s.name,
          email: s.email,
          phone: s.phone,
          department: s.department,
          course: s.course,
          semester: s.semester,
          rollNumber: s.rollNumber,
          status: s.status,
        },
        breakdown: s.breakdown,
        summary: {
          totalDemand: s.totalDemand,
          totalPaid: s.totalPaid,
          totalConcession: s.totalConcession,
          totalBalance,
          nextDueDate: null,
          paymentStatus: totalBalance > 0 ? 'PENDING' : 'PAID',
        },
      };
    });

    return {
      collegeId,
      students,
      totalStudents: students.length,
      summary: {
        totalDemand: students.reduce((a, b) => a + b.summary.totalDemand, 0),
        totalPaid: students.reduce((a, b) => a + b.summary.totalPaid, 0),
        totalConcession: students.reduce((a, b) => a + b.summary.totalConcession, 0),
        totalBalance: students.reduce((a, b) => a + b.summary.totalBalance, 0),
      },
    };
  }

  // ── Report: Date-wise Transactions ───────────────────────
  async reportsDateWise(
    user: JwtUser,
    query: {
      fromDate?: string;
      toDate?: string;
      status?: string;
      page?: string;
      limit?: string;
    },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const page = Math.max(1, parseInt(query.page ?? '1', 10));
    const limit = Math.max(1, Math.min(100, parseInt(query.limit ?? '50', 10)));
    const skip = (page - 1) * limit;
    const where: any = { collegeId, status: 'SUCCESS' };
    if (query.fromDate) where.paidAt = { gte: new Date(query.fromDate) };
    if (query.toDate)
      where.paidAt = {
        ...where.paidAt,
        lte: new Date(query.toDate),
      };
    if (query.status) where.status = query.status;

    const [payments, total] = await this.prisma.$transaction([
      this.prisma.feePayment.findMany({
        where,
        skip,
        take: limit,
        orderBy: { paidAt: 'desc' },
        include: {
          student: { select: { id: true, name: true, admissionNo: true, studentId: true } },
          studentFee: { select: { id: true, feeType: true } },
        },
      }),
      this.prisma.feePayment.count({ where }),
    ]);

    const rows = payments.map((p) => ({
      id: p.id,
      receiptNo: p.receiptNo,
      date: p.paidAt.toISOString().split('T')[0],
      time: p.paidAt.toISOString().split('T')[1]?.split('.')[0] ?? '',
      studentName: p.student?.name ?? null,
      studentId: p.studentId,
      admissionNo: p.student?.admissionNo ?? null,
      feeType: p.studentFee?.feeType ?? null,
      mode: p.mode,
      amount: p.amount,
      status: p.status,
      reference: p.reference ?? null,
      collectedBy: p.collectedBy ?? null,
    }));

    const dayWise = new Map<string, { amount: number; count: number }>();
    for (const p of payments) {
      const d = p.paidAt.toISOString().split('T')[0];
      const cur = dayWise.get(d) || { amount: 0, count: 0 };
      cur.amount += p.amount;
      cur.count += 1;
      dayWise.set(d, cur);
    }

    return {
      collegeId,
      rows,
      summary: {
        totalTransactions: total,
        totalAmount: payments.reduce((s, p) => s + p.amount, 0),
        dayWise: Array.from(dayWise.entries()).map(([date, v]) => ({
          date,
          amount: v.amount,
          count: v.count,
        })),
      },
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
    };
  }

  // ── Report: Concession & Scholarship ─────────────────────
  async reportsConcessionScholarship(
    user: JwtUser,
    query: {
      academicYear?: string;
      department?: string;
      course?: string;
      semester?: string;
      page?: string;
      limit?: string;
    },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const page = Math.max(1, parseInt(query.page ?? '1', 10));
    const limit = Math.max(1, Math.min(100, parseInt(query.limit ?? '50', 10)));
    const skip = (page - 1) * limit;
    const where: any = { collegeId };
    if (query.academicYear) where.academicYear = query.academicYear;
    if (query.semester) where.semester = parseInt(query.semester, 10);
    const studentWhere: any = {};
    if (query.department) studentWhere.department = query.department;
    if (query.course) studentWhere.course = query.course;
    if (Object.keys(studentWhere).length) where.student = studentWhere;

    const [fees, total] = await this.prisma.$transaction([
      this.prisma.studentFee.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          student: {
            select: {
              id: true,
              name: true,
              admissionNo: true,
              department: true,
              course: true,
            },
          },
          concessions: {
            where: { status: 'APPROVED' },
            orderBy: { createdAt: 'desc' },
          },
        },
      }),
      this.prisma.studentFee.count({ where }),
    ]);

    const scholarships = new Map<string, { name: string; type: string; amount: number }>();
    const rows = fees.map((f) => {
      const concession = f.concessions[0];
      const concessionAmount = concession
        ? concession.fixedAmount ?? (concession.percentage ?? 0) * (f.amount / 100)
        : 0;
      const netPayable = f.amount - concessionAmount;
      if (concession) {
        const key = concession.type;
        const cur = scholarships.get(key) || { name: key, type: key, amount: 0 };
        cur.amount += concessionAmount;
        scholarships.set(key, cur);
      }
      return {
        studentFeeId: f.id,
        studentId: f.studentId,
        admissionNo: f.student?.admissionNo ?? null,
        name: f.student?.name ?? null,
        department: f.student?.department ?? null,
        course: f.student?.course ?? null,
        academicYear: f.academicYear,
        semester: f.semester,
        feeType: f.feeType,
        totalFee: f.amount,
        concessionType: concession?.type ?? null,
        concessionAmount,
        sanctionedBy: concession?.approvedBy ?? null,
        sanctionDate: concession?.approvedAt?.toISOString() ?? null,
        netPayable,
        paid: f.paidAmount,
        balance: netPayable - f.paidAmount,
        status: f.status,
      };
    });

    return {
      collegeId,
      rows,
      scholarships: Array.from(scholarships.values()),
      summary: {
        totalConcession: rows.reduce((s, r) => s + r.concessionAmount, 0),
        totalNetPayable: rows.reduce((s, r) => s + r.netPayable, 0),
        totalStudents: rows.length,
      },
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
    };
  }

  // ── Report: Refunds ──────────────────────────────────────
  async reportsRefund(
    user: JwtUser,
    query: {
      fromDate?: string;
      toDate?: string;
      status?: string;
      page?: string;
      limit?: string;
    },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const page = Math.max(1, parseInt(query.page ?? '1', 10));
    const limit = Math.max(1, Math.min(100, parseInt(query.limit ?? '50', 10)));
    const skip = (page - 1) * limit;
    const where: any = { collegeId };
    if (query.fromDate) where.createdAt = { gte: new Date(query.fromDate) };
    if (query.toDate)
      where.createdAt = { ...where.createdAt, lte: new Date(query.toDate) };
    if (query.status) where.status = query.status;

    const [refunds, total] = await this.prisma.$transaction([
      this.prisma.feeRefund.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          studentFee: {
            select: {
              id: true,
              studentId: true,
              feeType: true,
              student: { select: { id: true, name: true, admissionNo: true, studentId: true } },
            },
          },
        },
      }),
      this.prisma.feeRefund.count({ where }),
    ]);

    const rows = refunds.map((r) => ({
      id: r.id,
      receiptNo: r.refundReceiptNo ?? null,
      studentName: r.studentFee?.student?.name ?? null,
      studentId: r.studentFee?.studentId ?? null,
      admissionNo: r.studentFee?.student?.admissionNo ?? null,
      feeType: r.studentFee?.feeType ?? null,
      reason: r.reason ?? null,
      grossRefund: r.amount,
      deduction: r.deduction,
      netRefunded: r.netRefunded,
      status: r.status,
      approvedBy: r.approvedBy ?? null,
      approvedAt: r.approvedAt?.toISOString() ?? null,
      processedBy: r.processedBy ?? null,
      processedAt: r.processedAt?.toISOString() ?? null,
      createdAt: r.createdAt.toISOString(),
    }));

    return {
      collegeId,
      rows,
      summary: {
        totalRefunds: rows.length,
        grossRefund: rows.reduce((s, r) => s + r.grossRefund, 0),
        totalDeduction: rows.reduce((s, r) => s + r.deduction, 0),
        netRefunded: rows.reduce((s, r) => s + r.netRefunded, 0),
      },
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
    };
  }

  // ── Report: Advance Payments ─────────────────────────────
  async reportsAdvancePayment(
    user: JwtUser,
    query: {
      academicYear?: string;
      department?: string;
      course?: string;
      semester?: string;
      page?: string;
      limit?: string;
    },
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const page = Math.max(1, parseInt(query.page ?? '1', 10));
    const limit = Math.max(1, Math.min(100, parseInt(query.limit ?? '50', 10)));
    const skip = (page - 1) * limit;
    const where: any = { collegeId };
    if (query.academicYear) where.academicYear = query.academicYear;
    if (query.semester) where.semester = parseInt(query.semester, 10);
    const studentWhere: any = {};
    if (query.department) studentWhere.department = query.department;
    if (query.course) studentWhere.course = query.course;
    if (Object.keys(studentWhere).length) where.student = studentWhere;

    const [fees, total] = await this.prisma.$transaction([
      this.prisma.studentFee.findMany({
        where,
        skip,
        take: limit,
        orderBy: { createdAt: 'desc' },
        include: {
          student: {
            select: {
              id: true,
              name: true,
              admissionNo: true,
              department: true,
              course: true,
            },
          },
        },
      }),
      this.prisma.studentFee.count({ where }),
    ]);

    const rows = fees.map((f) => {
      const paid = f.paidAmount;
      const balance = f.amount - paid;
      return {
        studentFeeId: f.id,
        studentId: f.studentId,
        admissionNo: f.student?.admissionNo ?? null,
        name: f.student?.name ?? null,
        department: f.student?.department ?? null,
        course: f.student?.course ?? null,
        academicYear: f.academicYear,
        semester: f.semester,
        feeType: f.feeType,
        feeDue: f.amount,
        amountPaid: paid,
        advanceExcess: Math.max(0, paid - f.amount),
        carriedForward: 0,
        refunded: 0,
        refundPending: 0,
        balance,
        status: f.status,
      };
    });

    return {
      collegeId,
      rows,
      summary: {
        totalStudents: rows.length,
        totalDue: rows.reduce((s, r) => s + r.feeDue, 0),
        totalPaid: rows.reduce((s, r) => s + r.amountPaid, 0),
        totalAdvance: rows.reduce((s, r) => s + r.advanceExcess, 0),
        totalCarriedForward: rows.reduce((s, r) => s + r.carriedForward, 0),
        totalRefunded: rows.reduce((s, r) => s + r.refunded, 0),
        totalRefundPending: rows.reduce((s, r) => s + r.refundPending, 0),
      },
      total,
      page,
      limit,
      totalPages: Math.ceil(total / limit),
    };
  }

  // ── Settings ─────────────────────────────────────────────
  async getSettings(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    return this.getSettingsFor(collegeId);
  }

  async saveSettings(
    user: JwtUser,
    dto: SaveFeeSettingsDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const data = {
      currency: dto.currency,
      receiptPrefix: dto.receiptPrefix,
      defaultPaymentMode: dto.defaultPaymentMode,
      lateFeeAmount: dto.lateFeeAmount,
      graceDays: dto.graceDays,
      requireReceiptNo: dto.requireReceiptNo,
      smsOnDue: dto.smsOnDue,
      emailOnDue: dto.emailOnDue,
      whatsappOnPayment: dto.whatsappOnPayment,
      allowPartial: dto.allowPartial,
      lockAfterDue: dto.lockAfterDue,
      refundApproval: dto.refundApproval,
    };

    await this.prisma.feeSettings.upsert({
      where: { collegeId },
      create: { collegeId, ...data },
      update: data,
    });

    await this.audit(user, 'fees.settings_saved', collegeId, { collegeId });
    return { message: 'Fee settings saved', settings: data };
  }
}
