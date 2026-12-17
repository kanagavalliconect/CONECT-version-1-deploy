import { Injectable } from '@nestjs/common';
import * as bcrypt from 'bcrypt';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

const DAY_SHORT = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

function todayShort(): string {
  // JS getDay(): 0 = Sunday .. 6 = Saturday
  const idx = (new Date().getDay() + 6) % 7; // 0 = Monday .. 6 = Sunday
  return DAY_SHORT[idx];
}

function periodWindow(
  startTime: string,
  periodDuration: number,
  period: number,
) {
  const parts = (startTime || '09:00').split(':');
  const hour = parseInt(parts[0] ?? '9', 10) || 9;
  const minute = parseInt(parts[1] ?? '0', 10) || 0;
  const base = new Date(2020, 0, 1, hour, minute);
  const start = new Date(
    base.getTime() + (period - 1) * periodDuration * 60000,
  );
  const end = new Date(base.getTime() + period * periodDuration * 60000);
  const hhmm = (d: Date) =>
    `${d.getHours().toString().padStart(2, '0')}:${d
      .getMinutes()
      .toString()
      .padStart(2, '0')}`;
  return `${hhmm(start)} – ${hhmm(end)}`;
}

/** Start/end wall-clock times (HH:MM) for a given period index. */
function periodTimes(
  startTime: string,
  periodDuration: number,
  period: number,
): { startTime: string; endTime: string } {
  const parts = (startTime || '09:00').split(':');
  const hour = parseInt(parts[0] ?? '9', 10) || 9;
  const minute = parseInt(parts[1] ?? '0', 10) || 0;
  const base = new Date(2020, 0, 1, hour, minute);
  const start = new Date(
    base.getTime() + (period - 1) * periodDuration * 60000,
  );
  const end = new Date(base.getTime() + period * periodDuration * 60000);
  const hhmm = (d: Date) =>
    `${d.getHours().toString().padStart(2, '0')}:${d
      .getMinutes()
      .toString()
      .padStart(2, '0')}`;
  return { startTime: hhmm(start), endTime: hhmm(end) };
}

/** Normalise the JSON workingDays column into a string array. */
function parseWorkingDays(raw: unknown): string[] {
  if (Array.isArray(raw)) return raw.map((d) => String(d));
  if (typeof raw === 'string') {
    try {
      const parsed = JSON.parse(raw);
      if (Array.isArray(parsed)) return parsed.map((d) => String(d));
    } catch {
      /* ignore */
    }
  }
  return ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];
}

/** Add minutes to an HH:MM wall-clock time, returning HH:MM. */
function endTime(startTime: string, durationMins: number): string {
  const parts = (startTime || '09:00').split(':');
  const h = parseInt(parts[0] ?? '9', 10) || 9;
  const m = parseInt(parts[1] ?? '0', 10) || 0;
  const total = h * 60 + m + (durationMins || 0);
  const hh = Math.floor(total / 60) % 24;
  const mm = total % 60;
  return `${hh.toString().padStart(2, '0')}:${mm.toString().padStart(2, '0')}`;
}

/** Session label from a start time: before noon = FN, otherwise AN. */
function sessionOf(startTime: string): 'FN' | 'AN' {
  const h = parseInt((startTime || '09:00').split(':')[0] ?? '9', 10) || 9;
  return h < 12 ? 'FN' : 'AN';
}

@Injectable()
export class MeService {
  constructor(
    private prisma: PrismaService,
  ) {}

  /**
   * Enabled module keys for the caller's college (core modules always on).
   * Drives panel visibility (e.g. the Chat entry) on the mobile client.
   */
  async modules(user: JwtUser) {
    const mods = await this.prisma.module.findMany({
      select: { key: true, isCore: true },
    });
    let records: { moduleKey: string; enabled: boolean }[] = [];
    if (user.collegeId) {
      records = await this.prisma.collegeModule.findMany({
        where: { collegeId: user.collegeId },
        select: { moduleKey: true, enabled: true },
      });
    }
    const enabledMap = new Map(records.map((r) => [r.moduleKey, r.enabled]));
    const enabled = mods
      .filter((m) => m.isCore || enabledMap.get(m.key) === true)
      .map((m) => m.key);
    return { modules: enabled };
  }

