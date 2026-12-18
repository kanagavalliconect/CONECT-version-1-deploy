import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

interface StudentAgg {
  present: number;
  absent: number;
  late: number;
  leave: number;
  recorded: number;
  absentDates: string[];
  leaveDates: string[];
}

@Injectable()
export class AttendanceReportsService {
  constructor(private readonly prisma: PrismaService) {}

  // ── Helpers ──────────────────────────────────────────────

  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN' && override) return override;
    if (!user.collegeId) throw new ForbiddenException('No college context on token');
    if (user.role !== 'SUPER_ADMIN' && override && override !== user.collegeId) {
      throw new ForbiddenException('Cross-college access denied');
    }
    return user.collegeId;
  }

  private parseDateOnly(value: string, label: string): Date {
    const d = new Date(`${value}T00:00:00.000Z`);
    if (isNaN(d.getTime())) {
      throw new BadRequestException(`Invalid ${label}: ${value}`);
    }
    return d;
  }

  private parseRange(from?: string, to?: string): { from: Date; to: Date } {
    const fallbackFrom = new Date();
    fallbackFrom.setUTCDate(1);
    fallbackFrom.setUTCHours(0, 0, 0, 0);
    const fallbackTo = new Date();
    fallbackTo.setUTCHours(0, 0, 0, 0);
    const f = from ? this.parseDateOnly(from, 'from') : fallbackFrom;
    const t = to ? this.parseDateOnly(to, 'to') : fallbackTo;
    if (f > t) throw new BadRequestException('"from" must be before "to"');
    return { from: f, to: t };
  }

  private dateOnly(d: Date): string {
    return d.toISOString().slice(0, 10);
  }

  private weekdays(from: Date, to: Date): number {
    let count = 0;
    const cursor = new Date(
      Date.UTC(from.getUTCFullYear(), from.getUTCMonth(), from.getUTCDate()),
    );
    const end = new Date(
      Date.UTC(to.getUTCFullYear(), to.getUTCMonth(), to.getUTCDate()),
    );
    while (cursor <= end) {
      const day = cursor.getUTCDay();
      if (day !== 0 && day !== 6) count++;
      cursor.setUTCDate(cursor.getUTCDate() + 1);
    }
    return count;
  }

  private weekdaysInMonth(year: number, month: number, from: Date, to: Date) {
    const start = new Date(Date.UTC(year, month, 1));
    const end = new Date(Date.UTC(year, month + 1, 0));
    const lo = start > from ? start : from;
    const hi = end < to ? end : to;
    return lo <= hi ? this.weekdays(lo, hi) : 0;
  }

  private pct(part: number, whole: number): number {
    return whole > 0 ? Math.round((part / whole) * 1000) / 10 : 0;
  }

  private async resolveOffering(
    collegeId: string,
    courseOfferingId?: string,
    semesterId?: string,
  ) {
    if (!courseOfferingId && !semesterId) return null;
    if (!courseOfferingId || !semesterId) {
      throw new BadRequestException(
        'courseOfferingId and semesterId are required together',
      );
    }
    const offering = await this.prisma.courseOffering.findUnique({
      where: { id: courseOfferingId },
    });
    if (!offering || offering.collegeId !== collegeId) {
      throw new NotFoundException('Course offering not found');
    }
    const semester = await this.prisma.semester.findUnique({
      where: { id: semesterId },
    });
    if (!semester || semester.collegeId !== collegeId) {
      throw new NotFoundException('Semester not found');
    }
    if (semester.courseOfferingId !== courseOfferingId) {
      throw new BadRequestException(
        'Semester does not belong to this course offering',
      );
    }
    return { offering, semester };
  }

  private async roster(
    collegeId: string,
    courseOfferingId?: string,
    semesterId?: string,
    departmentId?: string,
  ) {
    if (!courseOfferingId || !semesterId) return [];

    const include = {
      student: {
        select: {
          id: true,
          name: true,
          rollNumber: true,
          studentId: true,
          department: true,
          departmentId: true,
          semester: true,
        },
      },
    };
    const orderBy = { student: { rollNumber: 'asc' as const } };

    const byOffering = await this.prisma.studentEnrollment.findMany({
      where: { collegeId, courseOfferingId, semesterId, isActive: true },
      include,
      orderBy,
    });

    let enrollments = byOffering;
    if (enrollments.length === 0) {
      const offering = await this.prisma.courseOffering.findUnique({
        where: { id: courseOfferingId },
        select: { collegeId: true, courseId: true },
      });
      if (!offering || offering.collegeId !== collegeId) return [];
      enrollments = await this.prisma.studentEnrollment.findMany({
        where: {
          collegeId,
          semesterId,
          courseId: offering.courseId,
          isActive: true,
        },
        include,
        orderBy,
      });
    }

    const rows = enrollments.map((e) => ({
      studentId: e.student.id,
      name: e.student.name,
      rollNumber: e.student.rollNumber,
      studentCode: e.student.studentId,
      department: e.student.department,
      departmentId: e.student.departmentId,
      semester: e.student.semester,
    }));
    return departmentId
      ? rows.filter((r) => r.departmentId === departmentId)
      : rows;
  }

  private async studentIdsInDepartment(collegeId: string, departmentId?: string) {
    if (!departmentId) return null;
    const students = await this.prisma.student.findMany({
      where: { collegeId, departmentId },
      select: { id: true },
    });
    return students.map((s) => s.id);
  }

  private buildAgg(
    records: { studentId: string; status: string; date: Date }[],
  ): Map<string, StudentAgg> {
    const map = new Map<string, StudentAgg>();
    for (const r of records) {
      let a = map.get(r.studentId);
      if (!a) {
        a = {
          present: 0,
          absent: 0,
          late: 0,
          leave: 0,
          recorded: 0,
          absentDates: [],
          leaveDates: [],
        };
        map.set(r.studentId, a);
      }
      a.recorded += 1;
      if (r.status === 'PRESENT') a.present += 1;
      else if (r.status === 'LATE') a.late += 1;
      else if (r.status === 'ABSENT') {
        a.absent += 1;
        a.absentDates.push(this.dateOnly(r.date));
      } else if (r.status === 'LEAVE') {
        a.leave += 1;
        a.leaveDates.push(this.dateOnly(r.date));
      }
    }
    return map;
  }

  private rowFromAgg(
    student: {
      studentId: string;
      name: string;
      rollNumber?: string | null;
      studentCode?: string | null;
      department?: string | null;
      departmentId?: string | null;
    },
    a: StudentAgg,
    workingDays: number,
  ) {
    return {
      studentId: student.studentId,
      name: student.name,
      rollNumber: student.rollNumber ?? null,
      studentCode: student.studentCode ?? null,
      department: student.department ?? null,
      departmentId: student.departmentId ?? null,
      workingDays,
      present: a.present,
      absent: a.absent,
      late: a.late,
      leave: a.leave,
      recordedDays: a.recorded,
      percent: this.pct(a.present + a.late, workingDays),
      absentDates: a.absentDates,
      leaveDates: a.leaveDates,
    };
  }

  private totals(agg: Map<string, StudentAgg>) {
    let present = 0;
    let absent = 0;
    let late = 0;
    let leave = 0;
    for (const a of agg.values()) {
      present += a.present;
      absent += a.absent;
      late += a.late;
      leave += a.leave;
    }
    return { present, absent, late, leave };
  }

  // ── Report endpoints ─────────────────────────────────────

  async summary(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: {
      courseOfferingId?: string;
      semesterId?: string;
      departmentId?: string;
      from?: string;
      to?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const range = this.parseRange(q.from, q.to);
    const workingDays = this.weekdays(range.from, range.to);
    const roster = await this.roster(
      collegeId,
      q.courseOfferingId,
      q.semesterId,
      q.departmentId,
    );
    const scopedIds =
      roster.length > 0 ? roster.map((r) => r.studentId) : null;
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: range.to },
        ...(scopedIds ? { studentId: { in: scopedIds } } : {}),
      },
      select: { studentId: true, status: true, date: true },
    });
    const agg = this.buildAgg(records);
    const studentCount = scopedIds ? roster.length : agg.size;
    const t = this.totals(agg);

    return {
      report: 'summary',
      generatedAt: new Date().toISOString(),
      filters: {
        courseOfferingId: q.courseOfferingId ?? null,
        semesterId: q.semesterId ?? null,
        departmentId: q.departmentId ?? null,
        from: this.dateOnly(range.from),
        to: this.dateOnly(range.to),
      },
      summary: {
        workingDays,
        students: studentCount,
        present: t.present,
        absent: t.absent,
        late: t.late,
        leave: t.leave,
        recordedDays: t.present + t.absent + t.late + t.leave,
        percentage: this.pct(t.present + t.late, studentCount * workingDays),
      },
      rows: [...agg.entries()]
        .map(([studentId, a]) => {
          const s =
            roster.find((r) => r.studentId === studentId) ?? {
              studentId,
              name: studentId,
              rollNumber: null,
              studentCode: null,
              department: null,
              departmentId: null,
            };
          return this.rowFromAgg(s, a, workingDays);
        })
        .sort((a, b) => a.percent - b.percent),
    };
  }

  async daily(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: {
      courseOfferingId?: string;
      semesterId?: string;
      departmentId?: string;
      date?: string;
      from?: string;
      to?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const day = q.date
      ? this.parseDateOnly(q.date, 'date')
      : this.parseRange(q.from, q.to).from;
    const roster = await this.roster(
      collegeId,
      q.courseOfferingId,
      q.semesterId,
      q.departmentId,
    );
    const scopedIds = roster.length > 0 ? roster.map((r) => r.studentId) : null;

    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date: day,
        ...(scopedIds ? { studentId: { in: scopedIds } } : {}),
      },
      select: { studentId: true, status: true, date: true },
    });
    const agg = this.buildAgg(records);
    const t = this.totals(agg);

    let rows: any[];
    if (roster.length > 0) {
      rows = roster.map((s) =>
        this.rowFromAgg(s, agg.get(s.studentId) ?? this.emptyAgg(), 1),
      );
    } else {
      rows = [...agg.entries()]
        .map(([studentId, a]) =>
          this.rowFromAgg(
            {
              studentId,
              name: studentId,
              rollNumber: null,
              studentCode: null,
              department: null,
              departmentId: null,
            },
            a,
            1,
          ),
        )
        .sort((a, b) => a.percent - b.percent);
    }

    const total = roster.length > 0 ? roster.length : agg.size;
    return {
      report: 'daily',
      generatedAt: new Date().toISOString(),
      filters: {
        courseOfferingId: q.courseOfferingId ?? null,
        semesterId: q.semesterId ?? null,
        departmentId: q.departmentId ?? null,
        date: this.dateOnly(day),
        from: null,
        to: null,
      },
      summary: {
        workingDays: 1,
        students: total,
        present: t.present + t.late,
        absent: t.absent,
        late: t.late,
        leave: t.leave,
        unmarked: Math.max(total - records.length, 0),
        percentage: this.pct(t.present + t.late, total),
      },
      rows,
    };
  }

  async monthly(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: {
      courseOfferingId?: string;
      semesterId?: string;
      departmentId?: string;
      from?: string;
      to?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const range = this.parseRange(q.from, q.to);

    // Cap the effective range at today so future working days are not counted.
    // When viewing a completed month (today past month end), effectiveTo == range.to,
    // preserving full-month reporting. For the current month, only elapsed days count.
    const today = new Date();
    today.setUTCHours(0, 0, 0, 0);
    const effectiveTo = range.to > today ? today : range.to;

    const workingDays = this.weekdays(range.from, effectiveTo);
    const roster = await this.roster(
      collegeId,
      q.courseOfferingId,
      q.semesterId,
      q.departmentId,
    );
    const scopedIds =
      roster.length > 0 ? roster.map((r) => r.studentId) : null;
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: effectiveTo },
        ...(scopedIds ? { studentId: { in: scopedIds } } : {}),
      },
      select: { studentId: true, status: true, date: true },
    });
    const agg = this.buildAgg(records);
    const t = this.totals(agg);

    const monthKeys = new Set<string>();
    const cursor = new Date(
      Date.UTC(range.from.getUTCFullYear(), range.from.getUTCMonth(), 1),
    );
    const last = new Date(
      Date.UTC(effectiveTo.getUTCFullYear(), effectiveTo.getUTCMonth(), 1),
    );
    while (cursor <= last) {
      monthKeys.add(
        `${cursor.getUTCFullYear()}-${String(cursor.getUTCMonth() + 1).padStart(2, '0')}`,
      );
      cursor.setUTCMonth(cursor.getUTCMonth() + 1);
    }
    const months = [...monthKeys].sort();

    const byStudentMonth = new Map<
      string,
      Map<string, { present: number; absent: number; late: number; leave: number }>
    >();
    for (const r of records) {
      const key = this.dateOnly(r.date).slice(0, 7);
      let m = byStudentMonth.get(r.studentId);
      if (!m) {
        m = new Map();
        byStudentMonth.set(r.studentId, m);
      }
      let c = m.get(key);
      if (!c) {
        c = { present: 0, absent: 0, late: 0, leave: 0 };
        m.set(key, c);
      }
      if (r.status === 'PRESENT') c.present += 1;
      else if (r.status === 'LATE') c.late += 1;
      else if (r.status === 'ABSENT') c.absent += 1;
      else if (r.status === 'LEAVE') c.leave += 1;
    }

    const studentIds = roster.length > 0 ? roster.map((r) => r.studentId) : [...agg.keys()];
    const rows = studentIds.map((studentId) => {
      const s =
        roster.find((r) => r.studentId === studentId) ?? {
          studentId,
          name: studentId,
          rollNumber: null,
          studentCode: null,
          department: null,
          departmentId: null,
        };
      const a = agg.get(studentId) ?? this.emptyAgg();
      const m = byStudentMonth.get(studentId) ?? new Map();
      const monthRows = months.map((key) => {
        const [year, month] = key.split('-').map(Number);
        const c = m.get(key) ?? { present: 0, absent: 0, late: 0, leave: 0 };
        const wd = this.weekdaysInMonth(
          year,
          month - 1,
          range.from,
          effectiveTo,
        );
        return {
          month: key,
          workingDays: wd,
          present: c.present,
          absent: c.absent,
          late: c.late,
          leave: c.leave,
          percent: this.pct(c.present + c.late, wd),
        };
      });
      return {
        studentId: s.studentId,
        name: s.name,
        rollNumber: s.rollNumber ?? null,
        department: s.department ?? null,
        workingDays,
        present: a.present,
        absent: a.absent,
        late: a.late,
        leave: a.leave,
        recordedDays: a.recorded,
        percent: this.pct(a.present + a.late, workingDays),
        months: monthRows,
      };
    });

    return {
      report: 'monthly',
      generatedAt: new Date().toISOString(),
      filters: {
        courseOfferingId: q.courseOfferingId ?? null,
        semesterId: q.semesterId ?? null,
        departmentId: q.departmentId ?? null,
        from: this.dateOnly(range.from),
        to: this.dateOnly(range.to),
      },
      summary: {
        workingDays,
        students: roster.length > 0 ? roster.length : agg.size,
        present: t.present,
        absent: t.absent,
        late: t.late,
        leave: t.leave,
        recordedDays: t.present + t.absent + t.late + t.leave,
        percentage: this.pct(t.present + t.late, (roster.length > 0 ? roster.length : agg.size) * workingDays),
      },
      rows,
    };
  }

  async studentWise(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: {
      courseOfferingId?: string;
      semesterId?: string;
      departmentId?: string;
      from?: string;
      to?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const range = this.parseRange(q.from, q.to);
    const workingDays = this.weekdays(range.from, range.to);
    const roster = await this.roster(
      collegeId,
      q.courseOfferingId,
      q.semesterId,
      q.departmentId,
    );
    const scopedIds =
      roster.length > 0 ? roster.map((r) => r.studentId) : null;
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: range.to },
        ...(scopedIds ? { studentId: { in: scopedIds } } : {}),
      },
      select: { studentId: true, status: true, date: true },
    });
    const agg = this.buildAgg(records);
    const t = this.totals(agg);

    const studentIds = roster.length > 0 ? roster.map((r) => r.studentId) : [...agg.keys()];
    const rows = studentIds
      .map((studentId) => {
        const s =
          roster.find((r) => r.studentId === studentId) ?? {
            studentId,
            name: studentId,
            rollNumber: null,
            studentCode: null,
            department: null,
            departmentId: null,
          };
        const a = agg.get(studentId) ?? this.emptyAgg();
        return this.rowFromAgg(s, a, workingDays);
      })
      .sort((a, b) => a.percent - b.percent);

    return {
      report: 'studentWise',
      generatedAt: new Date().toISOString(),
      filters: {
        courseOfferingId: q.courseOfferingId ?? null,
        semesterId: q.semesterId ?? null,
        departmentId: q.departmentId ?? null,
        from: this.dateOnly(range.from),
        to: this.dateOnly(range.to),
      },
      summary: {
        workingDays,
        students: roster.length > 0 ? roster.length : agg.size,
        present: t.present,
        absent: t.absent,
        late: t.late,
        leave: t.leave,
        recordedDays: t.present + t.absent + t.late + t.leave,
        percentage: this.pct(t.present + t.late, (roster.length > 0 ? roster.length : agg.size) * workingDays),
      },
      rows,
    };
  }

  async departmentWise(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: { departmentId?: string; from?: string; to?: string },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const range = this.parseRange(q.from, q.to);
    const workingDays = this.weekdays(range.from, range.to);

    const students = await this.prisma.student.findMany({
      where: { collegeId, ...(q.departmentId ? { departmentId: q.departmentId } : {}) },
      select: { id: true, departmentId: true, department: true },
    });
    const studentIds = students.map((s) => s.id);
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: range.to },
        studentId: { in: studentIds },
      },
      select: { studentId: true, status: true, date: true },
    });
    const agg = this.buildAgg(records);
    const t = this.totals(agg);

    const byDept = new Map<
      string,
      { dept: string | null; students: number; present: number; absent: number; late: number; leave: number }
    >();
    for (const s of students) {
      const key = s.departmentId ?? 'UNASSIGNED';
      const cur = byDept.get(key) ?? {
        dept: s.department ?? null,
        students: 0,
        present: 0,
        absent: 0,
        late: 0,
        leave: 0,
      };
      cur.students += 1;
      byDept.set(key, cur);
    }
    for (const [studentId, a] of agg) {
      const s = students.find((x) => x.id === studentId);
      const key = s?.departmentId ?? 'UNASSIGNED';
      const cur = byDept.get(key) ?? {
        dept: s?.department ?? null,
        students: 0,
        present: 0,
        absent: 0,
        late: 0,
        leave: 0,
      };
      cur.present += a.present;
      cur.absent += a.absent;
      cur.late += a.late;
      cur.leave += a.leave;
      byDept.set(key, cur);
    }

    const rows = [...byDept.entries()].map(([key, v]) => ({
      departmentId: key === 'UNASSIGNED' ? null : key,
      department: v.dept ?? 'Unassigned',
      students: v.students,
      workingDays,
      present: v.present,
      absent: v.absent,
      late: v.late,
      leave: v.leave,
      recordedDays: v.present + v.absent + v.late + v.leave,
      percentage: this.pct(v.present + v.late, v.students * workingDays),
    }));

    return {
      report: 'departmentWise',
      generatedAt: new Date().toISOString(),
      filters: {
        departmentId: q.departmentId ?? null,
        from: this.dateOnly(range.from),
        to: this.dateOnly(range.to),
      },
      summary: {
        workingDays,
        students: students.length,
        present: t.present,
        absent: t.absent,
        late: t.late,
        leave: t.leave,
        recordedDays: t.present + t.absent + t.late + t.leave,
        percentage: this.pct(t.present + t.late, students.length * workingDays),
      },
      rows,
    };
  }

  async courseSemesterWise(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: { academicYearId?: string; from?: string; to?: string },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const range = this.parseRange(q.from, q.to);
    const workingDays = this.weekdays(range.from, range.to);

    const enrollments = await this.prisma.studentEnrollment.findMany({
      where: {
        collegeId,
        isActive: true,
        ...(q.academicYearId ? { academicYearId: q.academicYearId } : {}),
      },
      include: {
        student: { select: { id: true } },
        course: { select: { id: true, name: true, code: true } },
        courseOffering: {
          select: {
            id: true,
            course: { select: { id: true, name: true, code: true } },
          },
        },
        semester: {
          select: { id: true, semesterNumber: true, name: true },
        },
        academicYearRef: { select: { id: true, name: true } },
      },
    });

    const studentIds = [...new Set(enrollments.map((e) => e.student.id))];
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: range.to },
        studentId: { in: studentIds },
      },
      select: { studentId: true, status: true, date: true, academicYearId: true },
    });

    const byStudent = new Map<string, (typeof enrollments)[number][]>();
    for (const e of enrollments) {
      const arr = byStudent.get(e.student.id) ?? [];
      arr.push(e);
      byStudent.set(e.student.id, arr);
    }

    const agg = new Map<
      string,
      {
        course: string;
        courseCode: string;
        semesterNumber: number;
        semesterName: string;
        academicYear: string;
        students: Set<string>;
        present: number;
        absent: number;
        late: number;
        leave: number;
      }
    >();

    const keyOf = (e: (typeof enrollments)[number]) =>
      `${e.courseOffering?.id ?? 'none'}|${e.semester?.id ?? ''}|${e.academicYearRef?.id ?? e.academicYear ?? ''}`;

    for (const e of enrollments) {
      if (!e.semester) continue;
      const k = keyOf(e);
      if (!agg.has(k)) {
        agg.set(k, {
          course: e.courseOffering?.course?.name ?? e.course?.name ?? 'Unknown',
          courseCode: e.courseOffering?.course?.code ?? e.course?.code ?? '',
          semesterNumber: e.semester.semesterNumber,
          semesterName: e.semester.name,
          academicYear: e.academicYearRef?.name ?? e.academicYear ?? 'Unknown',
          students: new Set(),
          present: 0,
          absent: 0,
          late: 0,
          leave: 0,
        });
      }
      agg.get(k)!.students.add(e.student.id);
    }

    for (const r of records) {
      const candidates = byStudent.get(r.studentId) ?? [];
      const match =
        candidates.find(
          (e) => e.academicYearId && e.academicYearId === r.academicYearId,
        ) ?? candidates[0];
      if (!match) continue;
      const k = keyOf(match);
      const a = agg.get(k);
      if (!a) continue;
      if (r.status === 'PRESENT') a.present += 1;
      else if (r.status === 'LATE') a.late += 1;
      else if (r.status === 'ABSENT') a.absent += 1;
      else if (r.status === 'LEAVE') a.leave += 1;
    }

    const rows = [...agg.values()].map((v) => ({
      course: v.course,
      courseCode: v.courseCode,
      semesterNumber: v.semesterNumber,
      semesterName: v.semesterName,
      academicYear: v.academicYear,
      students: v.students.size,
      workingDays,
      present: v.present,
      absent: v.absent,
      late: v.late,
      leave: v.leave,
      recordedDays: v.present + v.absent + v.late + v.leave,
      percentage: this.pct(v.present + v.late, v.students.size * workingDays),
    }));

    return {
      report: 'courseSemesterWise',
      generatedAt: new Date().toISOString(),
      filters: {
        academicYearId: q.academicYearId ?? null,
        from: this.dateOnly(range.from),
        to: this.dateOnly(range.to),
      },
      summary: {
        workingDays,
        students: studentIds.length,
        present: [...agg.values()].reduce((s, v) => s + v.present, 0),
        absent: [...agg.values()].reduce((s, v) => s + v.absent, 0),
        late: [...agg.values()].reduce((s, v) => s + v.late, 0),
        leave: [...agg.values()].reduce((s, v) => s + v.leave, 0),
        recordedDays: [...agg.values()].reduce(
          (s, v) => s + v.present + v.absent + v.late + v.leave,
          0,
        ),
        percentage: this.pct(
          [...agg.values()].reduce((s, v) => s + v.present + v.late, 0),
          studentIds.length * workingDays,
        ),
      },
      rows,
    };
  }

  async subjectWise(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: {
      courseOfferingId?: string;
      semesterId?: string;
      departmentId?: string;
      subjectId?: string;
      from?: string;
      to?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const range = this.parseRange(q.from, q.to);
    const roster = await this.roster(
      collegeId,
      q.courseOfferingId,
      q.semesterId,
      q.departmentId,
    );
    const scopedIds =
      roster.length > 0 ? roster.map((r) => r.studentId) : null;

    const records = await this.prisma.periodAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: range.to },
        ...(q.subjectId ? { subjectId: q.subjectId } : {}),
        ...(scopedIds ? { studentId: { in: scopedIds } } : {}),
      },
      select: {
        studentId: true,
        status: true,
        subjectId: true,
        subject: { select: { name: true, code: true } },
      },
    });

    const bySubject = new Map<
      string,
      {
        subjectId: string;
        name: string;
        code: string;
        total: number;
        present: number;
        absent: number;
        late: number;
        leave: number;
        students: Set<string>;
      }
    >();

    for (const r of records) {
      const key = r.subjectId;
      let a = bySubject.get(key);
      if (!a) {
        a = {
          subjectId: key,
          name: r.subject?.name ?? 'Unknown',
          code: r.subject?.code ?? '',
          total: 0,
          present: 0,
          absent: 0,
          late: 0,
          leave: 0,
          students: new Set(),
        };
        bySubject.set(key, a);
      }
      a.total += 1;
      a.students.add(r.studentId);
      if (r.status === 'PRESENT') a.present += 1;
      else if (r.status === 'LATE') a.late += 1;
      else if (r.status === 'ABSENT') a.absent += 1;
      else if (r.status === 'LEAVE') a.leave += 1;
    }

    const rows = [...bySubject.values()].map((v) => ({
      subjectId: v.subjectId,
      name: v.name,
      code: v.code,
      totalPeriods: v.total,
      students: v.students.size,
      present: v.present,
      absent: v.absent,
      late: v.late,
      leave: v.leave,
      marked: v.present + v.absent + v.late + v.leave,
      percentage: this.pct(v.present + v.late, v.total),
    }));

    const t = rows.reduce(
      (acc, r) => {
        acc.present += r.present;
        acc.absent += r.absent;
        acc.late += r.late;
        acc.leave += r.leave;
        acc.total += r.totalPeriods;
        return acc;
      },
      { total: 0, present: 0, absent: 0, late: 0, leave: 0 },
    );

    return {
      report: 'subjectWise',
      generatedAt: new Date().toISOString(),
      filters: {
        courseOfferingId: q.courseOfferingId ?? null,
        semesterId: q.semesterId ?? null,
        departmentId: q.departmentId ?? null,
        subjectId: q.subjectId ?? null,
        from: this.dateOnly(range.from),
        to: this.dateOnly(range.to),
      },
      summary: {
        workingDays: this.weekdays(range.from, range.to),
        students: roster.length > 0 ? roster.length : new Set(records.map((r) => r.studentId)).size,
        totalPeriods: t.total,
        present: t.present,
        absent: t.absent,
        late: t.late,
        leave: t.leave,
        percentage: this.pct(t.present + t.late, t.total),
      },
      rows,
    };
  }

  async shortage(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: {
      courseOfferingId?: string;
      semesterId?: string;
      departmentId?: string;
      from?: string;
      to?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const range = this.parseRange(q.from, q.to);
    const workingDays = this.weekdays(range.from, range.to);
    const settings = await this.prisma.attendanceSetting.findUnique({
      where: { collegeId },
    });
    const min = settings?.minEligibility ?? 75;
    const early = settings?.earlyWarning ?? 80;

    const roster = await this.roster(
      collegeId,
      q.courseOfferingId,
      q.semesterId,
      q.departmentId,
    );
    const scopedIds =
      roster.length > 0 ? roster.map((r) => r.studentId) : null;
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: range.to },
        ...(scopedIds ? { studentId: { in: scopedIds } } : {}),
      },
      select: { studentId: true, status: true, date: true },
    });
    const agg = this.buildAgg(records);
    const t = this.totals(agg);

    const studentIds = roster.length > 0 ? roster.map((r) => r.studentId) : [...agg.keys()];
    const rows = studentIds
      .map((studentId) => {
        const s =
          roster.find((r) => r.studentId === studentId) ?? {
            studentId,
            name: studentId,
            rollNumber: null,
            studentCode: null,
            department: null,
            departmentId: null,
          };
        const a = agg.get(studentId) ?? this.emptyAgg();
        const percent = this.pct(a.present + a.late, workingDays);
        return {
          ...this.rowFromAgg(s, a, workingDays),
          percent,
          level:
            percent < min - 10
              ? 'CRITICAL'
              : percent < min
                ? 'WARNING'
                : 'OK',
        };
      })
      .filter((r) => r.percent < min)
      .sort((a, b) => a.percent - b.percent);

    return {
      report: 'shortage',
      generatedAt: new Date().toISOString(),
      filters: {
        courseOfferingId: q.courseOfferingId ?? null,
        semesterId: q.semesterId ?? null,
        departmentId: q.departmentId ?? null,
        from: this.dateOnly(range.from),
        to: this.dateOnly(range.to),
        minEligibility: min,
        earlyWarning: early,
      },
      summary: {
        workingDays,
        students: roster.length > 0 ? roster.length : agg.size,
        present: t.present,
        absent: t.absent,
        late: t.late,
        leave: t.leave,
        belowThreshold: rows.length,
        critical: rows.filter((r) => r.level === 'CRITICAL').length,
        warning: rows.filter((r) => r.level === 'WARNING').length,
        percentage: this.pct(t.present + t.late, (roster.length > 0 ? roster.length : agg.size) * workingDays),
      },
      rows,
    };
  }

  async absent(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: {
      courseOfferingId?: string;
      semesterId?: string;
      departmentId?: string;
      date?: string;
      from?: string;
      to?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const range = q.date
      ? {
          from: this.parseDateOnly(q.date, 'date'),
          to: this.parseDateOnly(q.date, 'date'),
        }
      : this.parseRange(q.from, q.to);
    const workingDays = this.weekdays(range.from, range.to);
    const roster = await this.roster(
      collegeId,
      q.courseOfferingId,
      q.semesterId,
      q.departmentId,
    );
    const scopedIds =
      roster.length > 0 ? roster.map((r) => r.studentId) : null;
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: range.to },
        ...(scopedIds ? { studentId: { in: scopedIds } } : {}),
      },
      select: { studentId: true, status: true, date: true },
    });
    const agg = this.buildAgg(records);

    const studentIds = roster.length > 0 ? roster.map((r) => r.studentId) : [...agg.keys()];
    const rows = studentIds
      .map((studentId) => {
        const s =
          roster.find((r) => r.studentId === studentId) ?? {
            studentId,
            name: studentId,
            rollNumber: null,
            studentCode: null,
            department: null,
            departmentId: null,
          };
        const a = agg.get(studentId) ?? this.emptyAgg();
        return {
          ...this.rowFromAgg(s, a, workingDays),
          absentDates: a.absentDates,
        };
      })
      .filter((r) => r.absent > 0)
      .sort((a, b) => b.absent - a.absent || a.percent - b.percent);

    return {
      report: 'absent',
      generatedAt: new Date().toISOString(),
      filters: {
        courseOfferingId: q.courseOfferingId ?? null,
        semesterId: q.semesterId ?? null,
        departmentId: q.departmentId ?? null,
        date: q.date ? this.dateOnly(range.from) : null,
        from: q.date ? null : this.dateOnly(range.from),
        to: q.date ? null : this.dateOnly(range.to),
      },
      summary: {
        workingDays,
        students: roster.length > 0 ? roster.length : agg.size,
        present: [...agg.values()].reduce((s, a) => s + a.present, 0),
        absent: [...agg.values()].reduce((s, a) => s + a.absent, 0),
        late: [...agg.values()].reduce((s, a) => s + a.late, 0),
        leave: [...agg.values()].reduce((s, a) => s + a.leave, 0),
        studentsWithAbsence: rows.length,
        percentage: this.pct(
          [...agg.values()].reduce((s, a) => s + a.present + a.late, 0),
          (roster.length > 0 ? roster.length : agg.size) * workingDays,
        ),
      },
      rows,
    };
  }

  async staff(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: { departmentId?: string; from?: string; to?: string },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const range = this.parseRange(q.from, q.to);
    const workingDays = this.weekdays(range.from, range.to);

    const staff = await this.prisma.staff.findMany({
      where: {
        collegeId,
        ...(q.departmentId ? { departmentId: q.departmentId } : {}),
      },
      select: {
        id: true,
        employeeId: true,
        name: true,
        role: true,
        department: true,
        departmentId: true,
      },
      orderBy: { employeeId: 'asc' },
    });

    const records = await this.prisma.staffAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: range.to },
        staffId: { in: staff.map((s) => s.id) },
      },
      select: { staffId: true, status: true, date: true },
    });

    const agg = new Map<
      string,
      { present: number; absent: number; late: number; leave: number; od: number }
    >();
    for (const r of records) {
      let a = agg.get(r.staffId);
      if (!a) {
        a = { present: 0, absent: 0, late: 0, leave: 0, od: 0 };
        agg.set(r.staffId, a);
      }
      if (r.status === 'PRESENT') a.present += 1;
      else if (r.status === 'LATE') a.late += 1;
      else if (r.status === 'ABSENT') a.absent += 1;
      else if (r.status === 'LEAVE') a.leave += 1;
      else if (r.status === 'OD') a.od += 1;
    }

    const rows = staff.map((s) => {
      const a = agg.get(s.id) ?? { present: 0, absent: 0, late: 0, leave: 0, od: 0 };
      return {
        staffId: s.id,
        employeeId: s.employeeId,
        name: s.name,
        role: s.role,
        department: s.department,
        departmentId: s.departmentId,
        workingDays,
        present: a.present,
        absent: a.absent,
        late: a.late,
        leave: a.leave,
        od: a.od,
        recordedDays: a.present + a.absent + a.late + a.leave + a.od,
        percentage: this.pct(a.present + a.late + a.od, workingDays),
      };
    });

    const t = rows.reduce(
      (acc, r) => {
        acc.present += r.present;
        acc.absent += r.absent;
        acc.late += r.late;
        acc.leave += r.leave;
        acc.od += r.od;
        return acc;
      },
      { present: 0, absent: 0, late: 0, leave: 0, od: 0 },
    );

    return {
      report: 'staff',
      generatedAt: new Date().toISOString(),
      filters: {
        departmentId: q.departmentId ?? null,
        from: this.dateOnly(range.from),
        to: this.dateOnly(range.to),
      },
      summary: {
        workingDays,
        students: staff.length,
        present: t.present,
        absent: t.absent,
        late: t.late,
        leave: t.leave,
        od: t.od,
        recordedDays: t.present + t.absent + t.late + t.leave + t.od,
        percentage: this.pct(t.present + t.late + t.od, staff.length * workingDays),
      },
      rows,
    };
  }

  async leaveOd(
    user: JwtUser,
    overrideCollegeId: string | undefined,
    q: {
      courseOfferingId?: string;
      semesterId?: string;
      departmentId?: string;
      from?: string;
      to?: string;
    },
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const range = this.parseRange(q.from, q.to);

    const staffLeaves = await this.prisma.staffLeave.findMany({
      where: {
        collegeId,
        startDate: { lte: range.to },
        endDate: { gte: range.from },
      },
      include: {
        staff: {
          select: {
            id: true,
            employeeId: true,
            name: true,
            role: true,
            department: true,
            departmentId: true,
          },
        },
      },
      orderBy: { startDate: 'asc' },
    });

    const odRecords = await this.prisma.staffAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: range.to },
        status: 'OD',
      },
      include: {
        staff: {
          select: {
            id: true,
            employeeId: true,
            name: true,
            role: true,
            department: true,
            departmentId: true,
          },
        },
      },
      orderBy: { date: 'asc' },
    });

    const roster = await this.roster(
      collegeId,
      q.courseOfferingId,
      q.semesterId,
      q.departmentId,
    );
    const scopedIds =
      roster.length > 0 ? roster.map((r) => r.studentId) : null;
    const studentLeaves = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date: { gte: range.from, lte: range.to },
        status: 'LEAVE',
        ...(scopedIds ? { studentId: { in: scopedIds } } : {}),
      },
      include: {
        student: {
          select: {
            id: true,
            name: true,
            rollNumber: true,
            studentId: true,
            department: true,
            departmentId: true,
          },
        },
      },
      orderBy: { date: 'asc' },
    });

    const rows: any[] = [
      ...staffLeaves.map((l) => ({
        type: 'LEAVE',
        leaveType: l.leaveType,
        status: l.status,
        reason: l.reason,
        startDate: this.dateOnly(l.startDate),
        endDate: this.dateOnly(l.endDate),
        days: l.days,
        staffId: l.staff.id,
        employeeId: l.staff.employeeId,
        name: l.staff.name,
        role: l.staff.role,
        department: l.staff.department,
        departmentId: l.staff.departmentId,
      })),
      ...odRecords.map((r) => ({
        type: 'OD',
        leaveType: 'OD',
        status: r.status,
        reason: null,
        startDate: this.dateOnly(r.date),
        endDate: this.dateOnly(r.date),
        days: 1,
        staffId: r.staff.id,
        employeeId: r.staff.employeeId,
        name: r.staff.name,
        role: r.staff.role,
        department: r.staff.department,
        departmentId: r.staff.departmentId,
      })),
      ...studentLeaves.map((r) => ({
        type: 'STUDENT_LEAVE',
        leaveType: 'LEAVE',
        status: r.status,
        reason: null,
        startDate: this.dateOnly(r.date),
        endDate: this.dateOnly(r.date),
        days: 1,
        studentId: r.student.id,
        rollNumber: r.student.rollNumber,
        studentCode: r.student.studentId,
        name: r.student.name,
        department: r.student.department,
        departmentId: r.student.departmentId,
      })),
    ];

    return {
      report: 'leaveOd',
      generatedAt: new Date().toISOString(),
      filters: {
        courseOfferingId: q.courseOfferingId ?? null,
        semesterId: q.semesterId ?? null,
        departmentId: q.departmentId ?? null,
        from: this.dateOnly(range.from),
        to: this.dateOnly(range.to),
      },
      summary: {
        staffLeaves: staffLeaves.length,
        odRecords: odRecords.length,
        studentLeaves: studentLeaves.length,
        total: rows.length,
      },
      rows,
    };
  }

  private emptyAgg(): StudentAgg {
    return {
      present: 0,
      absent: 0,
      late: 0,
      leave: 0,
      recorded: 0,
      absentDates: [],
      leaveDates: [],
    };
  }
}