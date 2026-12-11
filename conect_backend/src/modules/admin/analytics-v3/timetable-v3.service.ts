import {
  Injectable,
  BadRequestException,
  ConflictException,
  NotFoundException,
  ForbiddenException,
} from '@nestjs/common';
import { PrismaService } from '../../../database/prisma.service';
import { SchoolScopeService } from '../../../common/guards/school-scope.service';
import { JwtUser } from '../../../common/interfaces/jwt-user.interface';

@Injectable()
export class TimetableV3Service {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  private nowMinutes() {
    const d = new Date();
    return d.getHours() * 60 + d.getMinutes();
  }

  /** dayOfWeek: 1=Mon..7=Sun */
  private todayDow() {
    const d = new Date().getDay(); // 0=Sun..6=Sat
    return d === 0 ? 7 : d;
  }

  async todayTimetable(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const dow = this.todayDow();

    const periods = await this.prisma.timetable.findMany({
      where: { schoolId, dayOfWeek: dow },
      include: {
        classRoom: {
          select: { name: true, section: true, classTeacherId: true },
        },
      },
      orderBy: [{ period: 'asc' }],
    });

    // Resolve teacher names in one batch
    const teacherIds = periods.map((p) => p.teacherId).filter(Boolean) as string[];
    const teachers = teacherIds.length
      ? await this.prisma.user.findMany({
          where: { id: { in: teacherIds } },
          select: { id: true, name: true },
        })
      : [];
    const nameById = Object.fromEntries(teachers.map((t) => [t.id, t.name]));

    const now = this.nowMinutes();
    return periods.map((p) => {
      const start = this.toMinutes(p.startTime);
      const end = this.toMinutes(p.endTime);
      const inProgress = now >= start && now < end;
      return {
        id: p.id,
        classLabel: `${p.classRoom.name}-${p.classRoom.section}`,
        period: p.period,
        subject: p.subject,
        teacherName: p.teacherId ? nameById[p.teacherId] ?? 'Unknown' : null,
        startTime: p.startTime,
        endTime: p.endTime,
        inProgress,
        unassigned: !p.teacherId,
      };
    });
  }


  async listTimetables(
    user: JwtUser,
    classRoomId?: string,
    dayOfWeek?: number,
  ) {
    const { schoolId } = this.schoolScope.scope(user);

    return this.prisma.timetable.findMany({
      where: {
        schoolId,
        ...(classRoomId && { classRoomId }),
        ...(dayOfWeek && { dayOfWeek }),
      },
      include: {
        classRoom: {
          select: { id: true, name: true, section: true },
        },
      },
      orderBy: [{ dayOfWeek: 'asc' }, { period: 'asc' }],
    });
  }

  private parseWorkingDays(raw: string[]): number[] {
    const aliases: Record<string, number> = {
      MONDAY: 1, TUESDAY: 2, WEDNESDAY: 3, THURSDAY: 4,
      FRIDAY: 5, SATURDAY: 6, SUNDAY: 7,
    };
    const days = raw
      .map((value) => aliases[value.toUpperCase()] ?? Number(value))
      .filter((value) => Number.isInteger(value) && value >= 1 && value <= 7);
    return [...new Set(days)].sort((a, b) => a - b);
  }

