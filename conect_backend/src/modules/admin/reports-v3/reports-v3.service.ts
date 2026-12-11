import { Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../../database/prisma.service';
import { SchoolScopeService } from '../../../common/guards/school-scope.service';
import { JwtUser } from '../../../common/interfaces/jwt-user.interface';
import { ReportQueryDto } from './dto/report-query.dto';

@Injectable()
export class ReportsV3Service {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  private resolveWindow(q: ReportQueryDto) {
    const to = q.to ? new Date(q.to) : new Date();
    to.setHours(23, 59, 59, 999);
    const from = q.from
      ? new Date(q.from)
      : new Date(to.getTime() - 29 * 86400000);
    from.setHours(0, 0, 0, 0);
    return { from, to };
  }

  // ═══════════════════════════════════════════════════════
  // ATTENDANCE REPORTS
  // ═══════════════════════════════════════════════════════
  async dailyAttendance(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const { from, to } = this.resolveWindow(q);

    const where: any = {
      schoolId,
      date: { gte: from, lte: to },
    };
    if (q.classRoomId) {
      const students = await this.prisma.studentProfile.findMany({
        where: { schoolId, classRoomId: q.classRoomId },
        select: { id: true },
      });
      where.studentId = { in: students.map((s) => s.id) };
    }

    const records = await this.prisma.attendance.findMany({
      where,
      include: {
        student: {
          select: {
            name: true,
            studentProfile: {
              select: {
                admissionNo: true,
                rollNo: true,
                classRoom: { select: { name: true, section: true } },
              },
            },
          },
        },
      },
      orderBy: [{ date: 'desc' }, { student: { name: 'asc' } }],
    });

    return records.map((r) => ({
      date: r.date.toISOString().split('T')[0],
      admissionNo: r.student.studentProfile?.admissionNo ?? '',
      rollNo: r.student.studentProfile?.rollNo ?? '',
      student: r.student.name,
      class: r.student.studentProfile?.classRoom
        ? `${r.student.studentProfile.classRoom.name}-${r.student.studentProfile.classRoom.section}`
        : '',
      status: r.status,
      checkIn: r.checkIn?.toISOString() ?? '',
    }));
  }

  async monthlyAttendance(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const { from, to } = this.resolveWindow(q);

    const rows = await this.prisma.attendance.groupBy({
      by: ['studentId', 'status'],
      where: { schoolId, date: { gte: from, lte: to } },
      _count: { _all: true },
    });

    const byStudent: Record<string, { present: number; absent: number; late: number; leave: number; halfDay: number }> = {};
    for (const r of rows) {
      const s = byStudent[r.studentId] ?? (byStudent[r.studentId] = {
        present: 0, absent: 0, late: 0, leave: 0, halfDay: 0,
      });
      const k = r.status.toLowerCase().replace('_', '') as keyof typeof s;
      if (k in s) s[k] += r._count._all;
    }

    const studentIds = Object.keys(byStudent);
    const students = await this.prisma.studentProfile.findMany({
      where: { schoolId, id: { in: studentIds } },
      include: {
        user: { select: { name: true } },
        classRoom: { select: { name: true, section: true } },
      },
    });

    return students.map((s) => {
      const agg = byStudent[s.id];
      const total = agg.present + agg.absent + agg.late + agg.leave + agg.halfDay;
      return {
        admissionNo: s.admissionNo,
        rollNo: s.rollNo ?? '',
        student: s.user.name,
        class: s.classRoom ? `${s.classRoom.name}-${s.classRoom.section}` : '',
        present: agg.present,
        absent: agg.absent,
        late: agg.late,
        leave: agg.leave,
        halfDay: agg.halfDay,
        totalDays: total,
        percent: total > 0 ? Math.round((agg.present / total) * 100) : 0,
      };
    });
  }

  async classWiseAttendance(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const { from, to } = this.resolveWindow(q);

    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId, ...(q.academicYear ? { academicYear: q.academicYear } : {}) },
      include: {
        students: { where: { status: 'ACTIVE' }, select: { id: true } },
        classTeacher: { select: { name: true } },
      },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    const allIds = classes.flatMap((c) => c.students.map((s) => s.id));
    if (allIds.length === 0) {
      return classes.map((c) => ({
        class: `${c.name}-${c.section}`,
        classTeacher: c.classTeacher?.name ?? '',
        totalStudents: 0, present: 0, absent: 0, marked: 0, percent: 0,
      }));
    }

    const groups = await this.prisma.attendance.groupBy({
      by: ['studentId', 'status'],
      where: {
        schoolId,
        studentId: { in: allIds },
        date: { gte: from, lte: to },
      },
      _count: { _all: true },
    });

    const perStudent: Record<string, Record<string, number>> = {};
    for (const g of groups) {
      perStudent[g.studentId] = perStudent[g.studentId] ?? {};
      perStudent[g.studentId][g.status] = g._count._all;
    }

    return classes.map((c) => {
      let present = 0, absent = 0, marked = 0;
      for (const s of c.students) {
        const m = perStudent[s.id] ?? {};
        present += m['PRESENT'] ?? 0;
        absent += m['ABSENT'] ?? 0;
        marked += Object.values(m).reduce((a, b) => a + b, 0);
      }
      return {
        class: `${c.name}-${c.section}`,
        classTeacher: c.classTeacher?.name ?? '',
        totalStudents: c.students.length,
        present,
        absent,
        marked,
        percent: marked > 0 ? Math.round((present / marked) * 100) : 0,
      };
    });
  }

  async teacherAttendance(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const { from, to } = this.resolveWindow(q);

    const rows = await this.prisma.teacherAttendance.groupBy({
      by: ['teacherId', 'status'],
      where: { schoolId, date: { gte: from, lte: to } },
      _count: { _all: true },
    });

    const byTeacher: Record<string, Record<string, number>> = {};
    for (const r of rows) {
      byTeacher[r.teacherId] = byTeacher[r.teacherId] ?? {};
      byTeacher[r.teacherId][r.status] = r._count._all;
    }

    const teachers = await this.prisma.teacherProfile.findMany({
      where: { schoolId },
      include: { user: { select: { name: true } } },
    });

    return teachers.map((t) => {
      const m = byTeacher[t.id] ?? {};
      const present = m['PRESENT'] ?? 0;
      const absent = m['ABSENT'] ?? 0;
      const late = m['LATE'] ?? 0;
      const leave = m['LEAVE'] ?? 0;
      const total = present + absent + late + leave;
      return {
        employeeNo: t.employeeNo,
        teacher: t.user.name,
        specialization: t.specialization ?? '',
        present, absent, late, leave,
        totalDays: total,
        percent: total > 0 ? Math.round((present / total) * 100) : 0,
      };
    });
  }

  async absenteeReport(user: JwtUser, q: ReportQueryDto) {
    const all = await this.dailyAttendance(user, q);
    return all.filter((r) => r.status === 'ABSENT');
  }

  async lateArrivalReport(user: JwtUser, q: ReportQueryDto) {
    const all = await this.dailyAttendance(user, q);
    return all.filter((r) => r.status === 'LATE');
  }

  // ═══════════════════════════════════════════════════════
  // FEE REPORTS
  // ═══════════════════════════════════════════════════════
  async feeCollection(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const { from, to } = this.resolveWindow(q);

    const payments = await this.prisma.feePayment.findMany({
      where: {
        schoolId,
        status: 'SUCCESS',
        paidAt: { gte: from, lte: to },
      },
      include: {
        fee: { select: { title: true } },
        student: {
          select: {
            name: true,
            studentProfile: {
              select: {
                admissionNo: true,
                classRoom: { select: { name: true, section: true } },
              },
            },
          },
        },
      },
      orderBy: { paidAt: 'desc' },
    });

    return payments.map((payment) => ({
      date: payment.paidAt?.toISOString().split('T')[0] ?? '',
      transactionId: payment.id,
      receiptNumber: payment.receiptNumber ?? '',
      feeTitle: payment.fee.title,
      admissionNo: payment.student.studentProfile?.admissionNo ?? '',
      student: payment.student.name,
      class: payment.student.studentProfile?.classRoom
        ? `${payment.student.studentProfile.classRoom.name}-${payment.student.studentProfile.classRoom.section}`
        : '',
      amount: payment.amount,
      paymentMode: payment.method ?? '',
      transactionReference: payment.transactionReference ?? payment.reference ?? '',
      status: payment.status,
    }));
  }

  async pendingFees(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const dateWindow = q.from || q.to ? this.resolveWindow(q) : null;
    const fees = await this.prisma.fee.findMany({
      where: {
        schoolId,
        ...(dateWindow
          ? { dueDate: { gte: dateWindow.from, lte: dateWindow.to } }
          : {}),
      },
      include: {
        student: {
          select: {
            name: true,
            studentProfile: {
              select: {
                admissionNo: true,
                classRoom: { select: { name: true, section: true } },
              },
            },
          },
        },
      },
      orderBy: { dueDate: 'asc' },
    });

    return fees
      .map((fee) => this.feeBalanceRow(fee))
      .filter((row) => row.balance > 0);
  }

  async studentWiseFees(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const dateWindow = q.from || q.to ? this.resolveWindow(q) : null;
    const fees = await this.prisma.fee.findMany({
      where: {
        schoolId,
        ...(dateWindow
          ? { dueDate: { gte: dateWindow.from, lte: dateWindow.to } }
          : {}),
      },
      include: {
        student: {
          select: {
            name: true,
            studentProfile: {
              select: {
                admissionNo: true,
                classRoom: { select: { name: true, section: true } },
              },
            },
          },
        },
      },
      orderBy: [{ student: { name: 'asc' } }, { dueDate: 'asc' }],
    });

    return fees.map((fee) => this.feeBalanceRow(fee));
  }

  private feeBalanceRow(fee: {
    title: string;
    amount: number;
    paidAmount: number;
    dueDate: Date;
    paidAt: Date | null;
    student: {
      name: string;
      studentProfile: {
        admissionNo: string;
        classRoom: { name: string; section: string } | null;
      } | null;
    };
  }) {
    const balance = Math.max(0, fee.amount - fee.paidAmount);
    const status = balance === 0
      ? 'PAID'
      : fee.dueDate < new Date()
        ? 'OVERDUE'
        : fee.paidAmount > 0
          ? 'PARTIAL'
          : 'PENDING';
    const profile = fee.student.studentProfile;
    const classRoom = profile?.classRoom;

    return {
      admissionNo: profile?.admissionNo ?? '',
      student: fee.student.name,
      class: classRoom ? `${classRoom.name}-${classRoom.section}` : '',
      feeTitle: fee.title,
      feeAmount: fee.amount,
      paidAmount: fee.paidAmount,
      balance,
      status,
      dueDate: fee.dueDate.toISOString().split('T')[0],
      paidAt: fee.paidAt?.toISOString().split('T')[0] ?? '',
    };
  }

  async classWiseFee(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId, ...(q.academicYear ? { academicYear: q.academicYear } : {}) },
      include: { students: { where: { status: 'ACTIVE' }, select: { id: true } } },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    const allIds = classes.flatMap((c) => c.students.map((s) => s.id));
    if (allIds.length === 0) {
      return classes.map((c) => ({
        class: `${c.name}-${c.section}`,
        totalStudents: 0, fullyPaid: 0, partiallyPaid: 0, notPaid: 0,
        expected: 0, collected: 0, pending: 0, overdue: 0,
        collectionPercent: 0,
      }));
    }

    const fees = await this.prisma.fee.findMany({
      where: { schoolId, studentId: { in: allIds } },
      select: { studentId: true, amount: true, paidAmount: true, status: true },
    });

    const perStudent: Record<string, {
      expected: number; paid: number; pending: number; overdue: number;
    }> = {};
    for (const f of fees) {
      const s = perStudent[f.studentId] ?? (perStudent[f.studentId] = {
        expected: 0, paid: 0, pending: 0, overdue: 0,
      });
      s.expected += f.amount;
      s.paid += f.paidAmount;
      if (f.status === 'PENDING') s.pending += f.amount - f.paidAmount;
      if (f.status === 'OVERDUE') s.overdue += f.amount - f.paidAmount;
    }

    return classes.map((c) => {
      let fullyPaid = 0, partiallyPaid = 0, notPaid = 0;
      let expected = 0, collected = 0, pending = 0, overdue = 0;
      for (const s of c.students) {
        const p = perStudent[s.id];
        if (!p) continue;
        expected += p.expected;
        collected += p.paid;
        pending += p.pending;
        overdue += p.overdue;
        if (p.paid >= p.expected) fullyPaid++;
        else if (p.paid > 0) partiallyPaid++;
        else notPaid++;
      }
      return {
        class: `${c.name}-${c.section}`,
        totalStudents: c.students.length,
        fullyPaid, partiallyPaid, notPaid,
        expected, collected, pending, overdue,
        collectionPercent: expected > 0 ? Math.round((collected / expected) * 100) : 0,
      };
    });
  }

  async paidStudents(user: JwtUser, q: ReportQueryDto) {
    return this.filterFeeStudents(user, q, 'PAID');
  }

  async partiallyPaidStudents(user: JwtUser, q: ReportQueryDto) {
    return this.filterFeeStudents(user, q, 'PARTIAL');
  }

  async unpaidStudents(user: JwtUser, q: ReportQueryDto) {
    return this.filterFeeStudents(user, q, 'UNPAID');
  }

  private async filterFeeStudents(
    user: JwtUser,
    q: ReportQueryDto,
    kind: 'PAID' | 'PARTIAL' | 'UNPAID',
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const where: any = { schoolId };
    if (q.classRoomId) where.classRoomId = q.classRoomId;

    const students = await this.prisma.studentProfile.findMany({
      where,
      include: {
        user: { select: { name: true } },
        classRoom: { select: { name: true, section: true } },
      },
    });

    const fees = await this.prisma.fee.groupBy({
      by: ['studentId'],
      where: { schoolId, studentId: { in: students.map((s) => s.id) } },
      _sum: { amount: true, paidAmount: true },
    });

    const sumByStudent: Record<string, { expected: number; paid: number }> = {};
    for (const f of fees) {
      sumByStudent[f.studentId] = {
        expected: f._sum.amount ?? 0,
        paid: f._sum.paidAmount ?? 0,
      };
    }

    return students
      .map((s) => {
        const agg = sumByStudent[s.id] ?? { expected: 0, paid: 0 };
        const balance = agg.expected - agg.paid;
        let kindOfStudent: 'PAID' | 'PARTIAL' | 'UNPAID';
        if (agg.expected === 0) kindOfStudent = 'UNPAID';
        else if (agg.paid >= agg.expected) kindOfStudent = 'PAID';
        else if (agg.paid > 0) kindOfStudent = 'PARTIAL';
        else kindOfStudent = 'UNPAID';

        return {
          kind: kindOfStudent,
          admissionNo: s.admissionNo,
          rollNo: s.rollNo ?? '',
          student: s.user.name,
          class: s.classRoom ? `${s.classRoom.name}-${s.classRoom.section}` : '',
          expected: agg.expected,
          paid: agg.paid,
          balance,
        };
      })
      .filter((r) => r.kind === kind);
  }

  async overdueFees(user: JwtUser, q: ReportQueryDto) {
    const outstanding = await this.pendingFees(user, q);
    return outstanding.filter((row) => row.status === 'OVERDUE');
  }

  async advancePayments(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const { from, to } = this.resolveWindow(q);
    const fees = await this.prisma.fee.findMany({
      where: { schoolId, paidAmount: { gt: 0 } },
      include: {
        student: {
          select: {
            name: true,
            studentProfile: {
              select: {
                admissionNo: true,
                classRoom: { select: { name: true, section: true } },
              },
            },
          },
        },
        payments: {
          where: { status: 'SUCCESS' },
          select: { amount: true, method: true, paidAt: true },
          orderBy: { paidAt: 'asc' },
        },
      },
      orderBy: { paidAt: 'desc' },
    });

    const inRange = (date: Date | null) =>
      date != null && date >= from && date <= to;

    return fees.flatMap((fee) => {
      const dueDateStart = new Date(Date.UTC(
        fee.dueDate.getUTCFullYear(),
        fee.dueDate.getUTCMonth(),
        fee.dueDate.getUTCDate(),
      ));
      const advancePayments = fee.payments.filter(
        (payment) =>
          payment.paidAt != null &&
          payment.paidAt < dueDateStart &&
          inRange(payment.paidAt),
      );
      const advanceAmount = advancePayments.reduce(
        (sum, payment) => sum + payment.amount,
        0,
      );
      const excessAmount = Math.max(0, fee.paidAmount - fee.amount);
      const excessDate = fee.paidAt ??
        fee.payments[fee.payments.length - 1]?.paidAt ?? null;
      const excessInRange = excessAmount > 0 && inRange(excessDate);

      if (advanceAmount <= 0 && !excessInRange) return [];

      const profile = fee.student.studentProfile;
      const classRoom = profile?.classRoom;
      const relevantPayments = excessInRange
          ? fee.payments.filter((payment) => inRange(payment.paidAt))
          : advancePayments;
      const paymentModes = [...new Set(
        relevantPayments
          .map((payment) => payment.method)
          .filter((method): method is string => Boolean(method)),
      )].join(', ');
      const reportDate = excessInRange
        ? excessDate
        : advancePayments[advancePayments.length - 1]?.paidAt;

      return [{
        date: reportDate?.toISOString().split('T')[0] ?? '',
        admissionNo: profile?.admissionNo ?? '',
        student: fee.student.name,
        class: classRoom
          ? `${classRoom.name}-${classRoom.section}`
          : '',
        feeTitle: fee.title,
        feeAmount: fee.amount,
        totalPaid: fee.paidAmount,
        advanceAmount,
        excessAmount: excessInRange ? excessAmount : 0,
        paymentMode: paymentModes,
      }];
    });
  }

  async refundReport(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const { from, to } = this.resolveWindow(q);
    const payments = await this.prisma.feePayment.findMany({
      where: {
        schoolId,
        status: 'REFUNDED',
        updatedAt: { gte: from, lte: to },
      },
      include: {
        fee: { select: { title: true } },
        student: {
          select: {
            name: true,
            studentProfile: {
              select: {
                admissionNo: true,
                classRoom: { select: { name: true, section: true } },
              },
            },
          },
        },
      },
      orderBy: { updatedAt: 'desc' },
    });

    return payments.map((payment) => {
      const profile = payment.student.studentProfile;
      const classRoom = profile?.classRoom;
      return {
        refundDate: payment.updatedAt.toISOString().split('T')[0],
        admissionNo: profile?.admissionNo ?? '',
        student: payment.student.name,
        class: classRoom ? `${classRoom.name}-${classRoom.section}` : '',
        feeTitle: payment.fee.title,
        refundedAmount: payment.amount,
        paymentMode: payment.method ?? '',
        receiptNumber: payment.receiptNumber ?? '',
        transactionReference:
          payment.transactionReference ?? payment.reference ?? '',
        refundStatus: payment.status,
      };
    });
  }

  // ═══════════════════════════════════════════════════════
  // ACADEMIC REPORTS
  // ═══════════════════════════════════════════════════════
  async examResults(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const exams = await this.prisma.exam.findMany({
      where: {
        schoolId,
        published: true,
        ...(q.academicYear ? { academicYear: q.academicYear } : {}),
      },
      include: {
        classRoom: { select: { name: true, section: true } },
        marks: {
          include: {
            student: {
              include: { user: { select: { name: true } } },
            },
          },
        },
      },
      orderBy: { startDate: 'desc' },
    });

    return exams.flatMap((e) =>
      e.marks.map((m) => {
        const percent = m.maxMarks > 0
          ? Math.round((m.marksObtained / m.maxMarks) * 100)
          : 0;
        return {
          exam: e.name,
          class: `${e.classRoom.name}-${e.classRoom.section}`,
          admissionNo: m.student.admissionNo,
          student: m.student.user.name,
          subject: m.subject,
          marksObtained: m.marksObtained,
          maxMarks: m.maxMarks,
          percent,
          grade: m.grade ?? '',
          result: percent >= e.passMarks ? 'PASS' : 'FAIL',
        };
      }),
    );
  }

  async classPerformance(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const exams = await this.prisma.exam.findMany({
      where: { schoolId, published: true },
      include: {
        classRoom: { select: { name: true, section: true } },
        marks: true,
      },
    });

    const byClass: Record<string, {
      classLabel: string; total: number; count: number; passed: number;
    }> = {};
    for (const e of exams) {
      const key = e.classRoomId;
      const c = byClass[key] ?? (byClass[key] = {
        classLabel: `${e.classRoom.name}-${e.classRoom.section}`,
        total: 0, count: 0, passed: 0,
      });
      for (const m of e.marks) {
        c.total += m.marksObtained;
        c.count++;
        const pct = m.maxMarks > 0 ? (m.marksObtained / m.maxMarks) * 100 : 0;
        if (pct >= e.passMarks) c.passed++;
      }
    }

    return Object.entries(byClass).map(([id, v]) => ({
      classRoomId: id,
      class: v.classLabel,
      averageMarks: v.count > 0 ? Math.round((v.total / v.count) * 100) / 100 : 0,
      studentMarksCount: v.count,
      passed: v.passed,
      passPercent: v.count > 0 ? Math.round((v.passed / v.count) * 100) : 0,
    }));
  }

  async subjectPerformance(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const rows = await this.prisma.examMark.groupBy({
      by: ['subject'],
      where: { exam: { schoolId, published: true } },
      _avg: { marksObtained: true },
      _count: { id: true },
    });

    return rows.map((r) => ({
      subject: r.subject,
      averageMarks: Math.round((r._avg.marksObtained ?? 0) * 100) / 100,
      marksCount: r._count.id,
    }));
  }

  // ═══════════════════════════════════════════════════════
  // INSTITUTION REPORTS
  // ═══════════════════════════════════════════════════════
  async studentStrength(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId, ...(q.academicYear ? { academicYear: q.academicYear } : {}) },
      include: {
        students: {
          where: { status: 'ACTIVE' },
          select: { gender: true },
        },
      },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });

    return classes.map((c) => ({
      class: `${c.name}-${c.section}`,
      total: c.students.length,
      boys: c.students.filter((s) => s.gender === 'MALE').length,
      girls: c.students.filter((s) => s.gender === 'FEMALE').length,
      other: c.students.filter((s) => s.gender !== 'MALE' && s.gender !== 'FEMALE').length,
    }));
  }

  async genderDistribution(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const [boys, girls, other, total] = await Promise.all([
      this.prisma.studentProfile.count({ where: { schoolId, status: 'ACTIVE', gender: 'MALE' } }),
      this.prisma.studentProfile.count({ where: { schoolId, status: 'ACTIVE', gender: 'FEMALE' } }),
      this.prisma.studentProfile.count({
        where: {
          schoolId, status: 'ACTIVE',
          OR: [{ gender: null }, { gender: { notIn: ['MALE', 'FEMALE'] } }],
        },
      }),
      this.prisma.studentProfile.count({ where: { schoolId, status: 'ACTIVE' } }),
    ]);
    return [{ boys, girls, other, total }];
  }

  async admissionStatistics(user: JwtUser, q: ReportQueryDto) {
    const { schoolId } = this.schoolScope.scope(user);
    const ay = q.academicYear;

    const rows = await this.prisma.admissionApplication.groupBy({
      by: ['status'],
      where: {
        schoolId,
        ...(ay ? { academicYear: ay } : {}),
      },
      _count: { _all: true },
    });

    return rows.map((r) => ({
      status: r.status,
      count: r._count._all,
    }));
  }

  // ═══════════════════════════════════════════════════════
  // DISPATCHER — single entry point from controller
  // ═══════════════════════════════════════════════════════
  async runReport(user: JwtUser, reportKey: string, q: ReportQueryDto) {
    switch (reportKey) {
      case 'daily-attendance': return { title: 'Daily Student Attendance', rows: await this.dailyAttendance(user, q) };
      case 'monthly-attendance': return { title: 'Monthly Student Attendance', rows: await this.monthlyAttendance(user, q) };
      case 'class-attendance': return { title: 'Class-wise Attendance', rows: await this.classWiseAttendance(user, q) };
      case 'teacher-attendance': return { title: 'Teacher Attendance', rows: await this.teacherAttendance(user, q) };
      case 'absentee': return { title: 'Absentee Report', rows: await this.absenteeReport(user, q) };
      case 'late-arrival': return { title: 'Late Arrival Report', rows: await this.lateArrivalReport(user, q) };
      case 'fee-collection': {
        const rows = await this.feeCollection(user, q);
        const totalCollected = rows.reduce((sum, row) => sum + row.amount, 0);
        return {
          title: 'Fee Collection Report',
          summary: {
            'Total Collected (₹)': totalCollected,
            Transactions: rows.length,
          },
          rows,
        };
      }
      case 'pending-fees': return { title: 'Pending Fees Report', rows: await this.pendingFees(user, q) };
      case 'student-wise-fees': return { title: 'Student-wise Fee Report', rows: await this.studentWiseFees(user, q) };
      case 'class-fee': return { title: 'Class-wise Fee Collection', rows: await this.classWiseFee(user, q) };
      case 'paid-students': return { title: 'Paid Students', rows: await this.paidStudents(user, q) };
      case 'partially-paid-students': return { title: 'Partially Paid Students', rows: await this.partiallyPaidStudents(user, q) };
      case 'unpaid-students': return { title: 'Unpaid Students', rows: await this.unpaidStudents(user, q) };
      case 'overdue-fees': return { title: 'Overdue Fees', rows: await this.overdueFees(user, q) };
      case 'advance-payments': return { title: 'Advance Payment Report', rows: await this.advancePayments(user, q) };
      case 'refunds': return { title: 'Refund Report', rows: await this.refundReport(user, q) };
      case 'exam-results': return { title: 'Examination Results', rows: await this.examResults(user, q) };
      case 'class-performance': return { title: 'Class Performance', rows: await this.classPerformance(user, q) };
      case 'subject-performance': return { title: 'Subject Performance', rows: await this.subjectPerformance(user, q) };
      case 'student-strength': return { title: 'Student Strength', rows: await this.studentStrength(user, q) };
      case 'gender-distribution': return { title: 'Gender Distribution', rows: await this.genderDistribution(user, q) };
      case 'admission-statistics': return { title: 'Admission Statistics', rows: await this.admissionStatistics(user, q) };
      default:
        throw new NotFoundException(`Unknown report: ${reportKey}`);
    }
  }
}
