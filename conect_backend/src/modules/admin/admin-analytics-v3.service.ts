import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { DashboardV3QueryDto } from './dto/dashboard-v3-query.dto';

@Injectable()
export class AdminAnalyticsV3Service {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  // ─────────────────────────────────────────────────────────
  // Date window helper — same semantics as dashboardV2 so
  // "today" means the same thing everywhere.
  // ─────────────────────────────────────────────────────────
  private resolveWindow(q: DashboardV3QueryDto) {
    const today = new Date();
    today.setHours(0, 0, 0, 0);

    let start = new Date(today);
    let end = new Date(today.getTime() + 86400000);

    if (q.range === 'yesterday') {
      start = new Date(today.getTime() - 86400000);
      end = new Date(today);
    } else if (q.range === 'week') {
      start = new Date(today.getTime() - 6 * 86400000);
    } else if (q.range === 'month') {
      start = new Date(today.getFullYear(), today.getMonth(), 1);
    } else if (q.range === 'custom' && q.from && q.to) {
      start = new Date(q.from);
      start.setHours(0, 0, 0, 0);
      end = new Date(q.to);
      end.setHours(0, 0, 0, 0);
      end = new Date(end.getTime() + 86400000);
    }

    const spanMs = end.getTime() - start.getTime();
    const prevStart = new Date(start.getTime() - spanMs);
    const prevEnd = new Date(start);

    return { start, end, prevStart, prevEnd };
  }