  async timetableConfiguration(user: JwtUser, classRoomId: string, academicYear?: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const classroom = await this.prisma.classRoom.findFirst({
      where: { id: classRoomId, schoolId },
      include: { school: { select: { academicYear: true, workingDays: true } } },
    });
    if (!classroom) throw new NotFoundException('Class not found in this institution');
    const year = academicYear || classroom.academicYear || classroom.school.academicYear;
    const [subjects, draft, published, legacyEntries] = await Promise.all([
      this.prisma.classSubject.findMany({
        where: { classRoomId, isActive: true, subject: { isActive: true } },
        include: {
          subject: { select: { id: true, name: true, code: true } },
          teacherProfile: {
            select: {
              id: true, userId: true, specialization: true,
              user: { select: { id: true, name: true, staffProfile: { select: { designation: true } } } },
            },
          },
        },
        orderBy: { subject: { name: 'asc' } },
      }),
      this.prisma.timetablePlan.findFirst({
        where: { schoolId, classRoomId, academicYear: year, status: 'DRAFT' },
        orderBy: { version: 'desc' },
      }),
      this.prisma.timetablePlan.findFirst({
        where: { schoolId, classRoomId, academicYear: year, status: 'PUBLISHED' },
        orderBy: { version: 'desc' },
      }),
      this.prisma.timetable.findMany({
        where: { schoolId, classRoomId },
        orderBy: [{ dayOfWeek: 'asc' }, { period: 'asc' }],
      }),
    ]);
    return {
      classRoom: { id: classroom.id, name: classroom.name, section: classroom.section, academicYear: year },
      workingDays: draft?.workingDays ?? published?.workingDays ?? this.parseWorkingDays(classroom.school.workingDays),
      configuration: draft?.configuration ?? published?.configuration ?? {
        periodsPerDay: 8,
        periodDuration: 45,
        dayStartTime: '09:00',
        breaks: [
          { afterPeriod: 2, duration: 15, label: 'Break' },
          { afterPeriod: 4, duration: 40, label: 'Lunch' },
        ],
      },
      allocations: draft?.allocations ?? published?.allocations ?? legacyEntries,
      draftId: draft?.id ?? null,
      publishedAt: published?.publishedAt ?? null,
      subjects: subjects.map((item) => ({
        id: item.id,
        subjectId: item.subject.id,
        subjectName: item.subject.name,
        subjectCode: item.subject.code,
        isActive: item.isActive,
        teacherProfileId: item.teacherProfile?.id ?? null,
        teacherId: item.teacherProfile?.userId ?? null,
        teacherName: item.teacherProfile?.user.name ?? null,
        teacherDesignation:
          item.teacherProfile?.user.staffProfile?.designation ??
          item.teacherProfile?.specialization ??
          null,
      })),
    };
  }

  private async validatePlan(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);
    const classRoomId = String(body.classRoomId ?? '');
    const academicYear = String(body.academicYear ?? '');
    const allocations = Array.isArray(body.allocations) ? body.allocations : [];
    const workingDays: number[] = Array.isArray(body.workingDays)
      ? body.workingDays.map((day: any) => Number(day))
      : [];
    const configuration = body.configuration ?? {};
    if (!classRoomId || !academicYear) throw new BadRequestException('Class and academic year are required');
    if (!workingDays.length || workingDays.some((day) => !Number.isInteger(day) || day < 1 || day > 7) ||
        new Set(workingDays).size !== workingDays.length) {
      throw new BadRequestException('Select at least one valid working day');
    }
    const classroom = await this.prisma.classRoom.findFirst({ where: { id: classRoomId, schoolId } });
    if (!classroom || classroom.academicYear !== academicYear) {
      throw new NotFoundException('Class not found for this academic year');
    }

    const periodsPerDay = Number(configuration.periodsPerDay ?? 8);
    const periodDuration = Number(configuration.periodDuration ?? 45);
    const startParts = String(configuration.dayStartTime ?? '09:00').split(':').map(Number);
    if (!Number.isInteger(periodsPerDay) || periodsPerDay < 1 || periodsPerDay > 16 ||
        !Number.isFinite(periodDuration) || periodDuration < 10 || periodDuration > 240 ||
        startParts.length !== 2 || startParts.some((part) => !Number.isInteger(part)) ||
        startParts[0] < 0 || startParts[0] > 23 || startParts[1] < 0 || startParts[1] > 59) {
      throw new BadRequestException('Timetable period configuration is invalid');
    }
    const configuredBreaks = Array.isArray(configuration.breaks) ? configuration.breaks : [];
    const configuredBreakSlots = configuredBreaks.map((item: any) => Number(item.afterPeriod));
    if (configuredBreakSlots.some((slot) => !Number.isInteger(slot) || slot < 1 || slot > periodsPerDay) ||
        new Set(configuredBreakSlots).size !== configuredBreakSlots.length) {
      throw new BadRequestException('Break periods must be unique valid periods');
    }
    const breakSlots = new Set<number>();
    const breakWindows: Array<{ start: number; end: number; label: string }> = [];
    let cursor = startParts[0] * 60 + startParts[1];
    for (let period = 1; period <= periodsPerDay; period++) {
      cursor += periodDuration;
      const pause = configuredBreaks.find((item: any) => Number(item.afterPeriod) === period);
      if (pause) {
        const afterPeriod = Number(pause.afterPeriod);
        const duration = Number(pause.duration);
        if (!Number.isInteger(afterPeriod) || afterPeriod !== period || breakSlots.has(afterPeriod) ||
            !Number.isFinite(duration) || duration < 1 || duration > 180) {
          throw new BadRequestException('Break duration is invalid');
        }
        breakSlots.add(afterPeriod);
        breakWindows.push({ start: cursor, end: cursor + duration, label: String(pause.label ?? 'Break') });
        cursor += duration;
      }
    }