  /**
   * Aggregated self-service dashboard for the logged-in student.
   * Everything is scoped to the student linked to the current user token —
   * a student can never read another student's data.
   */
  async dashboard(user: JwtUser) {
    const student = await this.prisma.student.findFirst({
      where: { userId: user.id },
      include: {
        college: { select: { id: true, name: true, logoUrl: true } },
        enrollments: {
          include: { course: true, semester: true },
          orderBy: { enrollmentDate: 'desc' },
        },
      },
    });

    if (!student) {
      return { isStudent: false as const };
    }

    return {
      isStudent: true as const,
      ...(await this.buildDashboard(student)),
    };
  }

  /** Full daily attendance for the logged-in student (self-scoped). */
  async myAttendance(user: JwtUser) {
    const student = await this.prisma.student.findFirst({
      where: { userId: user.id },
      select: { id: true },
    });
    if (!student) return [];
    const rows = await this.prisma.studentAttendance.findMany({
      where: { studentId: student.id },
      orderBy: { date: 'desc' },
      take: 120,
      select: { id: true, date: true, status: true },
    });
    return rows.map((a) => ({
      id: a.id,
      date: a.date.toISOString(),
      status: a.status,
    }));
  }

  /** Full period-wise attendance for the logged-in student (self-scoped). */
  async myPeriodAttendance(user: JwtUser) {
    const student = await this.prisma.student.findFirst({
      where: { userId: user.id },
      select: { id: true },
    });
    if (!student) return [];
    const rows = await this.prisma.periodAttendance.findMany({
      where: { studentId: student.id },
      orderBy: [{ date: 'desc' }, { period: 'asc' }],
      take: 120,
      select: {
        id: true,
        date: true,
        period: true,
        status: true,
        checkIn: true,
        checkOut: true,
        subject: { select: { name: true, code: true } },
      },
    });
    return rows.map((r) => ({
      id: r.id,
      date: r.date.toISOString(),
      period: r.period,
      status: r.status,
      checkIn: r.checkIn?.toISOString() ?? null,
      checkOut: r.checkOut?.toISOString() ?? null,
      subjectName: r.subject?.name ?? '',
      subjectCode: r.subject?.code ?? '',
    }));
  }

