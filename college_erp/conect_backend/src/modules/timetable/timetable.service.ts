import {
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  SaveTimetableConfigDto,
  SaveTimetableDto,
  TimetableEntryDto,
} from './dto/timetable.dto';

const DEFAULT_WORKING_DAYS = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri'];

@Injectable()
export class TimetableService {
  constructor(private readonly prisma: PrismaService) {}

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

  private async validateOfferingSemester(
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
  }

  // ── Config ───────────────────────────────────────────────

  async getConfig(
    user: JwtUser,
    courseOfferingId: string,
    semesterId: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    await this.validateOfferingSemester(
      collegeId,
      courseOfferingId,
      semesterId,
    );

    const config = await this.prisma.timetableConfig.findUnique({
      where: {
        collegeId_courseOfferingId_semesterId: {
          collegeId,
          courseOfferingId,
          semesterId,
        },
      },
    });

    if (!config) {
      return {
        courseOfferingId,
        semesterId,
        periodsPerDay: 7,
        periodDuration: 50,
        startTime: '09:00',
        showBreaks: true,
        workingDays: DEFAULT_WORKING_DAYS,
        isDefault: true,
      };
    }

    return {
      courseOfferingId: config.courseOfferingId,
      semesterId: config.semesterId,
      periodsPerDay: config.periodsPerDay,
      periodDuration: config.periodDuration,
      startTime: config.startTime,
      showBreaks: config.showBreaks,
      workingDays: (config.workingDays as string[]) ?? DEFAULT_WORKING_DAYS,
      isDefault: false,
    };
  }

  async saveConfig(
    user: JwtUser,
    dto: SaveTimetableConfigDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    await this.validateOfferingSemester(
      collegeId,
      dto.courseOfferingId,
      dto.semesterId,
    );

    const data = {
      periodsPerDay: dto.periodsPerDay,
      periodDuration: dto.periodDuration,
      startTime: dto.startTime,
      showBreaks: dto.showBreaks,
      workingDays: dto.workingDays,
    };

    const config = await this.prisma.timetableConfig.upsert({
      where: {
        collegeId_courseOfferingId_semesterId: {
          collegeId,
          courseOfferingId: dto.courseOfferingId,
          semesterId: dto.semesterId,
        },
      },
      create: {
        collegeId,
        courseOfferingId: dto.courseOfferingId,
        semesterId: dto.semesterId,
        ...data,
      },
      update: data,
    });

    return {
      id: config.id,
      courseOfferingId: config.courseOfferingId,
      semesterId: config.semesterId,
      message: 'Timetable config saved',
    };
  }

  // ── Subjects + teachers (palette source) ─────────────────

  async getSubjects(
    user: JwtUser,
    courseOfferingId: string,
    semesterId: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    await this.validateOfferingSemester(
      collegeId,
      courseOfferingId,
      semesterId,
    );

    const [courseSubjects, assignments] = await Promise.all([
      this.prisma.courseSubject.findMany({
        where: { collegeId, courseOfferingId, semesterId },
        include: { subject: { select: { id: true, name: true, code: true } } },
        orderBy: { subject: { code: 'asc' } },
      }),
      this.prisma.teachingAssignment.findMany({
        where: { collegeId, courseOfferingId, semesterId },
        include: {
          staff: { select: { id: true, name: true, employeeId: true } },
        },
      }),
    ]);

    const staffBySubject = <Map<string, (typeof assignments)[number]>>new Map();
    for (const a of assignments) {
      if (!staffBySubject.has(a.subjectId)) staffBySubject.set(a.subjectId, a);
    }

    return courseSubjects.map((cs) => {
      const a = staffBySubject.get(cs.subjectId);
      return {
        subjectId: cs.subjectId,
        name: cs.subject.name,
        code: cs.subject.code,
        staffId: a?.staffId ?? null,
        staffName: a?.staff.name ?? null,
        employeeId: a?.staff.employeeId ?? null,
        hasTeacher: !!a,
      };
    });
  }

  // ── Timetable entries (load) ─────────────────────────────