    const weeklyRequirements = configuration.weeklyRequirements && typeof configuration.weeklyRequirements === 'object'
      ? configuration.weeklyRequirements as Record<string, unknown>
      : {};
    const subjectAssignments = await this.prisma.classSubject.findMany({
      where: { classRoomId, isActive: true },
      include: { subject: { select: { id: true, name: true, isActive: true } } },
    });
    const assignmentsById = new Map(subjectAssignments.map((item) => [item.id, item]));
    for (const allocation of allocations) {
      const classSubjectId = allocation.classSubjectId ? String(allocation.classSubjectId) : undefined;
      if (classSubjectId && !assignmentsById.has(classSubjectId)) {
        throw new BadRequestException('A timetable subject is not assigned to this class');
      }
    }
    for (const [classSubjectId, rawLimit] of Object.entries(weeklyRequirements)) {
      const assignment = assignmentsById.get(classSubjectId);
      const limit = Number(rawLimit);
      if (!assignment || !Number.isInteger(limit) || limit < 1 || limit > periodsPerDay * workingDays.length) {
        throw new BadRequestException('Weekly subject period limit is invalid');
      }
      const scheduledCount = allocations.filter((allocation) =>
        String(allocation.subject ?? '').trim().toLowerCase() === assignment.subject.name.trim().toLowerCase(),
      ).length;
      if (scheduledCount > limit) {
        throw new BadRequestException(`${assignment.subject.name} exceeds its ${limit}-period weekly limit`);
      }
    }

    const occupied = new Set<string>();
    const classSlots = new Map<number, Array<{ start: number; end: number }>>();
    const teacherSlots = new Map<string, Array<{ day: number; start: number; end: number }>>();
    const teacherIds = new Set<string>();
    const roomSlots = new Map<string, Array<{ day: number; start: number; end: number }>>();
    for (const [index, allocation] of allocations.entries()) {
      const data = {
        classRoomId,
        dayOfWeek: Number(allocation.dayOfWeek),
        period: Number(allocation.period),
        subject: String(allocation.subject ?? '').trim(),
        teacherId: allocation.teacherId ? String(allocation.teacherId) : null,
        startTime: String(allocation.startTime ?? ''),
        endTime: String(allocation.endTime ?? ''),
      };
      if (!workingDays.includes(data.dayOfWeek)) {
        throw new BadRequestException(`Allocation ${index + 1} is on a non-working day`);
      }
      if (data.period < 1 || data.period > periodsPerDay) {
        throw new BadRequestException(`Allocation ${index + 1} is outside the configured periods`);
      }
      const key = `${data.dayOfWeek}:${data.period}`;
      if (occupied.has(key)) throw new ConflictException(`Period ${data.period} already has an allocation on day ${data.dayOfWeek}`);
      occupied.add(key);
      await this.validateTimetable(schoolId, data, undefined, classRoomId);
      const start = this.toMinutes(data.startTime);
      const end = this.toMinutes(data.endTime);
      if (end > 24 * 60) throw new BadRequestException(`Allocation ${index + 1} ends after midnight`);
      const classDaySlots = classSlots.get(data.dayOfWeek) ?? [];
      if (classDaySlots.some((slot) => start < slot.end && end > slot.start)) {
        throw new ConflictException(`Periods overlap on day ${data.dayOfWeek}`);
      }
      classDaySlots.push({ start, end });
      classSlots.set(data.dayOfWeek, classDaySlots);
      const conflictingBreak = breakWindows.find((pause) => start < pause.end && end > pause.start);
      if (conflictingBreak) throw new ConflictException(`Allocation overlaps ${conflictingBreak.label} time`);
      if (data.teacherId) {
        const slots = teacherSlots.get(data.teacherId) ?? [];
        if (slots.some((slot) => slot.day === data.dayOfWeek && start < slot.end && end > slot.start)) {
          throw new ConflictException(`Teacher is double-booked on day ${data.dayOfWeek}, period ${data.period}`);
        }
        slots.push({ day: data.dayOfWeek, start, end });
        teacherSlots.set(data.teacherId, slots);
        teacherIds.add(data.teacherId);
      }
      const room = String(allocation.room ?? '').trim();
      if (room) {
        const slots = roomSlots.get(room.toLowerCase()) ?? [];
        if (slots.some((slot) => slot.day === data.dayOfWeek && start < slot.end && end > slot.start)) {
          throw new ConflictException(`Room ${room} is double-booked on day ${data.dayOfWeek}`);
        }
        slots.push({ day: data.dayOfWeek, start, end });
        roomSlots.set(room.toLowerCase(), slots);
      }
    }