  /** Build the aggregated dashboard payload for a resolved student record. */
  private async buildDashboard(student: any) {
    const [attendanceTotal, attendancePresent, recentAttendances, feeRows, periodRows, attendanceSetting] =
      await Promise.all([
        this.prisma.studentAttendance.count({
          where: { studentId: student.id },
        }),
        this.prisma.studentAttendance.count({
          where: { studentId: student.id, status: 'PRESENT' },
        }),
        this.prisma.studentAttendance.findMany({
          where: { studentId: student.id },
          orderBy: { date: 'desc' },
          take: 10,
          select: { id: true, date: true, status: true },
        }),
        this.prisma.studentFee.findMany({
          where: { studentId: student.id },
          orderBy: { createdAt: 'desc' },
          take: 5,
          select: {
            id: true,
            feeType: true,
            academicYear: true,
            semester: true,
            amount: true,
            paidAmount: true,
            dueDate: true,
            status: true,
          },
        }),
        this.prisma.periodAttendance.findMany({
          where: { studentId: student.id },
          select: {
            subjectId: true,
            status: true,
            subject: { select: { name: true, code: true } },
          },
        }),
        this.prisma.attendanceSetting.findUnique({
          where: { collegeId: student.collegeId },
          select: { minEligibility: true },
        }),
      ]);

    const attendancePercent =
      attendanceTotal > 0
        ? Math.round((attendancePresent / attendanceTotal) * 100)
        : 0;

    // ── Subject-wise attendance (from period attendance) ──
    const subjectMap = new Map<
      string,
      { name: string; code: string; total: number; present: number }
    >();
    for (const r of periodRows) {
      let e = subjectMap.get(r.subjectId);
      if (!e) {
        e = {
          name: r.subject?.name ?? 'Subject',
          code: r.subject?.code ?? '',
          total: 0,
          present: 0,
        };
        subjectMap.set(r.subjectId, e);
      }
      e.total += 1;
      if (r.status === 'PRESENT') e.present += 1;
    }
    const subjectAttendance = [...subjectMap.entries()].map(([id, e]) => ({
      subjectId: id,
      name: e.name,
      code: e.code,
      total: e.total,
      present: e.present,
      percent: e.total > 0 ? Math.round((e.present / e.total) * 100) : 0,
    }));

    const feeAgg = await this.prisma.studentFee.aggregate({
      where: { studentId: student.id },
      _sum: { amount: true, paidAmount: true },
    });
    const totalAmount = feeAgg._sum.amount ?? 0;
    const totalPaid = feeAgg._sum.paidAmount ?? 0;
    const totalDue = Math.max(0, totalAmount - totalPaid);
    const pendingCount = await this.prisma.studentFee.count({
      where: { studentId: student.id, status: 'PENDING' },
    });

    // ── Today's classes (from the active enrollment's timetable) ──
    const activeEnrollment =
      student.enrollments.find((e) => e.isActive && e.semesterId) ??
      student.enrollments.find((e) => e.semesterId) ??
      null;

    let todayClasses: any[] = [];
    const subjects: any[] = [];

    if (activeEnrollment?.semesterId) {
      const semester = activeEnrollment.semester;
      const offeringId = semester?.courseOfferingId ?? null;
      if (offeringId) {
        const config = await this.prisma.timetableConfig.findUnique({
          where: {
            collegeId_courseOfferingId_semesterId: {
              collegeId: student.collegeId,
              courseOfferingId: offeringId,
              semesterId: activeEnrollment.semesterId,
            },
          },
        });

        const entries = await this.prisma.timetableEntry.findMany({
          where: {
            collegeId: student.collegeId,
            courseOfferingId: offeringId,
            semesterId: activeEnrollment.semesterId,
          },
          include: { subject: { select: { name: true, code: true } } },
          orderBy: { period: 'asc' },
        });

        // Distinct subjects for the "My Subjects" section.
        const seen = new Set<string>();
        for (const e of entries) {
          if (seen.has(e.subjectId)) continue;
          seen.add(e.subjectId);
          subjects.push({
            subjectId: e.subjectId,
            name: e.subject?.name ?? 'Subject',
            code: e.subject?.code ?? '',
          });
        }

        // Fallback: if no timetable has been published yet, derive the
        // student's subjects from the curriculum (CourseSubject) assigned to
        // this offering + semester. This ensures subjects are visible even
        // before a timetable exists.
        if (subjects.length === 0) {
          const courseSubjects = await this.prisma.courseSubject.findMany({
            where: {
              collegeId: student.collegeId,
              courseOfferingId: offeringId,
              semesterId: activeEnrollment.semesterId,
            },
            include: { subject: { select: { name: true, code: true } } },
            orderBy: { createdAt: 'asc' },
          });
          for (const cs of courseSubjects) {
            if (seen.has(cs.subjectId)) continue;
            seen.add(cs.subjectId);
            subjects.push({
              subjectId: cs.subjectId,
              name: cs.subject?.name ?? 'Subject',
              code: cs.subject?.code ?? '',
            });
          }
        }

        const today = todayShort();
        const duration = config?.periodDuration ?? 50;
        const startTime = config?.startTime ?? '09:00';
        todayClasses = entries
          .filter((e) => e.dayOfWeek === today)
          .map((e) => ({
            id: e.id,
            period: e.period,
            subjectName: e.subject?.name ?? 'Subject',
            subjectCode: e.subject?.code ?? '',
            room: e.room,
            time: periodWindow(startTime, duration, e.period),
          }));
      }
    }

    return {
      profile: {
        id: student.id,
        studentId: student.studentId,
        admissionNo: student.admissionNo,
        name: student.name,
        email: student.email,
        phone: student.phone,
        photoUrl: student.photoUrl,
        department: student.department,
        course: student.course,
        semester: student.semester,
        rollNumber: student.rollNumber,
        status: student.status,
        academicYear: activeEnrollment?.academicYear ?? null,
        college: student.college
          ? {
              id: student.college.id,
              name: student.college.name,
              logoUrl: student.college.logoUrl,
            }
          : null,
      },
      attendance: {
        total: attendanceTotal,
        present: attendancePresent,
        percent: attendancePercent,
        minPercent: attendanceSetting?.minEligibility ?? null,
        recent: recentAttendances.map((a) => ({
          id: a.id,
          date: a.date.toISOString(),
          status: a.status,
        })),
        subjects: subjectAttendance,
      },
      fees: {
        totalAmount,
        totalPaid,
        totalDue,
        pendingCount,
        recent: feeRows.map((f) => ({
          id: f.id,
          feeType: f.feeType,
          academicYear: f.academicYear,
          semester: f.semester,
          amount: f.amount,
          paidAmount: f.paidAmount,
          dueDate: f.dueDate.toISOString(),
          status: f.status,
        })),
      },
      todayClasses,
      subjects,
    };
  }

