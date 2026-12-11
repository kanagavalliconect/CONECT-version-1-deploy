import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { CreateEventDto } from './dto/events.dto';

@Injectable()
export class EventsService {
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

  private async assertModule(collegeId: string, moduleKey: string) {
    const cm = await this.prisma.collegeModule.findUnique({
      where: { collegeId_moduleKey: { collegeId, moduleKey } },
      select: { enabled: true },
    });
    if (cm && !cm.enabled) {
      throw new ForbiddenException(
        `The ${moduleKey} module is disabled for this college`,
      );
    }
  }

  private async resolveAcademicYearId(collegeId: string): Promise<string> {
    const current =
      (await this.prisma.academicYear.findFirst({
        where: { collegeId, isCurrent: true },
        select: { id: true },
      })) ??
      (await this.prisma.academicYear.findFirst({
        where: { collegeId },
        orderBy: { startDate: 'desc' },
        select: { id: true },
      }));
    if (!current) {
      throw new BadRequestException(
        'No academic year configured for this college',
      );
    }
    return current.id;
  }

  private parseDate(input: string, field: string): Date {
    const d = new Date(input);
    if (isNaN(d.getTime())) {
      throw new BadRequestException(`Invalid ${field}: ${input}`);
    }
    return d;
  }

  // ── List ─────────────────────────────────────────────────
  // Global: every user sees events from ALL colleges.
  async list(user: JwtUser, query: { category?: string; collegeId?: string }) {
    const events = await this.prisma.collegeEvent.findMany({
      where: {
        ...(query.category && query.category !== 'All'
          ? { category: query.category }
          : {}),
      },
      orderBy: { startAt: 'asc' },
      include: {
        rsvps: { select: { userId: true } },
        college: { select: { name: true } },
      },
    });

    const now = Date.now();
    return events.map((e) => ({
      id: e.id,
      title: e.title,
      category: e.category,
      description: e.description ?? '',
      location: e.location,
      startAt: e.startAt.toISOString(),
      endAt: e.endAt.toISOString(),
      attendees: e.rsvps.length,
      rsvp: e.rsvps.some((r) => r.userId === user.id),
      isPast: e.endAt.getTime() < now,
      collegeId: e.collegeId,
      collegeName: e.college?.name ?? '',
    }));
  }

  // ── Detail ───────────────────────────────────────────────
  // Global: any user can view any college's event.
  async detail(user: JwtUser, id: string, _collegeIdParam?: string) {
    const e = await this.prisma.collegeEvent.findFirst({
      where: { id },
      include: {
        rsvps: { select: { userId: true } },
        college: { select: { name: true } },
      },
    });
    if (!e) throw new NotFoundException('Event not found');

    const now = Date.now();
    return {
      id: e.id,
      title: e.title,
      category: e.category,
      description: e.description ?? '',
      location: e.location,
      startAt: e.startAt.toISOString(),
      endAt: e.endAt.toISOString(),
      attendees: e.rsvps.length,
      rsvp: e.rsvps.some((r) => r.userId === user.id),
      isPast: e.endAt.getTime() < now,
      collegeId: e.collegeId,
      collegeName: e.college?.name ?? '',
    };
  }

  // ── Create ───────────────────────────────────────────────
  async create(user: JwtUser, dto: CreateEventDto, collegeIdParam?: string) {
    const collegeId = this.resolveCollege(user, collegeIdParam);
    await this.assertModule(collegeId, 'events');

    const startAt = this.parseDate(dto.startAt, 'startAt');
    const endAt = this.parseDate(dto.endAt, 'endAt');
    if (endAt.getTime() < startAt.getTime()) {
      throw new BadRequestException('endAt must be after startAt');
    }
    const academicYearId = await this.resolveAcademicYearId(collegeId);

    const created = await this.prisma.$transaction(async (tx) => {
      const event = await tx.collegeEvent.create({
        data: {
          collegeId,
          academicYearId,
          title: dto.title.trim(),
          category: dto.category.trim(),
          description: dto.description?.trim() || null,
          location: dto.location.trim(),
          startAt,
          endAt,
        },
      });
      await tx.$executeRawUnsafe(
        'UPDATE "CollegeEvent" SET "createdById" = $1 WHERE id = $2',
        user.id,
        event.id,
      );
      return event;
    });
    return {
      id: created.id,
      title: created.title,
      category: created.category,
      description: created.description ?? '',
      location: created.location,
      startAt: created.startAt.toISOString(),
      endAt: created.endAt.toISOString(),
      attendees: 0,
      rsvp: false,
      isPast: created.endAt.getTime() < Date.now(),
    };
  }

  // ── RSVP (toggle for current user) ───────────────────────
  // Global: any user can RSVP to any college's event.
  async rsvp(user: JwtUser, id: string, _collegeIdParam?: string) {
    const e = await this.prisma.collegeEvent.findFirst({
      where: { id },
      select: { id: true },
    });
    if (!e) throw new NotFoundException('Event not found');

    const existing = await this.prisma.eventRsvp.findUnique({
      where: { eventId_userId: { eventId: id, userId: user.id } },
      select: { id: true },
    });

    if (existing) {
      await this.prisma.eventRsvp.delete({ where: { id: existing.id } });
    } else {
      await this.prisma.eventRsvp.create({
        data: { eventId: id, userId: user.id },
      });
    }

    const attendees = await this.prisma.eventRsvp.count({
      where: { eventId: id },
    });
    return { rsvp: !existing, attendees };
  }

  // ── Attendees ────────────────────────────────────────────
  // Global: any user can view attendees of any college's event.
  async attendees(user: JwtUser, id: string, _collegeIdParam?: string) {
    const e = await this.prisma.collegeEvent.findFirst({
      where: { id },
      select: { id: true },
    });
    if (!e) throw new NotFoundException('Event not found');

    const rsvps = await this.prisma.eventRsvp.findMany({
      where: { eventId: id },
      include: {
        user: { select: { name: true, avatarUrl: true, role: true } },
      },
      orderBy: { createdAt: 'asc' },
    });

    return rsvps.map((r) => ({
      userId: r.userId,
      name: r.user?.name ?? 'Attendee',
      avatarUrl: r.user?.avatarUrl ?? null,
      role: r.user?.role ?? 'STUDENT',
      isMe: r.userId === user.id,
    }));
  }

  // ── Delete ───────────────────────────────────────────────
  async remove(user: JwtUser, id: string, collegeIdParam?: string) {
    const collegeId = this.resolveCollege(user, collegeIdParam);
    await this.assertModule(collegeId, 'events');

    const e = await this.prisma.collegeEvent.findFirst({
      where: { id, collegeId },
      select: { id: true },
    });
    if (!e) throw new NotFoundException('Event not found');
    await this.prisma.collegeEvent.delete({ where: { id } });
    return { success: true };
  }
}