    if (teacherIds.size) {
      const teachers = await this.prisma.teacherProfile.findMany({
        where: { schoolId, userId: { in: [...teacherIds] } },
        select: { userId: true, workingHours: true },
      });
      for (const teacher of teachers) {
        const slots = teacherSlots.get(teacher.userId) ?? [];
        for (const slot of slots) {
          this.assertTeacherWorkingHours(teacher.workingHours, slot.day, slot.start, slot.end);
        }
      }
    }

    // Check room conflicts against all other class allocations and teacher conflicts
    // against the published timetable. The selected class is excluded while editing it.
    const otherEntries = await this.prisma.timetable.findMany({
      where: { schoolId, classRoomId: { not: classRoomId } },
      select: { dayOfWeek: true, startTime: true, endTime: true, teacherId: true, room: true },
    });
    for (const allocation of allocations) {
      const day = Number(allocation.dayOfWeek);
      const start = this.toMinutes(String(allocation.startTime));
      const end = this.toMinutes(String(allocation.endTime));
      const teacherId = allocation.teacherId ? String(allocation.teacherId) : null;
      const room = String(allocation.room ?? '').trim().toLowerCase();
      if (otherEntries.some((entry) => {
        if (entry.dayOfWeek !== day || !(start < this.toMinutes(entry.endTime) && end > this.toMinutes(entry.startTime))) return false;
        return (teacherId && entry.teacherId === teacherId) || (room && entry.room?.toLowerCase() === room);
      })) throw new ConflictException('Teacher or room is already booked by another class during this time');
    }
    return { schoolId, classRoomId, academicYear, workingDays: [...new Set(workingDays)], configuration, allocations };
  }

  async saveDraft(user: JwtUser, body: any) {
    const data = await this.validatePlan(user, body);
    return this.prisma.$transaction(async (tx) => {
      const existing = await tx.timetablePlan.findFirst({
        where: { schoolId: data.schoolId, classRoomId: data.classRoomId, academicYear: data.academicYear, status: 'DRAFT' },
        orderBy: { version: 'desc' },
      });
      if (existing) {
        return tx.timetablePlan.update({
          where: { id: existing.id },
          data: { workingDays: data.workingDays, configuration: data.configuration, allocations: data.allocations },
        });
      }
      const latest = await tx.timetablePlan.findFirst({
        where: { classRoomId: data.classRoomId, academicYear: data.academicYear },
        orderBy: { version: 'desc' }, select: { version: true },
      });
      return tx.timetablePlan.create({
        data: {
          schoolId: data.schoolId, classRoomId: data.classRoomId,
          academicYear: data.academicYear, version: (latest?.version ?? 0) + 1,
          workingDays: data.workingDays, configuration: data.configuration,
          allocations: data.allocations, createdById: user.id,
        },
      });
    });
  }

  async publishTimetable(user: JwtUser, body: any) {
    const data = await this.validatePlan(user, body);
    return this.prisma.$transaction(async (tx) => {
      const existing = await tx.timetablePlan.findFirst({
        where: { schoolId: data.schoolId, classRoomId: data.classRoomId, academicYear: data.academicYear, status: 'DRAFT' },
        orderBy: { version: 'desc' },
      });
      const latest = existing ?? await tx.timetablePlan.findFirst({
        where: { classRoomId: data.classRoomId, academicYear: data.academicYear },
        orderBy: { version: 'desc' },
      });
      const version = latest?.version ?? 1;
      const plan = existing
        ? await tx.timetablePlan.update({ where: { id: existing.id }, data: { workingDays: data.workingDays, configuration: data.configuration, allocations: data.allocations } })
        : await tx.timetablePlan.create({ data: { schoolId: data.schoolId, classRoomId: data.classRoomId, academicYear: data.academicYear, version: latest ? version + 1 : 1, workingDays: data.workingDays, configuration: data.configuration, allocations: data.allocations, createdById: user.id } });
      await tx.timetable.deleteMany({ where: { schoolId: data.schoolId, classRoomId: data.classRoomId } });
      if (data.allocations.length) {
        await tx.timetable.createMany({ data: data.allocations.map((allocation: any) => ({
          schoolId: data.schoolId, classRoomId: data.classRoomId,
          dayOfWeek: Number(allocation.dayOfWeek), period: Number(allocation.period),
          subject: String(allocation.subject).trim(), teacherId: allocation.teacherId ? String(allocation.teacherId) : null,
          startTime: String(allocation.startTime), endTime: String(allocation.endTime), room: allocation.room ? String(allocation.room) : null,
        })) });
      }
      await tx.timetablePlan.updateMany({
        where: {
          schoolId: data.schoolId,
          classRoomId: data.classRoomId,
          academicYear: data.academicYear,
          status: 'PUBLISHED',
          id: { not: plan.id },
        },
        data: { status: 'ARCHIVED' },
      });
      return tx.timetablePlan.update({
        where: { id: plan.id },
        data: { status: 'PUBLISHED', publishedById: user.id, publishedAt: new Date() },
      });
    });
  }

  async timetablePlanHistory(user: JwtUser, classRoomId: string, academicYear?: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const classroom = await this.prisma.classRoom.findFirst({ where: { id: classRoomId, schoolId } });
    if (!classroom) throw new NotFoundException('Class not found in this institution');
    return this.prisma.timetablePlan.findMany({
      where: { schoolId, classRoomId, ...(academicYear ? { academicYear } : {}) },
      select: {
        id: true,
        academicYear: true,
        version: true,
        status: true,
        workingDays: true,
        publishedAt: true,
        createdAt: true,
        updatedAt: true,
      },
      orderBy: [{ academicYear: 'desc' }, { version: 'desc' }],
    });
  }

  async publishedClassTimetable(user: JwtUser, classRoomId: string, academicYear?: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const classroom = await this.prisma.classRoom.findFirst({ where: { id: classRoomId, schoolId }, include: { school: { select: { academicYear: true } } } });
    if (!classroom) throw new NotFoundException('Class not found in this institution');
    if (!['ADMIN', 'COLLEGE_ADMIN', 'SUPER_ADMIN'].includes(user.role)) {
      let allowed = false;
      if (user.role === 'TEACHER' || user.role === 'COLLEGE_FACULTY') {
        const [profile, assignment] = await Promise.all([
          this.prisma.teacherProfile.findFirst({ where: { schoolId, userId: user.id }, select: { classRoomIds: true } }),
          this.prisma.classSubject.findFirst({ where: { classRoomId, teacherProfile: { userId: user.id } }, select: { id: true } }),
        ]);
        allowed = Boolean(profile?.classRoomIds.includes(classRoomId) || assignment);
      } else if (user.role === 'STUDENT' || user.role === 'COLLEGE_STUDENT') {
        const student = await this.prisma.studentProfile.findFirst({ where: { schoolId, userId: user.id, classRoomId }, select: { id: true } });
        allowed = Boolean(student);
      } else if (user.role === 'PARENT') {
        const child = await this.prisma.parentChild.findFirst({
          where: { parentId: user.id, child: { studentProfile: { is: { schoolId, classRoomId } } } },
          select: { id: true },
        });
        allowed = Boolean(child);
      }
      if (!allowed) throw new NotFoundException('Published timetable not found for this account');
    }
    const year = academicYear || classroom.academicYear || classroom.school.academicYear;
    const plan = await this.prisma.timetablePlan.findFirst({
      where: { schoolId, classRoomId, academicYear: year, status: 'PUBLISHED' }, orderBy: { version: 'desc' },
    });
    return { classRoom: { id: classroom.id, name: classroom.name, section: classroom.section, academicYear: year }, workingDays: plan?.workingDays ?? [], configuration: plan?.configuration ?? {}, allocations: plan?.allocations ?? [], publishedAt: plan?.publishedAt ?? null };
  }

  async publishedTeacherTimetable(user: JwtUser, requestedTeacherId?: string) {
    const { schoolId } = this.schoolScope.scope(user);
    const teacherId = ['TEACHER', 'COLLEGE_FACULTY'].includes(user.role)
      ? user.id
      : requestedTeacherId || user.id;
    if ((requestedTeacherId && requestedTeacherId !== user.id) &&
        ['TEACHER', 'COLLEGE_FACULTY'].includes(user.role)) {
      throw new ForbiddenException('Teachers can only view their own timetable');
    }
    const teacher = await this.prisma.teacherProfile.findFirst({
      where: { schoolId, userId: teacherId, status: 'ACTIVE' },
      select: { userId: true },
    });
    if (!teacher) throw new NotFoundException('Teacher not found in this institution');
    const plans = await this.prisma.timetablePlan.findMany({
      where: { schoolId, status: 'PUBLISHED', allocations: { array_contains: [{ teacherId }] } },
      include: { classRoom: { select: { name: true, section: true, academicYear: true } } },
      orderBy: [{ academicYear: 'desc' }, { classRoom: { name: 'asc' } }],
    });
    return plans.flatMap((plan) => ((plan.allocations as any[]) ?? [])
      .filter((entry) => entry.teacherId === teacherId)
      .map((entry) => ({ ...entry, classRoomId: plan.classRoomId, classLabel: `${plan.classRoom.name}-${plan.classRoom.section}`, academicYear: plan.academicYear })));
  }

  private async validateTimetable(
    schoolId: string,
    data: {
      classRoomId: string;
      dayOfWeek: number;
      period: number;
      subject: string;
      teacherId: string | null;
      startTime: string;
      endTime: string;
    },
    excludeId?: string,
    ignoreClassRoomId?: string,
  ) {
    if (!data.classRoomId || !data.subject?.trim()) {
      throw new BadRequestException('Class and subject are required');
    }

    if (
      !Number.isInteger(data.dayOfWeek) ||
      data.dayOfWeek < 1 ||
      data.dayOfWeek > 7
    ) {
      throw new BadRequestException('Day must be between 1 and 7');
    }

    if (!Number.isInteger(data.period) || data.period < 1) {
      throw new BadRequestException('Period must be a positive number');
    }

    const timePattern = /^([01]\d|2[0-3]):[0-5]\d$/;

    if (
      !timePattern.test(data.startTime) ||
      !timePattern.test(data.endTime)
    ) {
      throw new BadRequestException('Time must use HH:mm format');
    }

    const start = this.toMinutes(data.startTime);
    const end = this.toMinutes(data.endTime);

    if (start >= end) {
      throw new BadRequestException(
        'End time must be later than start time',
      );
    }

    const classroom = await this.prisma.classRoom.findFirst({
      where: { id: data.classRoomId, schoolId },
    });

    if (!classroom) {
      throw new NotFoundException('Class not found in this institution');
    }

    // When a class has a configured subject list, timetable entries must use
    // one of those assignments and its assigned teacher. This preserves legacy
    // classes that have not configured ClassSubject mappings yet.
    const classSubjects = await this.prisma.classSubject.findMany({
      where: { classRoomId: data.classRoomId, isActive: true },
      include: { subject: { select: { name: true, isActive: true } }, teacherProfile: { select: { userId: true } } },
    });
    if (classSubjects.length > 0) {
      const assignment = classSubjects.find(
        (item) => item.subject.isActive && item.subject.name.toLowerCase() === data.subject.trim().toLowerCase(),
      );
      if (!assignment) {
        throw new BadRequestException('Select a subject assigned to this class');
      }
      if ((assignment.teacherProfile?.userId ?? null) !== data.teacherId) {
        throw new BadRequestException('Selected teacher is not assigned to this class subject');
      }
    }

    if (data.teacherId) {
      const teacher = await this.prisma.teacherProfile.findFirst({
        where: {
          schoolId,
          userId: data.teacherId,
          status: 'ACTIVE',
        },
      });

      if (!teacher) {
        throw new BadRequestException(
          'Selected teacher is not active in this institution',
        );
      }

      this.assertTeacherWorkingHours(teacher.workingHours, data.dayOfWeek, start, end);

      const teacherPeriods = await this.prisma.timetable.findMany({
        where: {
          schoolId,
          teacherId: data.teacherId,
          dayOfWeek: data.dayOfWeek,
          ...(ignoreClassRoomId && { classRoomId: { not: ignoreClassRoomId } }),
          ...(excludeId && { id: { not: excludeId } }),
        },
        select: {
          startTime: true,
          endTime: true,
        },
      });

      const hasConflict = teacherPeriods.some((p) => {
        const existingStart = this.toMinutes(p.startTime);
        const existingEnd = this.toMinutes(p.endTime);

        return start < existingEnd && end > existingStart;
      });

      if (hasConflict) {
        throw new ConflictException(
          'Teacher already has another class during this time',
        );
      }
    }

    const room = String((data as any).room ?? '').trim();
    if (room) {
      const roomEntries = await this.prisma.timetable.findMany({
        where: {
          schoolId,
          room: { equals: room, mode: 'insensitive' },
          dayOfWeek: data.dayOfWeek,
          ...(ignoreClassRoomId && { classRoomId: { not: ignoreClassRoomId } }),
          ...(excludeId && { id: { not: excludeId } }),
        },
        select: { startTime: true, endTime: true },
      });
      if (roomEntries.some((entry) => start < this.toMinutes(entry.endTime) && end > this.toMinutes(entry.startTime))) {
        throw new ConflictException(`Room ${room} is already booked during this time`);
      }
    }
  }

  private assertTeacherWorkingHours(
    workingHours: unknown,
    day: number,
    start: number,
    end: number,
  ) {
    if (!workingHours || typeof workingHours !== 'object') return;
    const hours = workingHours as any;
    const intervals = hours.days?.[String(day)] ?? hours[String(day)] ??
      (hours.startTime && hours.endTime ? [hours] : null);
    if (!Array.isArray(intervals) || intervals.length === 0) return;
    const available = intervals.some((interval: any) =>
      this.toMinutes(String(interval.startTime ?? interval.start ?? '00:00')) <= start &&
      this.toMinutes(String(interval.endTime ?? interval.end ?? '23:59')) >= end,
    );
    if (!available) throw new ConflictException(`Teacher is outside configured working hours on day ${day}`);
  }

  async createTimetable(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);

    const data = {
      classRoomId: String(body.classRoomId ?? ''),
      dayOfWeek: Number(body.dayOfWeek),
      period: Number(body.period),
      subject: String(body.subject ?? '').trim(),
      teacherId: body.teacherId ? String(body.teacherId) : null,
      startTime: String(body.startTime ?? ''),
      endTime: String(body.endTime ?? ''),
      room: body.room ? String(body.room).trim() : null,
    };

    await this.validateTimetable(schoolId, data);

    try {
      return await this.prisma.timetable.create({
        data: { schoolId, ...data },
        include: {
          classRoom: {
            select: { name: true, section: true },
          },
        },
      });
    } catch (error: any) {
      if (error?.code === 'P2002') {
        throw new ConflictException(
          'A timetable entry already exists for this class, day and period',
        );
      }
      throw error;
    }
  }

  async validateEntry(user: JwtUser, body: any) {
    const { schoolId } = this.schoolScope.scope(user);
    const data = {
      classRoomId: String(body.classRoomId ?? ''),
      dayOfWeek: Number(body.dayOfWeek),
      period: Number(body.period),
      subject: String(body.subject ?? '').trim(),
      teacherId: body.teacherId ? String(body.teacherId) : null,
      startTime: String(body.startTime ?? ''),
      endTime: String(body.endTime ?? ''),
      room: body.room ? String(body.room).trim() : null,
    };
    await this.validateTimetable(
      schoolId,
      data,
      body.excludeId ? String(body.excludeId) : undefined,
      String(body.classRoomId ?? ''),
    );
    return { valid: true };
  }

  async updateTimetable(user: JwtUser, id: string, body: any) {
    const { schoolId } = this.schoolScope.scope(user);

    const existing = await this.prisma.timetable.findFirst({
      where: { id, schoolId },
    });

    if (!existing) {
      throw new NotFoundException('Timetable entry not found');
    }

    const data = {
      classRoomId: body.classRoomId ?? existing.classRoomId,
      dayOfWeek:
        body.dayOfWeek !== undefined
          ? Number(body.dayOfWeek)
          : existing.dayOfWeek,
      period:
        body.period !== undefined
          ? Number(body.period)
          : existing.period,
      subject: body.subject ?? existing.subject,
      teacherId:
        body.teacherId !== undefined
          ? body.teacherId || null
          : existing.teacherId,
      startTime: body.startTime ?? existing.startTime,
      endTime: body.endTime ?? existing.endTime,
      room: body.room !== undefined ? body.room || null : existing.room,
    };

    await this.validateTimetable(schoolId, data, id);

    try {
      return await this.prisma.timetable.update({
        where: { id },
        data,
        include: {
          classRoom: {
            select: { name: true, section: true },
          },
        },
      });
    } catch (error: any) {
      if (error?.code === 'P2002') {
        throw new ConflictException(
          'A timetable entry already exists for this class, day and period',
        );
      }
      throw error;
    }
  }

  async deleteTimetable(user: JwtUser, id: string) {
    const { schoolId } = this.schoolScope.scope(user);

    const existing = await this.prisma.timetable.findFirst({
      where: { id, schoolId },
    });

    if (!existing) {
      throw new NotFoundException('Timetable entry not found');
    }

    await this.prisma.timetable.delete({
      where: { id },
    });

    return { message: 'Timetable entry deleted successfully' };
  }


  async unassignedPeriodsToday(user: JwtUser) {
    const all = await this.todayTimetable(user);
    return all.filter((p) => p.unassigned);
  }

  async classesWithoutTeacher(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId, classTeacherId: null },
      orderBy: [{ name: 'asc' }, { section: 'asc' }],
    });
    return classes.map((c) => ({
      id: c.id,
      label: `${c.name}-${c.section}`,
    }));
  }

  async upcomingEvents(user: JwtUser, limit = 5) {
    const { schoolId } = this.schoolScope.scope(user);
    const today = new Date();
    today.setHours(0, 0, 0, 0);
    const events = await this.prisma.event.findMany({
      where: { schoolId, startAt: { gte: today } },
      orderBy: { startAt: 'asc' },
      take: limit,
    });
    return events.map((e) => ({
      id: e.id,
      title: e.title,
      category: e.category,
      startAt: e.startAt.toISOString(),
      location: e.location,
    }));
  }

  async pendingHomeworkReviews(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    // Homework model has `submitted` boolean; "pending review" ≈ submitted but not returned.
    // Existing schema has no `reviewedAt`, so we surface "submitted in last 7 days"
    // as a proxy — flag as limitation.
    const sevenDaysAgo = new Date(Date.now() - 7 * 86400000);
    const count = await this.prisma.homework.count({
      where: {
        schoolId,
        submitted: true,
        createdAt: { gte: sevenDaysAgo },
      },
    });
    return { count, limitedBySchema: true };
  }

  async fullOperationsPanel(user: JwtUser) {
    const [timetable, unassigned, classesWithoutTeacher, events, homework] =
      await Promise.all([
        this.todayTimetable(user),
        this.unassignedPeriodsToday(user),
        this.classesWithoutTeacher(user),
        this.upcomingEvents(user, 5),
        this.pendingHomeworkReviews(user),
      ]);
    return {
      timetable,
      unassignedPeriods: unassigned.length,
      classesWithoutTeacher,
      upcomingEvents: events,
      pendingHomework: homework,
      generatedAt: new Date().toISOString(),
    };
  }

  private toMinutes(hhmm: string): number {
    const [h, m] = hhmm.split(':').map((x) => parseInt(x, 10));
    return (isNaN(h) ? 0 : h) * 60 + (isNaN(m) ? 0 : m);
  }
}
