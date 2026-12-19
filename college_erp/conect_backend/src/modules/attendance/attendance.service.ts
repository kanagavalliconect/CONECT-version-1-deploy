import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  MarkDailyDto,
  MarkPeriodDto,
  SaveAttendanceSettingsDto,
} from './dto/attendance.dto';

const DEFAULT_SETTINGS = {
  mode: 'DAILY',
  periodsPerDay: 7,
  minEligibility: 75,
  earlyWarning: 80,
  graceMins: 10,
  lateRule: '3 Lates = 1 Period Absent',
  odAsPresent: true,
  autoSmsAbsence: true,
};

@Injectable()
export class AttendanceService {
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
    if (isNaN(d.getTime())) {
      throw new ConflictException(`Invalid date: ${input}`);
    }
    return new Date(
      Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()),
    );
  }

  private dateOnly(d: Date): string {
    return d.toISOString().slice(0, 10);
  }

  private async resolveOfferingSemester(
    collegeId: string,
    courseOfferingId: string,
    semesterId: string,
  ) {
    const offering = await this.prisma.courseOffering.findUnique({
      where: { id: courseOfferingId },
    });
    if (!offering) throw new NotFoundException('Course offering not found');
    if (offering.collegeId !== collegeId) {
      throw new ForbiddenException('Offering not in your college');
    }

    const semester = await this.prisma.semester.findUnique({
      where: { id: semesterId },
    });
    if (!semester) throw new NotFoundException('Semester not found');
    if (semester.collegeId !== collegeId) {
      throw new ForbiddenException('Semester not in your college');
    }
    if (semester.courseOfferingId !== courseOfferingId) {
      throw new ConflictException('Semester does not belong to this offering');
    }
    if (
      offering.academicYearId &&
      semester.academicYearId &&
      semester.academicYearId !== offering.academicYearId
    ) {
      throw new ConflictException(
        'Semester does not belong to the offering academic year',
      );
    }

    // Resolve the academic year that owns this offering (canonical scoping).
    const academicYear = offering.academicYearId
      ? await this.prisma.academicYear.findUnique({
          where: { id: offering.academicYearId },
        })
      : null;
    if (offering.academicYearId && !academicYear) {
      throw new NotFoundException('Academic year for offering not found');
    }
    if (academicYear && academicYear.collegeId !== collegeId) {
      throw new ForbiddenException('Academic year not in your college');
    }

    return { offering, semester, academicYear };
  }

  /**
   * Validate that an attendance date falls inside the academic year window.
   * Prevents attendance from being filed against the wrong academic year.
   */
  private assertDateWithinAcademicYear(
    date: Date,
    academicYear: { name: string; startDate: Date; endDate: Date } | null,
  ) {
    if (!academicYear) return;
    const day = new Date(
      Date.UTC(date.getUTCFullYear(), date.getUTCMonth(), date.getUTCDate()),
    );
    const start = new Date(
      Date.UTC(
        academicYear.startDate.getUTCFullYear(),
        academicYear.startDate.getUTCMonth(),
        academicYear.startDate.getUTCDate(),
      ),
    );
    const end = new Date(
      Date.UTC(
        academicYear.endDate.getUTCFullYear(),
        academicYear.endDate.getUTCMonth(),
        academicYear.endDate.getUTCDate(),
      ),
    );
    if (day < start || day > end) {
      throw new ConflictException(
        `Attendance date ${this.dateOnly(date)} is outside academic year "${academicYear.name}" (${this.dateOnly(start)} – ${this.dateOnly(end)})`,
      );
    }
  }

  private async getRoster(
    collegeId: string,
    courseId: string,
    semesterId: string,
  ) {
    return this.prisma.studentEnrollment.findMany({
      where: { collegeId, courseId, semesterId, isActive: true },
      include: {
        student: {
          select: { id: true, name: true, rollNumber: true, studentId: true },
        },
      },
      orderBy: { student: { rollNumber: 'asc' } },
    });
  }

  private async assertSubjectInSemester(
    collegeId: string,
    courseOfferingId: string,
    semesterId: string,
    subjectId: string,
  ) {
    const cs = await this.prisma.courseSubject.findFirst({
      where: { collegeId, courseOfferingId, semesterId, subjectId },
      select: { id: true },
    });
    if (!cs) {
      throw new ConflictException(
        'Subject is not assigned to this semester. Assign subjects first.',
      );
    }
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
        targetType: 'StudentAttendance',
        targetId,
        metadata: metadata as object,
      },
    });
  }

  // ── Daily attendance ─────────────────────────────────────

  async getDaily(
    user: JwtUser,
    courseOfferingId: string,
    semesterId: string,
    dateStr: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const { offering } = await this.resolveOfferingSemester(
      collegeId,
      courseOfferingId,
      semesterId,
    );
    const date = this.normalizeDate(dateStr);

    const roster = await this.getRoster(
      collegeId,
      offering.courseId,
      semesterId,
    );
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date,
        studentId: { in: roster.map((r) => r.student.id) },
      },
    });
    const byStudent = new Map(records.map((r) => [r.studentId, r]));

    return {
      date: this.dateOnly(date),
      records: roster.map((r) => {
        const a = byStudent.get(r.student.id);
        return {
          studentId: r.student.id,
          name: r.student.name,
          rollNumber: r.student.rollNumber,
          status: a?.status ?? null,
          checkIn: a?.checkIn?.toISOString() ?? null,
          checkOut: a?.checkOut?.toISOString() ?? null,
        };
      }),
    };
  }

  async markDaily(
    user: JwtUser,
    dto: MarkDailyDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const { offering, academicYear } = await this.resolveOfferingSemester(
      collegeId,
      dto.courseOfferingId,
      dto.semesterId,
    );
    const date = this.normalizeDate(dto.date);
    this.assertDateWithinAcademicYear(date, academicYear);

    const roster = await this.getRoster(
      collegeId,
      offering.courseId,
      dto.semesterId,
    );
    const rosterIds = new Set(roster.map((r) => r.student.id));

    for (const rec of dto.records) {
      if (!rosterIds.has(rec.studentId)) {
        throw new ConflictException(
          'One or more students are not enrolled in this class.',
        );
      }
    }

    await this.prisma.$transaction(async (tx) => {
      for (const rec of dto.records) {
        const checkIn = rec.checkIn ? new Date(rec.checkIn) : null;
        const checkOut = rec.checkOut ? new Date(rec.checkOut) : null;
        await tx.studentAttendance.upsert({
          where: {
            collegeId_studentId_date: {
              collegeId,
              studentId: rec.studentId,
              date,
            },
          },
          create: {
            collegeId,
            academicYearId: academicYear?.id ?? null,
            studentId: rec.studentId,
            date,
            status: rec.status,
            checkIn,
            checkOut,
            markedBy: user.id,
          },
          update: {
            academicYearId: academicYear?.id ?? null,
            status: rec.status,
            checkIn,
            checkOut,
            markedBy: user.id,
          },
        });
      }
    });

    await this.audit(user, 'student.attendance_marked', dto.courseOfferingId, {
      collegeId,
      courseOfferingId: dto.courseOfferingId,
      semesterId: dto.semesterId,
      date: this.dateOnly(date),
      marked: dto.records.length,
    });

    return {
      date: this.dateOnly(date),
      marked: dto.records.length,
      message: 'Attendance marked successfully',
    };
  }

  async getStats(
    user: JwtUser,
    courseOfferingId: string,
    semesterId: string,
    dateStr: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const { offering } = await this.resolveOfferingSemester(
      collegeId,
      courseOfferingId,
      semesterId,
    );
    const date = this.normalizeDate(dateStr);

    const roster = await this.getRoster(
      collegeId,
      offering.courseId,
      semesterId,
    );
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date,
        studentId: { in: roster.map((r) => r.student.id) },
      },
      select: { status: true },
    });

    const count = (s: string) => records.filter((r) => r.status === s).length;
    const present = count('PRESENT');
    const late = count('LATE');
    const total = roster.length;
    const percent =
      total > 0 ? Math.round(((present + late) / total) * 1000) / 10 : 0;

    return {
      date: this.dateOnly(date),
      total,
      present,
      absent: count('ABSENT'),
      late,
      leave: count('LEAVE'),
      unmarked: Math.max(total - records.length, 0),
      percent,
    };
  }

  async getOverallStats(
    user: JwtUser,
    dateStr: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const date = this.normalizeDate(dateStr);

    const enrollments = await this.prisma.studentEnrollment.findMany({
      where: { collegeId, isActive: true },
      include: {
        student: {
          select: { id: true, name: true, rollNumber: true, studentId: true },
        },
      },
    });

    const studentIds = [...new Set(enrollments.map((e) => e.student.id))];
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        date,
        studentId: { in: studentIds },
      },
      select: { studentId: true, status: true },
    });

    const count = (s: string) => records.filter((r) => r.status === s).length;
    const present = count('PRESENT');
    const late = count('LATE');
    const total = studentIds.length;
    const percent =
      total > 0 ? Math.round(((present + late) / total) * 1000) / 10 : 0;

    return {
      date: this.dateOnly(date),
      total,
      present,
      absent: count('ABSENT'),
      late,
      leave: count('LEAVE'),
      unmarked: Math.max(total - records.length, 0),
      percent,
    };
  }

  // ── Period attendance ────────────────────────────────────

  async getPeriod(
    user: JwtUser,
    courseOfferingId: string,
    semesterId: string,
    subjectId: string,
    dateStr: string,
    period: number,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const { offering } = await this.resolveOfferingSemester(
      collegeId,
      courseOfferingId,
      semesterId,
    );
    await this.assertSubjectInSemester(
      collegeId,
      courseOfferingId,
      semesterId,
      subjectId,
    );
    const date = this.normalizeDate(dateStr);

    const roster = await this.getRoster(
      collegeId,
      offering.courseId,
      semesterId,
    );
    const records = await this.prisma.periodAttendance.findMany({
      where: {
        collegeId,
        subjectId,
        date,
        period,
        studentId: { in: roster.map((r) => r.student.id) },
      },
    });
    const byStudent = new Map(records.map((r) => [r.studentId, r]));

    return {
      date: this.dateOnly(date),
      subjectId,
      period,
      records: roster.map((r) => {
        const a = byStudent.get(r.student.id);
        return {
          studentId: r.student.id,
          name: r.student.name,
          rollNumber: r.student.rollNumber,
          status: a?.status ?? null,
        };
      }),
    };
  }

  async markPeriod(
    user: JwtUser,
    dto: MarkPeriodDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const { offering, academicYear } = await this.resolveOfferingSemester(
      collegeId,
      dto.courseOfferingId,
      dto.semesterId,
    );
    await this.assertSubjectInSemester(
      collegeId,
      dto.courseOfferingId,
      dto.semesterId,
      dto.subjectId,
    );
    const date = this.normalizeDate(dto.date);
    this.assertDateWithinAcademicYear(date, academicYear);

    const roster = await this.getRoster(
      collegeId,
      offering.courseId,
      dto.semesterId,
    );
    const rosterIds = new Set(roster.map((r) => r.student.id));
    for (const rec of dto.records) {
      if (!rosterIds.has(rec.studentId)) {
        throw new ConflictException(
          'One or more students are not enrolled in this class.',
        );
      }
    }

    await this.prisma.$transaction(async (tx) => {
      for (const rec of dto.records) {
        await tx.periodAttendance.upsert({
          where: {
            collegeId_studentId_subjectId_date_period: {
              collegeId,
              studentId: rec.studentId,
              subjectId: dto.subjectId,
              date,
              period: dto.period,
            },
          },
          create: {
            collegeId,
            academicYearId: academicYear?.id ?? null,
            studentId: rec.studentId,
            subjectId: dto.subjectId,
            date,
            period: dto.period,
            status: rec.status,
            markedBy: user.id,
          },
          update: {
            academicYearId: academicYear?.id ?? null,
            status: rec.status,
            markedBy: user.id,
          },
        });
      }
    });

    await this.audit(
      user,
      'student.period_attendance_marked',
      dto.courseOfferingId,
      {
        collegeId,
        courseOfferingId: dto.courseOfferingId,
        semesterId: dto.semesterId,
        subjectId: dto.subjectId,
        date: this.dateOnly(date),
        period: dto.period,
        marked: dto.records.length,
      },
    );

    return {
      date: this.dateOnly(date),
      period: dto.period,
      subjectId: dto.subjectId,
      marked: dto.records.length,
      message: 'Period attendance marked successfully',
    };
  }

  // ── Student history ──────────────────────────────────────

  async getStudentHistory(
    user: JwtUser,
    studentId: string,
    fromStr?: string,
    toStr?: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const student = await this.prisma.student.findUnique({
      where: { id: studentId },
      select: { id: true, name: true, rollNumber: true, studentId: true },
    });
    if (!student) throw new NotFoundException('Student not found');
    const full = await this.prisma.student.findUnique({
      where: { id: studentId },
      select: { collegeId: true },
    });
    if (!full || full.collegeId !== collegeId) {
      throw new ForbiddenException('Student not in your college');
    }

    const dateFilter: any = {};
    if (fromStr) dateFilter.gte = this.normalizeDate(fromStr);
    if (toStr) dateFilter.lte = this.normalizeDate(toStr);

    const [daily, period] = await Promise.all([
      this.prisma.studentAttendance.findMany({
        where: {
          collegeId,
          studentId,
          ...(fromStr || toStr ? { date: dateFilter } : {}),
        },
        orderBy: { date: 'desc' },
      }),
      this.prisma.periodAttendance.findMany({
        where: {
          collegeId,
          studentId,
          ...(fromStr || toStr ? { date: dateFilter } : {}),
        },
        include: { subject: { select: { name: true, code: true } } },
        orderBy: { date: 'desc' },
      }),
    ]);

    const present = daily.filter(
      (d) => d.status === 'PRESENT' || d.status === 'LATE',
    ).length;
    const percent =
      daily.length > 0 ? Math.round((present / daily.length) * 1000) / 10 : 0;

    return {
      student,
      summary: {
        totalDays: daily.length,
        presentDays: present,
        percent,
      },
      daily: daily.map((d) => ({
        id: d.id,
        date: this.dateOnly(d.date),
        status: d.status,
        checkIn: d.checkIn?.toISOString() ?? null,
        checkOut: d.checkOut?.toISOString() ?? null,
      })),
      period: period.map((p) => ({
        id: p.id,
        date: this.dateOnly(p.date),
        period: p.period,
        subjectId: p.subjectId,
        subjectName: p.subject?.name ?? null,
        subjectCode: p.subject?.code ?? null,
        status: p.status,
      })),
    };
  }

  // ── Shortage alerts ──────────────────────────────────────

  async getShortage(
    user: JwtUser,
    courseOfferingId: string,
    semesterId: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    const { offering } = await this.resolveOfferingSemester(
      collegeId,
      courseOfferingId,
      semesterId,
    );

    const settings = await this.getSettingsFor(collegeId);
    const min = settings.minEligibility;
    const early = settings.earlyWarning;

    const roster = await this.getRoster(
      collegeId,
      offering.courseId,
      semesterId,
    );
    const records = await this.prisma.studentAttendance.findMany({
      where: {
        collegeId,
        studentId: { in: roster.map((r) => r.student.id) },
      },
      select: { studentId: true, status: true },
    });

    const agg = new Map<string, { total: number; present: number }>();
    for (const r of records) {
      const s = agg.get(r.studentId) ?? { total: 0, present: 0 };
      s.total += 1;
      if (r.status === 'PRESENT' || r.status === 'LATE') s.present += 1;
      agg.set(r.studentId, s);
    }

    const students = roster
      .map((r) => {
        const s = agg.get(r.student.id) ?? { total: 0, present: 0 };
        const percent =
          s.total > 0 ? Math.round((s.present / s.total) * 1000) / 10 : 100;
        const level =
          percent < min ? 'CRITICAL' : percent < early ? 'WARNING' : 'OK';
        return {
          studentId: r.student.id,
          name: r.student.name,
          rollNumber: r.student.rollNumber,
          totalDays: s.total,
          presentDays: s.present,
          percent,
          level,
        };
      })
      .filter((s) => s.level !== 'OK')
      .sort((a, b) => a.percent - b.percent);

    return {
      minEligibility: min,
      earlyWarning: early,
      critical: students.filter((s) => s.level === 'CRITICAL').length,
      warning: students.filter((s) => s.level === 'WARNING').length,
      students,
    };
  }

  // ── Settings ─────────────────────────────────────────────

  private async getSettingsFor(collegeId: string) {
    const s = await this.prisma.attendanceSetting.findUnique({
      where: { collegeId },
    });
    if (!s) return DEFAULT_SETTINGS;
    return {
      mode: s.mode,
      periodsPerDay: s.periodsPerDay,
      minEligibility: s.minEligibility,
      earlyWarning: s.earlyWarning,
      graceMins: s.graceMins,
      lateRule: s.lateRule,
      odAsPresent: s.odAsPresent,
      autoSmsAbsence: s.autoSmsAbsence,
    };
  }

  async getSettings(user: JwtUser, overrideCollegeId?: string) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    return this.getSettingsFor(collegeId);
  }

  async saveSettings(
    user: JwtUser,
    dto: SaveAttendanceSettingsDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);

    const data = {
      mode: dto.mode,
      periodsPerDay: dto.periodsPerDay,
      minEligibility: dto.minEligibility,
      earlyWarning: dto.earlyWarning,
      graceMins: dto.graceMins,
      lateRule: dto.lateRule,
      odAsPresent: dto.odAsPresent,
      autoSmsAbsence: dto.autoSmsAbsence,
    };

    const saved = await this.prisma.attendanceSetting.upsert({
      where: { collegeId },
      create: { collegeId, ...data },
      update: data,
    });

    await this.audit(user, 'attendance.settings_saved', collegeId, {
      collegeId,
      mode: saved.mode,
    });

    return { message: 'Attendance settings saved', settings: data };
  }
}