  async getTimetable(
    user: JwtUser,
    courseOfferingId: string,
    semesterId: string,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    await this.validateOfferingSemester(
      collegeId,
      courseOfferingId,
      semesterId,
    );

    const entries = await this.prisma.timetableEntry.findMany({
      where: { collegeId, courseOfferingId, semesterId },
      include: {
        subject: { select: { id: true, name: true, code: true } },
        staff: { select: { id: true, name: true } },
      },
      orderBy: [{ dayOfWeek: 'asc' }, { period: 'asc' }],
    });

    return entries.map((e) => ({
      id: e.id,
      dayOfWeek: e.dayOfWeek,
      period: e.period,
      subjectId: e.subjectId,
      subjectName: e.subject.name,
      subjectCode: e.subject.code,
      staffId: e.staffId,
      staffName: e.staff?.name ?? null,
      room: e.room,
    }));
  }

  // ── Timetable entries (save) ─────────────────────────────

  async saveTimetable(
    user: JwtUser,
    dto: SaveTimetableDto,
    overrideCollegeId?: string,
  ) {
    const collegeId = this.resolveCollege(user, overrideCollegeId);
    await this.validateOfferingSemester(
      collegeId,
      dto.courseOfferingId,
      dto.semesterId,
    );

    // 1. No two entries in the same day+period.
    const slotKeys = new Set<string>();
    for (const e of dto.entries) {
      const key = `${e.dayOfWeek}|${e.period}`;
      if (slotKeys.has(key)) {
        throw new ConflictException(
          `Duplicate slot: ${e.dayOfWeek} period ${e.period}`,
        );
      }
      slotKeys.add(key);
    }

    // 2. Validate subjects belong to this offering+semester.
    const validSubjects = await this.prisma.courseSubject.findMany({
      where: {
        collegeId,
        courseOfferingId: dto.courseOfferingId,
        semesterId: dto.semesterId,
      },
      select: { subjectId: true },
    });
    const validSubjectIds = new Set(validSubjects.map((s) => s.subjectId));
    for (const e of dto.entries) {
      if (!validSubjectIds.has(e.subjectId)) {
        throw new ConflictException(
          'A subject in the timetable is not assigned to this semester. Assign subjects first.',
        );
      }
    }

    // 3. Teacher clash across OTHER offerings in the same college.
    //    Load all existing entries for the college (excluding the one we replace).
    const clashEntries = await this.prisma.timetableEntry.findMany({
      where: {
        collegeId,
        NOT: {
          courseOfferingId: dto.courseOfferingId,
          semesterId: dto.semesterId,
        },
        staffId: { not: null },
      },
      select: { staffId: true, dayOfWeek: true, period: true },
    });
    const teacherSlots = new Set<string>();
    for (const ce of clashEntries) {
      if (ce.staffId)
        teacherSlots.add(`${ce.staffId}|${ce.dayOfWeek}|${ce.period}`);
    }
    for (const e of dto.entries) {
      if (!e.staffId) continue;
      const key = `${e.staffId}|${e.dayOfWeek}|${e.period}`;
      if (teacherSlots.has(key)) {
        throw new ConflictException(
          `Teacher clash: a teacher is already scheduled at ${e.dayOfWeek} period ${e.period} in another class.`,
        );
      }
    }

    // 4. Replace all entries for this offering+semester.
    await this.prisma.$transaction(async (tx) => {
      await tx.timetableEntry.deleteMany({
        where: {
          collegeId,
          courseOfferingId: dto.courseOfferingId,
          semesterId: dto.semesterId,
        },
      });
      if (dto.entries.length > 0) {
        await tx.timetableEntry.createMany({
          data: dto.entries.map((e: TimetableEntryDto) => ({
            collegeId,
            courseOfferingId: dto.courseOfferingId,
            semesterId: dto.semesterId,
            dayOfWeek: e.dayOfWeek,
            period: e.period,
            subjectId: e.subjectId,
            staffId: e.staffId ?? null,
            room: e.room?.trim() ? e.room.trim() : null,
          })),
        });
      }
    });

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'timetable.saved',
        targetType: 'Timetable',
        targetId: dto.courseOfferingId,
        metadata: {
          collegeId,
          courseOfferingId: dto.courseOfferingId,
          semesterId: dto.semesterId,
          entries: dto.entries.length,
        },
      },
    });

    return {
      courseOfferingId: dto.courseOfferingId,
      semesterId: dto.semesterId,
      saved: dto.entries.length,
      message: 'Timetable saved successfully',
    };
  }
}