  /**
   * Full weekly timetable for the logged-in student (self-scoped).
   * Returns the active enrollment's config + every scheduled period with
   * computed start/end times, faculty name and room. Status (ongoing /
   * upcoming / completed / cancelled) is derived on the client from the
   * actual date/time, so it is not computed here.
   */
  async timetable(user: JwtUser) {
    const student = await this.prisma.student.findFirst({
      where: { userId: user.id },
      include: {
        college: { select: { id: true, name: true, logoUrl: true } },
        enrollments: {
          include: { semester: true },
          orderBy: { enrollmentDate: 'desc' },
        },
      },
    });

    if (!student) {
      return { available: false as const, entries: [] as any[] };
    }

    const active =
      student.enrollments.find((e) => e.isActive && e.semesterId) ??
      student.enrollments.find((e) => e.semesterId) ??
      null;
    const offeringId = active?.semester?.courseOfferingId ?? null;

    const base = {
      available: true as const,
      college: student.college
        ? {
            id: student.college.id,
            name: student.college.name,
            logoUrl: student.college.logoUrl,
          }
        : null,
      academicYear: active?.academicYear ?? null,
      semester: active?.semester?.semesterNumber ?? student.semester ?? null,
      semesterName: active?.semester?.name ?? null,
    };

    if (!offeringId || !active?.semesterId) {
      return { ...base, config: null, entries: [] as any[] };
    }

    const [config, entries] = await Promise.all([
      this.prisma.timetableConfig.findUnique({
        where: {
          collegeId_courseOfferingId_semesterId: {
            collegeId: student.collegeId,
            courseOfferingId: offeringId,
            semesterId: active.semesterId,
          },
        },
      }),
      this.prisma.timetableEntry.findMany({
        where: {
          collegeId: student.collegeId,
          courseOfferingId: offeringId,
          semesterId: active.semesterId,
        },
        include: {
          subject: { select: { name: true, code: true } },
          staff: { select: { name: true } },
        },
        orderBy: { period: 'asc' },
      }),
    ]);

    const duration = config?.periodDuration ?? 50;
    const startTime = config?.startTime ?? '09:00';
    const workingDays = parseWorkingDays(config?.workingDays);

    const mapped = entries.map((e) => {
      const times = periodTimes(startTime, duration, e.period);
      // No cancellation flag exists on the timetable entry today; read it
      // defensively so a future backend field is honoured without guessing.
      const anyEntry = e as any;
      const cancelled =
        anyEntry.status === 'CANCELLED' || anyEntry.isCancelled === true;
      return {
        id: e.id,
        dayOfWeek: e.dayOfWeek,
        period: e.period,
        subjectId: e.subjectId,
        subjectName: e.subject?.name ?? 'Subject',
        subjectCode: e.subject?.code ?? '',
        staffName: e.staff?.name ?? null,
        room: e.room,
        startTime: times.startTime,
        endTime: times.endTime,
        cancelled,
      };
    });

    return {
      ...base,
      config: {
        startTime,
        periodDuration: duration,
        workingDays,
      },
      entries: mapped,
    };
  }

  /** Teachers assigned to the classes the logged-in student is enrolled in,
   *  grouped by department. Self-scoped — a student sees only their own teachers.
   */
  async myTeachers(user: JwtUser) {
    const student = await this.prisma.student.findFirst({
      where: { userId: user.id },
      include: {
        enrollments: {
          include: { semester: true },
          orderBy: { enrollmentDate: 'desc' },
        },
      },
    });
    if (!student) return { teachers: [], departments: [] };

    const active =
      student.enrollments.find((e: any) => e.isActive && e.semesterId) ??
      student.enrollments.find((e: any) => e.semesterId) ??
      null;
    if (!active?.semesterId) return { teachers: [], departments: [] };

    const offeringId = active?.semester?.courseOfferingId ?? null;
    if (!offeringId) return { teachers: [], departments: [] };

    // Find teaching assignments for this offering + semester
    const assignments = await this.prisma.teachingAssignment.findMany({
      where: {
        collegeId: student.collegeId,
        courseOfferingId: offeringId,
        semesterId: active.semesterId,
      },
      select: { staffId: true },
    });
    const staffIds = assignments.map((a) => a.staffId);
    if (!staffIds.length) return { teachers: [], departments: [] };

    const staffs = await this.prisma.staff.findMany({
      where: { id: { in: staffIds }, userId: { not: null } },
      select: {
        id: true,
        name: true,
        department: true,
        departmentRef: { select: { name: true } },
        designation: true,
        employeeId: true,
        profileUrl: true,
        email: true,
        phone: true,
      },
    });

    // Group by department
    const byDept = new Map<string, any[]>();
    for (const s of staffs) {
      const dept = (s.departmentRef as any)?.name || s.department || 'General';
      if (!byDept.has(dept)) byDept.set(dept, []);
      byDept.get(dept)!.push({
        id: s.id,
        employeeId: s.employeeId,
        name: s.name,
        email: s.email,
        phone: s.phone,
        designation: s.designation,
        department: dept,
        photoUrl: s.profileUrl,
      });
    }

    const departments = Array.from(byDept.entries()).map(([dept, teachers]) => ({
      department: dept,
      teachers,
    }));

    return {
      teachers: staffs.map((s) => ({
        id: s.id,
        employeeId: s.employeeId,
        name: s.name,
        email: s.email,
        phone: s.phone,
        designation: s.designation,
        department: (s.departmentRef as any)?.name || s.department || 'General',
        photoUrl: s.profileUrl,
      })),
      departments,
    };
  }

