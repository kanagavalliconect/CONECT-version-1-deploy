import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../../database/prisma.service';
import { SchoolScopeService } from '../../../common/guards/school-scope.service';
import { JwtUser } from '../../../common/interfaces/jwt-user.interface';

@Injectable()
export class ChartsService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  private today() {
    const d = new Date();
    d.setHours(0, 0, 0, 0);
    return d;
  }

  private tomorrow(t: Date) {
    return new Date(t.getTime() + 86400000);
  }

  /**
   * Chart 1 — Attendance distribution (Present / Absent / Late / Leave / Half / Unmarked)
   */
  async attendanceDonut(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = this.today();
    const tmr = this.tomorrow(t);

    const totalStudents = await this.prisma.studentProfile.count({
      where: { schoolId, status: 'ACTIVE' },
    });

    // distinct student per status (same logic as Phase 1 dashboard)
    const groups = await this.prisma.attendance.groupBy({
      by: ['studentId', 'status'],
      where: { schoolId, date: { gte: t, lt: tmr } },
      _count: { _all: true },
    });

    const priority: Record<string, number> = {
      PRESENT: 5, HALF_DAY: 4, LATE: 3, LEAVE: 2, ABSENT: 1,
    };
    const perStudent: Record<string, string> = {};
    for (const g of groups) {
      const cur = perStudent[g.studentId];
      if (!cur || priority[g.status] > priority[cur]) perStudent[g.studentId] = g.status;
    }
    const buckets = { PRESENT: 0, ABSENT: 0, LATE: 0, LEAVE: 0, HALF_DAY: 0 };
    for (const s of Object.values(perStudent)) (buckets as any)[s]++;

    const marked = Object.keys(perStudent).length;
    return [
      { key: 'PRESENT', label: 'Present', value: buckets.PRESENT },
      { key: 'ABSENT', label: 'Absent', value: buckets.ABSENT },
      { key: 'LATE', label: 'Late', value: buckets.LATE },
      { key: 'LEAVE', label: 'On Leave', value: buckets.LEAVE },
      { key: 'HALF_DAY', label: 'Half Day', value: buckets.HALF_DAY },
      { key: 'UNMARKED', label: 'Unmarked', value: Math.max(0, totalStudents - marked) },
    ];
  }

  /**
   * Chart 2 — Class-wise student strength (horizontal bar)
   */
  async classStrengthBar(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId },
      include: {
        students: { where: { status: 'ACTIVE' }, select: { gender: true } },
      },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    return classes.map((c) => ({
      label: `${c.name}-${c.section}`,
      boys: c.students.filter((s) => s.gender === 'MALE').length,
      girls: c.students.filter((s) => s.gender === 'FEMALE').length,
      total: c.students.length,
    }));
  }

  /**
   * Chart 3 — Class-wise attendance (stacked bar)
   */
  async classAttendanceStacked(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = this.today();
    const tmr = this.tomorrow(t);

    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId },
      include: { students: { where: { status: 'ACTIVE' }, select: { id: true } } },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });
    const allIds = classes.flatMap((c) => c.students.map((s) => s.id));
    if (allIds.length === 0) return [];

    const groups = await this.prisma.attendance.groupBy({
      by: ['studentId', 'status'],
      where: { schoolId, studentId: { in: allIds }, date: { gte: t, lt: tmr } },
      _count: { _all: true },
    });
    const priority: Record<string, number> = {
      PRESENT: 5, HALF_DAY: 4, LATE: 3, LEAVE: 2, ABSENT: 1,
    };
    const perStudent: Record<string, string> = {};
    for (const g of groups) {
      const cur = perStudent[g.studentId];
      if (!cur || priority[g.status] > priority[cur]) perStudent[g.studentId] = g.status;
    }

    return classes.map((c) => {
      let present = 0, absent = 0, leave = 0, unmarked = 0;
      for (const s of c.students) {
        const st = perStudent[s.id];
        if (!st) unmarked++;
        else if (st === 'PRESENT' || st === 'HALF_DAY' || st === 'LATE') present++;
        else if (st === 'ABSENT') absent++;
        else if (st === 'LEAVE') leave++;
      }
      return {
        label: `${c.name}-${c.section}`,
        present, absent, leave, unmarked,
      };
    });
  }

  /**
   * Chart 4 — Fee status distribution (donut: paid / partial / unpaid)
   */
  async feeStatusDonut(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const students = await this.prisma.studentProfile.findMany({
      where: { schoolId, status: 'ACTIVE' },
      select: { id: true },
    });
    if (students.length === 0) {
      return [
        { key: 'PAID', label: 'Fully Paid', value: 0 },
        { key: 'PARTIAL', label: 'Partially Paid', value: 0 },
        { key: 'UNPAID', label: 'Not Paid', value: 0 },
      ];
    }

    const fees = await this.prisma.fee.groupBy({
      by: ['studentId'],
      where: { schoolId, studentId: { in: students.map((s) => s.id) } },
      _sum: { amount: true, paidAmount: true },
    });
    const sumBy: Record<string, { expected: number; paid: number }> = {};
    for (const f of fees) {
      sumBy[f.studentId] = {
        expected: f._sum.amount ?? 0,
        paid: f._sum.paidAmount ?? 0,
      };
    }

    let paid = 0, partial = 0, unpaid = 0;
    for (const s of students) {
      const agg = sumBy[s.id];
      if (!agg) { unpaid++; continue; }
      if (agg.paid >= agg.expected) paid++;
      else if (agg.paid > 0) partial++;
      else unpaid++;
    }

    return [
      { key: 'PAID', label: 'Fully Paid', value: paid },
      { key: 'PARTIAL', label: 'Partially Paid', value: partial },
      { key: 'UNPAID', label: 'Not Paid', value: unpaid },
    ];
  }

  /**
   * Chart 5 — Fee progress ring (collected / expected amounts)
   */
  async feeProgressRing(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const agg = await this.prisma.fee.aggregate({
      where: { schoolId },
      _sum: { amount: true, paidAmount: true },
    });
    const expected = agg._sum.amount ?? 0;
    const collected = agg._sum.paidAmount ?? 0;
    return {
      expected,
      collected,
      percent: expected > 0 ? Math.round((collected / expected) * 100) : 0,
    };
  }

  /**
   * Chart 6 — Attendance trend (line, last 30 days)
   */
  async attendanceTrendLine(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const end = this.today();
    const start = new Date(end.getTime() - 29 * 86400000);

    const totalStudents = await this.prisma.studentProfile.count({
      where: { schoolId, status: 'ACTIVE' },
    });
    if (totalStudents === 0) return [];

    const groups = await this.prisma.attendance.groupBy({
      by: ['studentId', 'date', 'status'],
      where: { schoolId, date: { gte: start, lte: end } },
      _count: { _all: true },
    });

    const priority: Record<string, number> = {
      PRESENT: 5,
      HALF_DAY: 4,
      LATE: 3,
      LEAVE: 2,
      ABSENT: 1,
    };
    const statusByStudentDay: Record<string, string> = {};
    for (const g of groups) {
      const day = g.date.toISOString().split('T')[0];
      const key = `${day}:${g.studentId}`;
      const current = statusByStudentDay[key];
      if (!current || priority[g.status] > priority[current]) {
        statusByStudentDay[key] = g.status;
      }
    }

    const byDate: Record<string, number> = {};
    for (const [key, status] of Object.entries(statusByStudentDay)) {
      if (status !== 'PRESENT') continue;
      const day = key.split(':', 1)[0];
      byDate[day] = (byDate[day] ?? 0) + 1;
    }

    const out: { date: string; percent: number }[] = [];
    for (let i = 0; i < 30; i++) {
      const d = new Date(start.getTime() + i * 86400000);
      const key = d.toISOString().split('T')[0];
      const present = byDate[key] ?? 0;
      out.push({ date: key, percent: Math.round((present / totalStudents) * 100) });
    }
    return out;
  }

  /**
   * Chart 7 — Monthly fee collection (line)
   */
  async feeMonthlyLine(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const end = this.today();
    const start = new Date(end.getFullYear(), end.getMonth() - 5, 1);

    const fees = await this.prisma.fee.findMany({
      where: {
        schoolId,
        status: 'PAID',
        paidAt: { gte: start },
      },
      select: { paidAt: true, paidAmount: true },
    });

    const byMonth: Record<string, number> = {};
    for (const f of fees) {
      if (!f.paidAt) continue;
      const key = f.paidAt.toISOString().substring(0, 7); // YYYY-MM
      byMonth[key] = (byMonth[key] ?? 0) + f.paidAmount;
    }

    const out: { month: string; collected: number }[] = [];
    for (let i = 5; i >= 0; i--) {
      const d = new Date(end.getFullYear(), end.getMonth() - i, 1);
      const key = `${d.getFullYear()}-${String(d.getMonth() + 1).padStart(2, '0')}`;
      out.push({ month: key, collected: byMonth[key] ?? 0 });
    }
    return out;
  }

  /**
   * Chart 8 — Teacher attendance bar
   */
  async teacherAttendanceBar(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const t = this.today();
    const tmr = this.tomorrow(t);

    const groups = await this.prisma.teacherAttendance.groupBy({
      by: ['status'],
      where: { schoolId, date: { gte: t, lt: tmr } },
      _count: { _all: true },
    });
    const activeTeachers = await this.prisma.teacherProfile.count({
      where: { schoolId, status: 'ACTIVE' },
    });

    const buckets: Record<string, number> = {
      PRESENT: 0, ABSENT: 0, LATE: 0, LEAVE: 0,
    };
    for (const g of groups) buckets[g.status] = g._count._all;
    const marked = Object.values(buckets).reduce((a, b) => a + b, 0);
    buckets['UNMARKED'] = Math.max(0, activeTeachers - marked);

    return [
      { key: 'PRESENT', label: 'Present', value: buckets.PRESENT },
      { key: 'ABSENT', label: 'Absent', value: buckets.ABSENT },
      { key: 'LATE', label: 'Late', value: buckets.LATE },
      { key: 'LEAVE', label: 'Leave', value: buckets.LEAVE },
      { key: 'UNMARKED', label: 'Unmarked', value: buckets.UNMARKED },
    ];
  }

  /**
   * Chart 9 — Class-wise academic results
   */
  async academicResultsBar(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const exams = await this.prisma.exam.findMany({
      where: { schoolId, published: true },
      include: { marks: true, classRoom: { select: { name: true, section: true } } },
    });
    const byClass: Record<string, { label: string; total: number; count: number }> = {};
    for (const e of exams) {
      const k = e.classRoomId;
      const c = byClass[k] ?? (byClass[k] = {
        label: `${e.classRoom.name}-${e.classRoom.section}`, total: 0, count: 0,
      });
      for (const m of e.marks) {
        const pct = m.maxMarks > 0 ? (m.marksObtained / m.maxMarks) * 100 : 0;
        c.total += pct;
        c.count++;
      }
    }
    return Object.values(byClass).map((c) => ({
      label: c.label,
      averagePercent: c.count > 0 ? Math.round(c.total / c.count) : 0,
    }));
  }

  /**
   * Chart 10 — Admissions funnel
   */
  async admissionsFunnel(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const groups = await this.prisma.studentProfile.groupBy({
      by: ['admissionStatus'],
      where: { schoolId },
      _count: { _all: true },
    });
    const map: Record<string, number> = {};
    for (const g of groups) map[g.admissionStatus] = g._count._all;

    const stages = ['PENDING', 'APPROVED', 'REJECTED'];
    return stages
      .filter((s) => (map[s] ?? 0) > 0)
      .map((s) => ({ stage: s, count: map[s] ?? 0 }));
  }
}