  // ─────────────────────────────────────────────────────────
  // MAIN DASHBOARD
  // ─────────────────────────────────────────────────────────
  async dashboard(user: JwtUser, q: DashboardV3QueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const { start, end, prevStart, prevEnd } = this.resolveWindow(q);
    const ay = q.academicYear;

    // ══════ Student strength (single round-trip per bucket) ══════
    const studentWhere: any = { schoolId, status: 'ACTIVE' };
    if (ay) studentWhere.classRoom = { academicYear: ay };

    const [
      school,
      adminUser,
      totalActive,
      boys,
      girls,
      inactive,
      newAdmissions,
      activeStudentsForAtt,
    ] = await Promise.all([
      this.prisma.school.findUnique({
        where: { id: schoolId },
        select: { name: true, logoUrl: true, academicYear: true, workingDays: true },
      }),
      this.prisma.user.findUnique({
        where: { id: user.id },
        select: { name: true, avatarUrl: true },
      }),
      this.prisma.studentProfile.count({ where: studentWhere }),
      this.prisma.studentProfile.count({ where: { ...studentWhere, gender: 'MALE' } }),
      this.prisma.studentProfile.count({ where: { ...studentWhere, gender: 'FEMALE' } }),
      this.prisma.studentProfile.count({ where: { schoolId, status: 'INACTIVE' } }),
      this.prisma.studentProfile.count({
        where: { schoolId, admissionDate: { gte: start, lt: end } },
      }),
      this.prisma.studentProfile.findMany({
        where: studentWhere,
        select: { id: true },
      }),
    ]);
    const activeStudentIds = activeStudentsForAtt.map((s) => s.id);

    // ══════ Teacher strength ══════
    const [totalTeachers, activeTeachers] = await Promise.all([
      this.prisma.teacherProfile.count({ where: { schoolId } }),
      this.prisma.teacherProfile.count({ where: { schoolId, status: 'ACTIVE' } }),
    ]);

    // ══════ Student attendance (DISTINCT students per status) ══════
    // groupBy studentId + status → prevents duplicate-row double counting.
    const attGroups = activeStudentIds.length
      ? await this.prisma.attendance.groupBy({
          by: ['studentId', 'status'],
          where: {
            schoolId,
            date: { gte: start, lt: end },
            studentId: { in: activeStudentIds },
          },
          _count: { _all: true },
        })
      : [];

    // Collapse: for each student take their "strongest" status for the window.
    // Priority: PRESENT > HALF_DAY > LATE > LEAVE > ABSENT (so a student present
    // on any day in range isn't erased by an absent day in the same range).
    const priority: Record<string, number> = {
      PRESENT: 5, HALF_DAY: 4, LATE: 3, LEAVE: 2, ABSENT: 1,
    };
    const perStudent: Record<string, string> = {};
    for (const g of attGroups) {
      const cur = perStudent[g.studentId];
      if (!cur || priority[g.status] > priority[cur]) {
        perStudent[g.studentId] = g.status;
      }
    }
    const statusBuckets = { PRESENT: 0, ABSENT: 0, LATE: 0, HALF_DAY: 0, LEAVE: 0 };
    for (const s of Object.values(perStudent)) {
      (statusBuckets as any)[s] = ((statusBuckets as any)[s] ?? 0) + 1;
    }
    const markedCount = Object.keys(perStudent).length;
    const unmarkedStudents = Math.max(0, activeStudentIds.length - markedCount);

    // Previous-period present count (for trend)
    const prevPresent = activeStudentIds.length
      ? await this.prisma.attendance.groupBy({
          by: ['studentId'],
          where: {
            schoolId,
            date: { gte: prevStart, lt: prevEnd },
            status: 'PRESENT',
            studentId: { in: activeStudentIds },
          },
        })
      : [];
    const prevPresentCount = prevPresent.length;

    // ══════ Teacher attendance ══════
    const teacherAttGroups = await this.prisma.teacherAttendance.groupBy({
      by: ['teacherId', 'status'],
      where: { schoolId, date: { gte: start, lt: end } },
      _count: { _all: true },
    });
    const teacherPerStatus: Record<string, string> = {};
    for (const g of teacherAttGroups) {
      const cur = teacherPerStatus[g.teacherId];
      if (!cur || (priority[g.status] ?? 0) > (priority[cur] ?? 0)) {
        teacherPerStatus[g.teacherId] = g.status;
      }
    }
    const teacherBuckets = { PRESENT: 0, ABSENT: 0, LEAVE: 0, LATE: 0 };
    for (const s of Object.values(teacherPerStatus)) {
      (teacherBuckets as any)[s] = ((teacherBuckets as any)[s] ?? 0) + 1;
    }
    const teacherMarked = Object.keys(teacherPerStatus).length;
    const unmarkedTeachers = Math.max(0, activeTeachers - teacherMarked);

    // ══════ Fees (aggregation, no N+1) ══════
    const feeWhere: any = { schoolId };
    const [feeAgg, feePaidAgg, feePendingAgg, feeOverdueAgg] = await Promise.all([
      this.prisma.fee.aggregate({ where: feeWhere, _sum: { amount: true }, _count: true }),
      this.prisma.fee.aggregate({
        where: { ...feeWhere, status: 'PAID' },
        _sum: { amount: true, paidAmount: true },
        _count: true,
      }),
      this.prisma.fee.aggregate({
        where: { ...feeWhere, status: 'PENDING' },
        _sum: { amount: true, paidAmount: true },
        _count: true,
      }),
      this.prisma.fee.aggregate({
        where: { ...feeWhere, status: 'OVERDUE' },
        _sum: { amount: true, paidAmount: true },
        _count: true,
      }),
    ]);

    // ══════ Alerts & upcoming ══════
    const [pendingReports, upcomingExams, holiday] = await Promise.all([
      this.prisma.reportedPost.count({ where: { schoolId, status: 'PENDING' } }),
      this.prisma.exam.findMany({
        where: { schoolId, startDate: { gte: new Date() } },
        orderBy: { startDate: 'asc' },
        take: 5,
        include: { classRoom: { select: { name: true, section: true } } },
      }),
      this.isHolidayToday(school?.workingDays ?? []),
    ]);

    const studentMarkedPercent =
      activeStudentIds.length > 0
        ? Math.round((markedCount / activeStudentIds.length) * 100)
        : 0;
    const studentPresentPercent =
      markedCount > 0 ? Math.round((statusBuckets.PRESENT / markedCount) * 100) : 0;
    const prevStudentPresentPercent =
      activeStudentIds.length > 0
        ? Math.round((prevPresentCount / activeStudentIds.length) * 100)
        : 0;

    return {
      meta: {
        range: q.range,
        startDate: start.toISOString(),
        endDate: end.toISOString(),
        generatedAt: new Date().toISOString(),
        isHoliday: holiday,
        academicYear: school?.academicYear ?? null,
      },
      welcome: {
        adminName: adminUser?.name ?? 'Admin',
        adminAvatarUrl: adminUser?.avatarUrl ?? null,
        institutionName: school?.name ?? 'Your Institution',
        institutionLogoUrl: school?.logoUrl ?? null,
        academicYear: school?.academicYear ?? '—',
        todayLabel: new Date().toLocaleDateString('en-IN', {
          weekday: 'long', day: 'numeric', month: 'short', year: 'numeric',
        }),
      },
      students: {
        total: totalActive,
        boys,
        girls,
        inactive,
        newAdmissions,
      },
      teachers: {
        total: totalTeachers,
        active: activeTeachers,
        inactive: totalTeachers - activeTeachers,
      },
      attendance: {
        students: {
          present: statusBuckets.PRESENT,
          absent: statusBuckets.ABSENT,
          late: statusBuckets.LATE,
          halfDay: statusBuckets.HALF_DAY,
          onLeave: statusBuckets.LEAVE,
          unmarked: unmarkedStudents,
          markedPercent: studentMarkedPercent,
          presentPercentOfMarked: studentPresentPercent,
          previousPresentPercent: prevStudentPresentPercent,
          trend: studentPresentPercent - prevStudentPresentPercent,
          isHoliday: holiday,
        },
        teachers: {
          present: teacherBuckets.PRESENT,
          absent: teacherBuckets.ABSENT,
          late: teacherBuckets.LATE,
          onLeave: teacherBuckets.LEAVE,
          unmarked: unmarkedTeachers,
          presentPercent:
            activeTeachers > 0
              ? Math.round((teacherBuckets.PRESENT / activeTeachers) * 100)
              : 0,
        },
      },
      fees: {
        expected: feeAgg._sum.amount ?? 0,
        collected: feePaidAgg._sum.paidAmount ?? 0,
        pending: feePendingAgg._sum.amount ?? 0,
        overdue: feeOverdueAgg._sum.amount ?? 0,
        paidCount: feePaidAgg._count,
        pendingCount: feePendingAgg._count,
        overdueCount: feeOverdueAgg._count,
        collectionPercent:
          (feeAgg._sum.amount ?? 0) > 0
            ? Math.round(
                ((feePaidAgg._sum.paidAmount ?? 0) / (feeAgg._sum.amount ?? 1)) * 100,
              )
            : 0,
      },
      alerts: {
        pendingReports,
        unmarkedTeacherAttendance: unmarkedTeachers,
        unmarkedStudentAttendance: unmarkedStudents,
        overdueFeesCount: feeOverdueAgg._count,
      },
      upcomingExams: upcomingExams.map((e) => ({
        id: e.id,
        name: e.name,
        classLabel: `${e.classRoom.name}-${e.classRoom.section}`,
        startDate: e.startDate.toISOString(),
      })),
    };
  }