  /** Resolve the student record + active semester for the current user. */
  private async resolveStudent(user: JwtUser) {
    const student = await this.prisma.student.findFirst({
      where: { userId: user.id },
      include: {
        enrollments: {
          include: { semester: true },
          orderBy: { enrollmentDate: 'desc' },
        },
      },
    });
    if (!student) return null;
    const active =
      student.enrollments.find((e) => e.isActive && e.semesterId) ??
      student.enrollments.find((e) => e.semesterId) ??
      null;
    return { student, semesterId: active?.semesterId ?? null };
  }

  /** Exams for the student's current semester (self-scoped). */
  async exams(user: JwtUser) {
    const ctx = await this.resolveStudent(user);
    if (!ctx) return [];
    const where: any = {
      collegeId: ctx.student.collegeId,
      status: 'PUBLISHED' as any,
    };
    if (ctx.semesterId) {
      where.semesterId = ctx.semesterId;
    } else {
      // No enrollment yet — nothing to show.
      return [];
    }
    const rows = await this.prisma.exam.findMany({
      where,
      include: { papers: { orderBy: { examDate: 'asc' } } },
      orderBy: { createdAt: 'desc' },
    });
    const active =
      ctx.student.enrollments.find((e) => e.isActive && e.semesterId) ??
      ctx.student.enrollments.find((e) => e.semesterId) ??
      null;
    const academicYear = active?.academicYear ?? null;
    const semester =
      active?.semester?.semesterNumber ?? ctx.student.semester ?? null;
    const out: any[] = [];
    for (const e of rows) {
      for (const p of e.papers) {
        out.push({
          id: p.id,
          examId: e.id,
          name: e.name,
          type: e.type,
          subjectName: p.subjectName,
          subjectCode: p.subjectCode,
          examDate: p.examDate.toISOString(),
          startTime: p.startTime,
          endTime: endTime(p.startTime, p.durationMins),
          durationMins: p.durationMins,
          session: sessionOf(p.startTime),
          totalMarks: p.totalMarks,
          room: p.room,
          status: e.status,
          resultStatus: e.resultStatus,
          academicYear,
          semester,
        });
      }
    }
    return out;
  }

  /** Published results for the student (self-scoped). */
  async results(user: JwtUser) {
    const ctx = await this.resolveStudent(user);
    if (!ctx) return [];
    const marks = await this.prisma.examMark.findMany({
      where: { studentId: ctx.student.id },
      include: { examPaper: { include: { exam: true } } },
      orderBy: { createdAt: 'desc' },
    });

    return marks
      .filter((m) => m.examPaper.exam.resultStatus === ('PUBLISHED' as any))
      .map((m) => {
        const p = m.examPaper;
        const e = p.exam;
        const internal = m.internalMarks ?? null;
        const practical = m.practicalMarks ?? null;
        const external = Math.max(
          0,
          m.marksObtained - (internal ?? 0) - (practical ?? 0),
        );
        return {
          id: m.id,
          examId: e.id,
          examName: e.name,
          type: e.type,
          subjectName: p.subjectName,
          subjectCode: p.subjectCode,
          examDate: p.examDate.toISOString(),
          internalMarks: internal,
          practicalMarks: practical,
          externalMarks: external,
          marksObtained: m.marksObtained,
          totalMarks: p.totalMarks,
          passingMarks: p.passingMarks,
          grade: m.grade,
          passed: m.passed,
        };
      });
  }

  // ════════════════════════════════════════════════════════════
  // PARENT (read-only, child-scoped via User.parentOf)
  // ════════════════════════════════════════════════════════════

