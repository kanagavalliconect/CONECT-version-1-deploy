import {
  Injectable,
  BadRequestException,
  ConflictException,
  NotFoundException,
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

      const teacherPeriods = await this.prisma.timetable.findMany({
        where: {
          schoolId,
          teacherId: data.teacherId,
          dayOfWeek: data.dayOfWeek,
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