  // ─────────────────────────────────────────────────────────
  // CLASS-WISE ATTENDANCE — ONE groupBy, no N+1
  // ─────────────────────────────────────────────────────────
  async classWise(user: JwtUser, q: DashboardV3QueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const { start, end } = this.resolveWindow(q);

    const classWhere: any = { schoolId };
    if (q.academicYear) classWhere.academicYear = q.academicYear;

    const classes = await this.prisma.classRoom.findMany({
      where: classWhere,
      include: {
        classTeacher: { select: { name: true } },
        students: {
          where: {
            status: 'ACTIVE',
            ...(q.gender ? { gender: q.gender } : {}),
          },
          select: { id: true, gender: true },
        },
      },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    const allStudentIds = classes.flatMap((c) => c.students.map((s) => s.id));
    if (allStudentIds.length === 0) {
      return classes.map((c) => this.emptyClassRow(c));
    }

    // 1 groupBy for statuses, 1 for prev-period present
    const [statusGroups, prevPresent] = await Promise.all([
      this.prisma.attendance.groupBy({
        by: ['studentId', 'status'],
        where: {
          schoolId,
          date: { gte: start, lt: end },
          studentId: { in: allStudentIds },
        },
        _count: { _all: true },
      }),
      this.prisma.attendance.groupBy({
        by: ['studentId'],
        where: {
          schoolId,
          date: { gte: this.resolveWindow(q).prevStart, lt: this.resolveWindow(q).prevEnd },
          status: 'PRESENT',
          studentId: { in: allStudentIds },
        },
      }),
    ]);

    // student → strongest status
    const priority: Record<string, number> = {
      PRESENT: 5, HALF_DAY: 4, LATE: 3, LEAVE: 2, ABSENT: 1,
    };
    const perStudent: Record<string, string> = {};
    for (const g of statusGroups) {
      const cur = perStudent[g.studentId];
      if (!cur || priority[g.status] > priority[cur]) perStudent[g.studentId] = g.status;
    }
    const prevPresentSet = new Set(prevPresent.map((p) => p.studentId));

    return classes.map((c) => {
      const total = c.students.length;
      const boys = c.students.filter((s) => s.gender === 'MALE').length;
      const girls = c.students.filter((s) => s.gender === 'FEMALE').length;
      const ids = new Set(c.students.map((s) => s.id));

      let present = 0, absent = 0, late = 0, leave = 0, halfDay = 0;
      let marked = 0;
      for (const sid of ids) {
        const st = perStudent[sid];
        if (!st) continue;
        marked++;
        if (st === 'PRESENT') present++;
        else if (st === 'ABSENT') absent++;
        else if (st === 'LATE') late++;
        else if (st === 'LEAVE') leave++;
        else if (st === 'HALF_DAY') halfDay++;
      }
      const prevPresentCount = [...ids].filter((id) => prevPresentSet.has(id)).length;

      return {
        classRoomId: c.id,
        className: c.name,
        section: c.section,
        classTeacherName: c.classTeacher?.name ?? null,
        total, boys, girls,
        present, absent, late, leave, halfDay,
        unmarked: Math.max(0, total - marked),
        attendancePercent: marked > 0 ? Math.round((present / marked) * 100) : 0,
        previousPercent: total > 0 ? Math.round((prevPresentCount / total) * 100) : 0,
      };
    });
  }

  private emptyClassRow(c: any) {
    return {
      classRoomId: c.id, className: c.name, section: c.section,
      classTeacherName: c.classTeacher?.name ?? null,
      total: 0, boys: 0, girls: 0,
      present: 0, absent: 0, late: 0, leave: 0, halfDay: 0, unmarked: 0,
      attendancePercent: 0, previousPercent: 0,
    };
  }

  // ─────────────────────────────────────────────────────────
  // CLASS-WISE FEES — ONE groupBy per bucket across all classes
  // ─────────────────────────────────────────────────────────
  async classWiseFees(user: JwtUser, q: DashboardV3QueryDto) {
    const { schoolId } = this.schoolScope.scope(user);

    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId, ...(q.academicYear ? { academicYear: q.academicYear } : {}) },
      include: { students: { where: { status: 'ACTIVE' }, select: { id: true } } },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    const allIds = classes.flatMap((c) => c.students.map((s) => s.id));
    if (allIds.length === 0) return this.emptyFeeRows(classes);

    // Pull fee rows for all students in one query, aggregate in JS (cheap — fees
    // are a bounded set per student, typical <100k rows).
    const fees = await this.prisma.fee.findMany({
      where: { schoolId, studentId: { in: allIds } },
      select: {
        id: true, studentId: true, amount: true,
        paidAmount: true, status: true, dueDate: true,
      },
    });

    // student → aggregate
    const perStudent: Record<string, {
      expected: number; paid: number; pending: number;
      overdue: number; anyFee: boolean;
    }> = {};
    for (const f of fees) {
      const s = perStudent[f.studentId] ?? (perStudent[f.studentId] = {
        expected: 0, paid: 0, pending: 0, overdue: 0, anyFee: false,
      });
      s.anyFee = true;
      s.expected += f.amount;
      s.paid += f.paidAmount;
      if (f.status === 'OVERDUE') s.overdue += Math.max(0, f.amount - f.paidAmount);
      else if (f.status === 'PENDING') s.pending += Math.max(0, f.amount - f.paidAmount);
    }

    return classes.map((c) => {
      let expected = 0, collected = 0, pending = 0, overdue = 0;
      let fullyPaid = 0, partiallyPaid = 0, notPaid = 0, noFees = 0;
      for (const s of c.students) {
        const p = perStudent[s.id];
        if (!p || !p.anyFee) { noFees++; continue; }
        expected += p.expected;
        collected += p.paid;
        pending += p.pending;
        overdue += p.overdue;
        if (p.paid >= p.expected) fullyPaid++;
        else if (p.paid > 0) partiallyPaid++;
        else notPaid++;
      }
      return {
        classRoomId: c.id,
        className: c.name,
        section: c.section,
        totalStudents: c.students.length,
        fullyPaid, partiallyPaid, notPaid, noFees,
        expected, collected, pending, overdue,
        collectionPercent: expected > 0 ? Math.round((collected / expected) * 100) : 0,
      };
    });
  }

  private emptyFeeRows(classes: any[]) {
    return classes.map((c) => ({
      classRoomId: c.id, className: c.name, section: c.section,
      totalStudents: 0, fullyPaid: 0, partiallyPaid: 0, notPaid: 0, noFees: 0,
      expected: 0, collected: 0, pending: 0, overdue: 0, collectionPercent: 0,
    }));
  }

  // ─────────────────────────────────────────────────────────
  // TEACHER SUMMARY
  // ─────────────────────────────────────────────────────────
  async teachersSummary(user: JwtUser, q: DashboardV3QueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const { start, end } = this.resolveWindow(q);

    const [total, active, classTeacherIds, attendanceGroups] = await Promise.all([
      this.prisma.teacherProfile.count({ where: { schoolId } }),
      this.prisma.teacherProfile.count({ where: { schoolId, status: 'ACTIVE' } }),
      this.prisma.classRoom.findMany({
        where: { schoolId, classTeacherId: { not: null } },
        select: { classTeacherId: true },
      }),
      this.prisma.teacherAttendance.groupBy({
        by: ['teacherId', 'status'],
        where: { schoolId, date: { gte: start, lt: end } },
        _count: { _all: true },
      }),
    ]);

    const classTeacherSet = new Set(classTeacherIds.map((c) => c.classTeacherId!));
    const priority: Record<string, number> = { PRESENT: 5, HALF_DAY: 4, LATE: 3, LEAVE: 2, ABSENT: 1 };
    const perTeacher: Record<string, string> = {};
    for (const g of attendanceGroups) {
      const cur = perTeacher[g.teacherId];
      if (!cur || (priority[g.status] ?? 0) > (priority[cur] ?? 0)) {
        perTeacher[g.teacherId] = g.status;
      }
    }
    const buckets = { PRESENT: 0, ABSENT: 0, LEAVE: 0, LATE: 0 };
    for (const s of Object.values(perTeacher)) {
      (buckets as any)[s] = ((buckets as any)[s] ?? 0) + 1;
    }
    const marked = Object.keys(perTeacher).length;

    return {
      total,
      active,
      inactive: total - active,
      classTeachers: classTeacherSet.size,
      subjectTeachers: Math.max(0, active - classTeacherSet.size),
      present: buckets.PRESENT,
      absent: buckets.ABSENT,
      late: buckets.LATE,
      onLeave: buckets.LEAVE,
      unmarked: Math.max(0, active - marked),
      presentPercent: active > 0 ? Math.round((buckets.PRESENT / active) * 100) : 0,
    };
  }

  // ─────────────────────────────────────────────────────────
  // ACADEMIC OVERVIEW — published exams only
  // ─────────────────────────────────────────────────────────
  async academicOverview(user: JwtUser, q: DashboardV3QueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const today = new Date();

    const [upcoming, completed, exams] = await Promise.all([
      this.prisma.exam.findMany({
        where: { schoolId, startDate: { gte: today } },
        orderBy: { startDate: 'asc' },
        take: 5,
        include: { classRoom: { select: { name: true, section: true } } },
      }),
      this.prisma.exam.count({
        where: { schoolId, published: true, endDate: { lt: today } },
      }),
      this.prisma.exam.findMany({
        where: {
          schoolId, published: true,
          ...(q.academicYear ? { academicYear: q.academicYear } : {}),
        },
        include: { marks: true, classRoom: { select: { name: true, section: true } } },
        orderBy: { startDate: 'desc' },
        take: 20,
      }),
    ]);

    let appeared = 0, passed = 0, failed = 0;
    const classMap: Record<string, { name: string; section: string; total: number; count: number }> = {};
    const subjectMap: Record<string, { total: number; count: number }> = {};

    for (const e of exams) {
      for (const m of e.marks) {
        appeared++;
        if (m.marksObtained >= e.passMarks) passed++; else failed++;
        const key = e.classRoomId;
        const cm = classMap[key] ?? (classMap[key] = {
          name: e.classRoom.name, section: e.classRoom.section, total: 0, count: 0,
        });
        cm.total += m.marksObtained; cm.count++;
        const sm = subjectMap[m.subject] ?? (subjectMap[m.subject] = { total: 0, count: 0 });
        sm.total += m.marksObtained; sm.count++;
      }
    }

    return {
      upcomingExams: upcoming.map((e) => ({
        id: e.id, name: e.name,
        classLabel: `${e.classRoom.name}-${e.classRoom.section}`,
        startDate: e.startDate.toISOString(),
      })),
      completedExams: completed,
      appeared, passed, failed,
      passPercent: appeared > 0 ? Math.round((passed / appeared) * 100) : 0,
      classWise: Object.entries(classMap).map(([id, v]) => ({
        classRoomId: id,
        className: v.name, section: v.section,
        averageMarks: v.count > 0 ? Math.round((v.total / v.count) * 100) / 100 : 0,
      })),
      subjectWise: Object.entries(subjectMap).map(([subject, v]) => ({
        subject,
        averageMarks: v.count > 0 ? Math.round((v.total / v.count) * 100) / 100 : 0,
      })),
    };
  }

  // ─────────────────────────────────────────────────────────
  // ADMISSIONS OVERVIEW
  // ─────────────────────────────────────────────────────────
  async admissionsOverview(user: JwtUser, q: DashboardV3QueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const ay = q.academicYear;
    const now = new Date();
    const monthStart = new Date(now.getFullYear(), now.getMonth(), 1);

    const baseWhere: any = { schoolId };
    if (ay) baseWhere.classRoom = { academicYear: ay };

    const [total, thisMonth, pending, approved, rejected, transferred, classWise] =
      await Promise.all([
        this.prisma.studentProfile.count({ where: baseWhere }),
        this.prisma.studentProfile.count({
          where: { ...baseWhere, admissionDate: { gte: monthStart } },
        }),
        this.prisma.studentProfile.count({
          where: { ...baseWhere, admissionStatus: 'PENDING' },
        }),
        this.prisma.studentProfile.count({
          where: { ...baseWhere, admissionStatus: 'APPROVED' },
        }),
        this.prisma.studentProfile.count({
          where: { ...baseWhere, admissionStatus: 'REJECTED' },
        }),
        this.prisma.studentProfile.count({
          where: { ...baseWhere, status: 'TRANSFERRED' },
        }),
        this.prisma.classRoom.findMany({
          where: { schoolId, ...(ay ? { academicYear: ay } : {}) },
          include: { students: { select: { id: true } } },
          orderBy: [{ name: 'asc' }, { section: 'asc' }],
        }),
      ]);

    return {
      totalThisYear: total,
      newThisMonth: thisMonth,
      pending, approved, rejected, transferredOut: transferred,
      classWise: classWise.map((c) => ({
        classRoomId: c.id, className: c.name, section: c.section,
        admissions: c.students.length,
      })),
    };
  }

  // ─────────────────────────────────────────────────────────
  // HELPERS
  // ─────────────────────────────────────────────────────────
  private isHolidayToday(workingDays: string[]): boolean {
    if (!workingDays || workingDays.length === 0) return false;
    const day = new Date().toLocaleDateString('en-US', { weekday: 'long' }).toUpperCase();
    // workingDays values could be 'MONDAY', 'MON', etc. — accept either.
    const normalized = workingDays.map((d) => d.toUpperCase());
    const isWorking =
      normalized.includes(day) || normalized.includes(day.slice(0, 3));
    return !isWorking;
  }
}