  /** Resolve ALL children linked to a parent user (ParentChild links + legacy parentOf). */
  private async parentChildren(user: JwtUser) {
    const me = await this.prisma.user.findUnique({
      where: { id: user.id },
      select: { parentOf: true },
    });
    const include = {
      college: { select: { id: true, name: true, logoUrl: true } },
      enrollments: {
        include: { course: true, semester: true },
        orderBy: { enrollmentDate: 'desc' as const },
      },
    };
    const links = await this.prisma.parentChild.findMany({
      where: { parentUserId: user.id },
      include: { student: { include } },
      orderBy: { createdAt: 'asc' },
    });
    const list: { student: any; relation: string | null }[] = links.map((l) => ({
      student: l.student,
      relation: l.relation ?? null,
    }));
    // Legacy single-child link (User.parentOf) — ensure it is present and primary.
    if (me?.parentOf) {
      const idx = list.findIndex((x) => x.student.id === me.parentOf);
      if (idx === -1) {
        const s = await this.prisma.student.findFirst({
          where: { id: me.parentOf },
          include,
        });
        if (s) list.unshift({ student: s, relation: null });
      } else if (idx > 0) {
        const [primary] = list.splice(idx, 1);
        list.unshift(primary);
      }
    }
    return list;
  }

  /** Resolve the child student for a parent (childId optional → primary child). */
  private async parentStudent(user: JwtUser, childId?: string) {
    const list = await this.parentChildren(user);
    if (!list.length) return null;
    if (childId) return list.find((x) => x.student.id === childId)?.student ?? null;
    return list[0].student;
  }

  private activeSemesterId(student: any): string | null {
    const active =
      student.enrollments?.find((e: any) => e.isActive && e.semesterId) ??
      student.enrollments?.find((e: any) => e.semesterId) ??
      null;
    return active?.semesterId ?? null;
  }

  async parentDashboard(user: JwtUser) {
    const children = await this.parentChildren(user);
    if (!children.length) {
      return { isParent: true as const, hasChild: false as const, children: [] };
    }
    const summaries = await Promise.all(
      children.map(async (c) => {
        const d: any = await this.buildDashboard(c.student);
        return {
          id: c.student.id,
          name: c.student.name,
          relation: c.relation,
          photoUrl: c.student.photoUrl ?? null,
          collegeName: c.student.college?.name ?? '',
          attendancePercent: d.attendance?.percent ?? 0,
          totalDue: d.fees?.totalDue ?? 0,
        };
      }),
    );
    const primary = children[0].student;
    return {
      isParent: true as const,
      hasChild: true as const,
      children: summaries,
      ...(await this.buildDashboard(primary)),
    };
  }

  /** Link a student to a parent account (authenticates parent via email/password). */
  async linkChild(
    studentId: string,
    parentEmail: string,
    parentPassword: string,
    relation?: string,
    collegeId?: string,
  ) {
    const cid = collegeId;

    try {
      // Verify the student exists in this college
      const student = await this.prisma.student.findFirst({
        where: { id: studentId, ...(cid ? { collegeId: cid } : {}) },
      });
      if (!student) {
        throw new Error('Student not found in this college');
      }

      // Authenticate the parent by email/password
      const normalizedEmail = parentEmail.trim().toLowerCase();
      const parentUser = await this.prisma.user.findUnique({
        where: { email: normalizedEmail },
      });
      if (!parentUser) {
        throw new Error('Parent account not found');
      }
      if (!parentUser.password) {
        throw new Error('Parent account has no password set');
      }
      if (parentUser.isActive === false) {
        throw new Error('Parent account is disabled');
      }

      const valid = await bcrypt.compare(parentPassword, parentUser.password);
      if (!valid) {
        throw new Error('Invalid parent password');
      }

      // Check if this exact parent-student link already existed before upsert
      const existingLink = await this.prisma.parentChild.findUnique({
        where: { parentUserId_studentId: { parentUserId: parentUser.id, studentId } },
      });

      // Create or update the parent-child link (collegeId required by DB constraint)
      const linkId = `pc_${Date.now()}`;
      await this.prisma.$executeRawUnsafe(
        `INSERT INTO "ParentChild" (id, "parentUserId", "studentId", "relation", "collegeId", "createdAt")
         VALUES ($1, $2, $3, $4, $5, NOW())
         ON CONFLICT ("parentUserId", "studentId")
         DO UPDATE SET "relation" = $4, "collegeId" = $5
         RETURNING id, "parentUserId", "studentId", "relation", "collegeId", "createdAt"`,
        linkId,
        parentUser.id,
        studentId,
        relation ?? null,
        student.collegeId,
      );

      // Check if this parent is linked to OTHER students (besides this one)
      const otherLinks = await this.prisma.parentChild.findMany({
        where: { parentUserId: parentUser.id, studentId: { not: studentId } },
        include: { student: { select: { id: true, studentId: true, name: true } } },
      });

      return {
        id: linkId,
        studentId,
        parentUserId: parentUser.id,
        relation,
        collegeId: student.collegeId,
        parentName: parentUser.name,
        parentEmail: parentUser.email,
        wasAlreadyLinked: !!existingLink,
        isLinkedToOtherStudents: otherLinks.length > 0,
        otherStudents: otherLinks.map((l) => ({
          studentId: l.student.id,
          rollNumber: l.student.studentId,
          name: l.student.name,
        })),
      };
    } catch (e: any) {
      // Re-throw known errors with clear messages
      if (e instanceof Error && e.message) {
        throw new Error(e.message);
      }
      throw new Error('Failed to link parent to student');
    }
  }

  async parentExams(user: JwtUser, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student) return [];
    const semesterId = this.activeSemesterId(student);
    if (!semesterId) return [];
    const rows = await this.prisma.exam.findMany({
      where: {
        collegeId: student.collegeId,
        status: 'PUBLISHED' as any,
        semesterId,
      },
      include: { papers: { orderBy: { examDate: 'asc' } } },
      orderBy: { createdAt: 'desc' },
    });
    const out: any[] = [];
    for (const e of rows) {
      for (const p of e.papers) {
        out.push({
          id: p.id,
          examId: e.id,
          name: e.name,
          type: e.type,
          subjectName: p.subjectName,
          subjectCode: p.subjectCode,
          examDate: p.examDate.toISOString(),
          startTime: p.startTime,
          durationMins: p.durationMins,
          totalMarks: p.totalMarks,
          room: p.room,
          status: e.status,
          resultStatus: e.resultStatus,
        });
      }
    }
    return out;
  }

  async parentResults(user: JwtUser, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student) return [];
    const marks = await this.prisma.examMark.findMany({
      where: { studentId: student.id },
      include: { examPaper: { include: { exam: true } } },
      orderBy: { createdAt: 'desc' },
    });
    return marks
      .filter((m) => m.examPaper.exam.resultStatus === ('PUBLISHED' as any))
      .map((m) => {
        const p = m.examPaper;
        const e = p.exam;
        return {
          id: m.id,
          examId: e.id,
          examName: e.name,
          type: e.type,
          subjectName: p.subjectName,
          subjectCode: p.subjectCode,
          examDate: p.examDate.toISOString(),
          marksObtained: m.marksObtained,
          totalMarks: p.totalMarks,
          passingMarks: p.passingMarks,
          grade: m.grade,
          passed: m.passed,
        };
      });
  }

  async parentHomework(user: JwtUser, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student) return [];
    const active =
      student.enrollments.find((e: any) => e.isActive && e.semesterId) ??
      student.enrollments.find((e: any) => e.semesterId) ??
      null;
    const offeringId = active?.semester?.courseOfferingId ?? null;
    if (!offeringId || !active?.semesterId) return [];
    const rows = await this.prisma.homework.findMany({
      where: {
        collegeId: student.collegeId,
        courseOfferingId: offeringId,
        semesterId: active.semesterId,
        status: 'PUBLISHED' as any,
      },
      include: {
        submissions: { where: { studentId: student.id } },
      },
      orderBy: { dueDate: 'desc' },
    });

    // Homework has subjectId (no relation) — resolve names in one query.
    const subjectIds = Array.from(new Set(rows.map((h) => h.subjectId)));
    const subjects = subjectIds.length
      ? await this.prisma.subject.findMany({
          where: { id: { in: subjectIds } },
          select: { id: true, name: true, code: true },
        })
      : [];
    const subjectMap = new Map(subjects.map((s) => [s.id, s]));

    return rows.map((h) => {
      const sub = h.submissions[0] ?? null;
      const subject = subjectMap.get(h.subjectId);
      return {
        id: h.id,
        title: h.title,
        description: h.description,
        subjectName: subject?.name ?? '',
        subjectCode: subject?.code ?? '',
        assignedAt: h.assignedAt.toISOString(),
        dueDate: h.dueDate.toISOString(),
        status: h.status,
        submission: sub
          ? {
              id: sub.id,
              status: sub.status,
              grade: sub.grade,
              feedback: sub.feedback,
              submittedAt: sub.submittedAt.toISOString(),
            }
          : null,
      };
    });
  }

  async parentAttendance(user: JwtUser, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student) return [];
    const rows = await this.prisma.studentAttendance.findMany({
      where: { studentId: student.id },
      orderBy: { date: 'desc' },
      take: 60,
      select: { id: true, date: true, status: true },
    });
    return rows.map((a) => ({
      id: a.id,
      date: a.date.toISOString(),
      status: a.status,
    }));
  }

  async parentPeriodAttendance(user: JwtUser, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student) return [];
    const rows = await this.prisma.periodAttendance.findMany({
      where: { studentId: student.id },
      orderBy: [{ date: 'desc' }, { period: 'asc' }],
      take: 120,
      select: {
        id: true,
        date: true,
        period: true,
        status: true,
        checkIn: true,
        checkOut: true,
        subject: { select: { name: true, code: true } },
      },
    });
    return rows.map((r) => ({
      id: r.id,
      date: r.date.toISOString(),
      period: r.period,
      status: r.status,
      checkIn: r.checkIn?.toISOString() ?? null,
      checkOut: r.checkOut?.toISOString() ?? null,
      subjectName: r.subject?.name ?? '',
      subjectCode: r.subject?.code ?? '',
    }));
  }

  async parentFees(user: JwtUser, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student) return [];
    const rows = await this.prisma.studentFee.findMany({
      where: { studentId: student.id },
      orderBy: { createdAt: 'desc' },
      select: {
        id: true,
        feeType: true,
        academicYear: true,
        semester: true,
        amount: true,
        paidAmount: true,
        dueDate: true,
        status: true,
      },
    });
    return rows.map((f) => ({
      id: f.id,
      feeType: f.feeType,
      academicYear: f.academicYear,
      semester: f.semester,
      amount: f.amount,
      paidAmount: f.paidAmount,
      dueDate: f.dueDate.toISOString(),
      status: f.status,
    }));
  }

  async parentSubjects(user: JwtUser, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student) return [];
    const data: any = await this.buildDashboard(student);
    return data.subjects ?? [];
  }

  async parentNotifications(user: JwtUser, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student?.userId) return [];
    const rows = await this.prisma.notification.findMany({
      where: { userId: student.userId },
      orderBy: { createdAt: 'desc' },
      take: 50,
      select: {
        id: true,
        title: true,
        message: true,
        category: true,
        isRead: true,
        createdAt: true,
      },
    });
    return rows.map((n) => ({
      id: n.id,
      title: n.title,
      message: n.message,
      category: n.category,
      isRead: n.isRead,
      createdAt: n.createdAt.toISOString(),
    }));
  }

  async parentUnreadCount(user: JwtUser, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student?.userId) return 0;
    return this.prisma.notification.count({
      where: { userId: student.userId, isRead: false },
    });
  }

  async parentMarkRead(user: JwtUser, id: string, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student?.userId) return { ok: false };
    const notif = await this.prisma.notification.findFirst({
      where: { id, userId: student.userId },
      select: { id: true },
    });
    if (!notif) return { ok: false };
    await this.prisma.notification.update({
      where: { id },
      data: { isRead: true, readAt: new Date() },
    });
    return { ok: true };
  }

  async parentMarkAllRead(user: JwtUser, childId?: string) {
    const student = await this.parentStudent(user, childId);
    if (!student?.userId) return { ok: false };
    await this.prisma.notification.updateMany({
      where: { userId: student.userId, isRead: false },
      data: { isRead: true, readAt: new Date() },
    });
    return { ok: true };
  }

  // ════════════════════════════════════════════════════════════
  // PUBLIC (not linked to any college — warnings/notifications)
  // ════════════════════════════════════════════════════════════

  async publicNotifications(user: JwtUser) {
    const rows = await this.prisma.notification.findMany({
      where: { userId: user.id },
      orderBy: { createdAt: 'desc' },
      take: 100,
      select: {
        id: true,
        title: true,
        message: true,
        category: true,
        isRead: true,
        readAt: true,
        createdAt: true,
      },
    });
    return rows;
  }

  async publicUnreadCount(user: JwtUser) {
    return this.prisma.notification.count({
      where: { userId: user.id, isRead: false },
    });
  }

  async publicMarkRead(user: JwtUser, id: string) {
    await this.prisma.notification.updateMany({
      where: { id, userId: user.id },
      data: { isRead: true, readAt: new Date() },
    });
    return { ok: true };
  }

  async publicMarkAllRead(user: JwtUser) {
    await this.prisma.notification.updateMany({
      where: { userId: user.id, isRead: false },
      data: { isRead: true, readAt: new Date() },
    });
    return { ok: true };
  }
}
