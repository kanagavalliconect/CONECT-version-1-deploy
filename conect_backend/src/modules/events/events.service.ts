import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';

import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Injectable()
export class EventsService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  // -------------------------------------------------------
  // PERMISSION HELPERS
  // -------------------------------------------------------

  private isSuperAdmin(user: JwtUser): boolean {
    return user.role === 'SUPER_ADMIN';
  }

  private isInstitutionAdmin(user: JwtUser): boolean {
    return (
      user.role === 'ADMIN' ||
      user.role === 'COLLEGE_ADMIN'
    );
  }

  private canManageEvent(user: JwtUser, event: any): boolean {
    if (this.isSuperAdmin(user)) return true;

    if (event.schoolId !== user.schoolId) return false;

    if (this.isInstitutionAdmin(user)) return true;

    return event.createdById === user.id;
  }

  private async findEvent(eventId: string) {
    const event = await this.prisma.event.findUnique({
      where: { id: eventId },
      include: {
        school: {
          select: {
            name: true,
            code: true,
          },
        },
      },
    });

    if (!event) {
      throw new NotFoundException('Event not found');
    }

    return event;
  }

  private assertSameInstitution(user: JwtUser, event: any) {
    if (this.isSuperAdmin(user)) return;

    if (event.schoolId !== user.schoolId) {
      throw new ForbiddenException(
        'You cannot access events from another institution',
      );
    }
  }

  private async assertCanManage(user: JwtUser, event: any) {
    this.assertSameInstitution(user, event);

    if (!this.canManageEvent(user, event)) {
      throw new ForbiddenException(
        'Only the event organizer or institution admin can manage registrations',
      );
    }
  }

  // -------------------------------------------------------
  // LIST EVENTS
  // -------------------------------------------------------

  async list(
    user: JwtUser,
    category?: string,
    upcoming?: string,
  ) {
    const where: any = {};

    // Super Admin can view platform events.
    // Other users can only view their institution's events.
    if (!this.isSuperAdmin(user)) {
      where.schoolId = user.schoolId;
    }

    if (category && category !== 'All') {
      where.category = category;
    }

    if (upcoming === 'true') {
      where.startAt = { gte: new Date() };
    }

    const events = await this.prisma.event.findMany({
      where,
      orderBy: {
        startAt: 'asc',
      },
      include: {
        rsvps: {
          where: { userId: user.id },
          select: { id: true },
        },
        school: {
          select: {
            name: true,
            code: true,
          },
        },
      },
    });

    const now = new Date();

    const upcomingEvents: any[] = [];
    const pastEvents: any[] = [];

    for (const event of events) {
      const isRegistered = event.rsvps.length > 0;

      const item = {
        id: event.id,
        title: event.title,
        category: event.category,
        description: event.description ?? '',
        location: event.location,
        startAt: event.startAt.toISOString(),
        endAt: event.endAt.toISOString(),
        attendees: event.attendees,

        // New registration terminology
        isRegistered,

        // Temporary compatibility for the existing Flutter provider.
        // Remove this field after updating the Flutter model.
        rsvp: isRegistered,

        isPast: event.endAt < now,
        schoolName: event.school?.name ?? '',
        schoolCode: event.school?.code ?? '',
        schoolId: event.schoolId,

        isOwned: this.canManageEvent(user, event),
        canManage: this.canManageEvent(user, event),
      };

      if (event.endAt < now) {
        pastEvents.push(item);
      } else {
        upcomingEvents.push(item);
      }
    }

    pastEvents.sort(
      (a, b) =>
        new Date(b.startAt).getTime() -
        new Date(a.startAt).getTime(),
    );

    return [...upcomingEvents, ...pastEvents];
  }

  // -------------------------------------------------------
  // CREATE EVENT
  // -------------------------------------------------------

  async create(
    user: JwtUser,
    data: {
      title: string;
      category: string;
      description?: string;
      location: string;
      startAt: string;
      endAt: string;
    },
  ) {
    if (
      !this.isInstitutionAdmin(user) &&
      !this.isSuperAdmin(user)
    ) {
      throw new ForbiddenException(
        'Only institution admins can create events',
      );
    }

    if (
      !data.title?.trim() ||
      !data.location?.trim() ||
      !data.startAt ||
      !data.endAt
    ) {
      throw new BadRequestException(
        'Title, location, start date and end date are required',
      );
    }

    const startAt = new Date(data.startAt);
    const endAt = new Date(data.endAt);

    if (
      Number.isNaN(startAt.getTime()) ||
      Number.isNaN(endAt.getTime())
    ) {
      throw new BadRequestException('Invalid event date');
    }

    if (endAt <= startAt) {
      throw new BadRequestException(
        'Event end date must be after its start date',
      );
    }

    const { schoolId } = this.schoolScope.scope(user);

    const event = await this.prisma.event.create({
      data: {
        schoolId,
        createdById: user.id,
        title: data.title.trim(),
        category: data.category,
        description: data.description?.trim() ?? '',
        location: data.location.trim(),
        startAt,
        endAt,
        attendees: 0,
      },
      include: {
        school: {
          select: {
            name: true,
            code: true,
          },
        },
      },
    });

    return {
      ...event,
      schoolName: event.school?.name ?? '',
      canManage: true,
    };
  }

  // -------------------------------------------------------
  // GET SINGLE EVENT
  // -------------------------------------------------------

  async getOne(user: JwtUser, eventId: string) {
    const event = await this.prisma.event.findUnique({
      where: { id: eventId },
      include: {
        rsvps: {
          where: { userId: user.id },
          select: { id: true },
        },
        school: {
          select: { name: true },
        },
        _count: {
          select: { rsvps: true },
        },
      },
    });

    if (!event) {
      throw new NotFoundException('Event not found');
    }

    this.assertSameInstitution(user, event);

    const isRegistered = event.rsvps.length > 0;

    return {
      id: event.id,
      title: event.title,
      category: event.category,
      description: event.description ?? '',
      location: event.location,
      startAt: event.startAt.toISOString(),
      endAt: event.endAt.toISOString(),
      attendees: event._count.rsvps,

      isRegistered,
      rsvp: isRegistered,

      isPast: event.endAt < new Date(),
      schoolName: event.school?.name ?? '',
      canManage: this.canManageEvent(user, event),
    };
  }

  // -------------------------------------------------------
  // REGISTER FOR EVENT
  // -------------------------------------------------------

  async register(
    user: JwtUser,
    eventId: string,
    data: {
      fullName: string;
      email: string;
      phone: string;
      department?: string;
      className?: string;
      additionalInfo?: string;
    },
  ) {
    const event = await this.findEvent(eventId);

    this.assertSameInstitution(user, event);

    if (event.endAt < new Date()) {
      throw new BadRequestException(
        'Registration is closed because this event has ended',
      );
    }

    const fullName = data.fullName?.trim();
    const email = data.email?.trim().toLowerCase();
    const phone = data.phone?.trim();

    if (!fullName || !email || !phone) {
      throw new BadRequestException(
        'Full name, email and phone number are required',
      );
    }

    const emailPattern = /^[^\s@]+@[^\s@]+\.[^\s@]+$/;

    if (!emailPattern.test(email)) {
      throw new BadRequestException(
        'Please enter a valid email address',
      );
    }

    const existing = await this.prisma.rsvp.findUnique({
      where: {
        eventId_userId: {
          eventId,
          userId: user.id,
        },
      },
    });

    if (existing) {
      throw new ConflictException(
        'You are already registered for this event',
      );
    }

    const registration = await this.prisma.$transaction(
      async (tx) => {
        const created = await tx.rsvp.create({
          data: {
            eventId,
            userId: user.id,
            fullName,
            email,
            phone,
            department: data.department?.trim() || null,
            className: data.className?.trim() || null,
            additionalInfo:
              data.additionalInfo?.trim() || null,
            status: 'REGISTERED',
          },
        });

        await tx.event.update({
          where: { id: eventId },
          data: {
            attendees: {
              increment: 1,
            },
          },
        });

        return created;
      },
    );

    return {
      success: true,
      message: 'Registration completed successfully',
      registration: {
        id: registration.id,
        eventId: registration.eventId,
        fullName: registration.fullName,
        email: registration.email,
        phone: registration.phone,
        department: registration.department,
        className: registration.className,
        additionalInfo: registration.additionalInfo,
        status: registration.status,
        createdAt: registration.createdAt,
      },
    };
  }

  // -------------------------------------------------------
  // CANCEL OWN REGISTRATION
  // -------------------------------------------------------

  async cancelRegistration(user: JwtUser, eventId: string) {
    const event = await this.findEvent(eventId);

    this.assertSameInstitution(user, event);

    const existing = await this.prisma.rsvp.findUnique({
      where: {
        eventId_userId: {
          eventId,
          userId: user.id,
        },
      },
    });

    if (!existing) {
      throw new NotFoundException(
        'Your registration was not found',
      );
    }

    await this.prisma.$transaction(async (tx) => {
      await tx.rsvp.delete({
        where: { id: existing.id },
      });

      await tx.event.update({
        where: { id: eventId },
        data: {
          attendees: {
            decrement: 1,
          },
        },
      });
    });

    return {
      success: true,
      message: 'Registration cancelled successfully',
    };
  }

  // -------------------------------------------------------
  // ORGANIZER REGISTRATION DASHBOARD
  // -------------------------------------------------------

  async getRegistrations(
    user: JwtUser,
    eventId: string,
    search?: string,
    sort?: string,
  ) {
    const event = await this.findEvent(eventId);

    await this.assertCanManage(user, event);

    const where: any = {
      eventId,
    };

    if (search?.trim()) {
      const keyword = search.trim();

      where.OR = [
        {
          fullName: {
            contains: keyword,
            mode: 'insensitive',
          },
        },
        {
          email: {
            contains: keyword,
            mode: 'insensitive',
          },
        },
        {
          phone: {
            contains: keyword,
          },
        },
        {
          department: {
            contains: keyword,
            mode: 'insensitive',
          },
        },
        {
          className: {
            contains: keyword,
            mode: 'insensitive',
          },
        },
      ];
    }

    const registrations = await this.prisma.rsvp.findMany({
      where,
      include: {
        user: {
          select: {
            id: true,
            name: true,
            email: true,
            phone: true,
            avatarUrl: true,
            role: true,
          },
        },
      },
      orderBy: {
        createdAt: sort === 'oldest' ? 'asc' : 'desc',
      },
    });

    const totalRegistrations =
      await this.prisma.rsvp.count({
        where: { eventId },
      });

    return {
      event: {
        id: event.id,
        title: event.title,
        category: event.category,
        location: event.location,
        startAt: event.startAt,
        endAt: event.endAt,
      },

      statistics: {
        totalRegistrations,
        searchResults: registrations.length,
      },

      registrations: registrations.map((registration) => ({
        id: registration.id,
        userId: registration.userId,

        fullName:
          registration.fullName ??
          registration.user.name,

        email:
          registration.email ??
          registration.user.email,

        phone:
          registration.phone ??
          registration.user.phone ??
          '',

        department: registration.department ?? '',
        className: registration.className ?? '',
        additionalInfo: registration.additionalInfo ?? '',

        role: registration.user.role,
        avatarUrl: registration.user.avatarUrl,

        status: registration.status,
        registeredAt: registration.createdAt,
      })),
    };
  }

  // -------------------------------------------------------
  // UPDATE EVENT
  // -------------------------------------------------------

  async update(
    user: JwtUser,
    eventId: string,
    data: Partial<{
      title: string;
      category: string;
      description: string;
      location: string;
      startAt: string;
      endAt: string;
    }>,
  ) {
    const event = await this.findEvent(eventId);

    await this.assertCanManage(user, event);

    const updateData: any = {};

    if (data.title !== undefined) {
      updateData.title = data.title.trim();
    }

    if (data.category !== undefined) {
      updateData.category = data.category;
    }

    if (data.description !== undefined) {
      updateData.description = data.description;
    }

    if (data.location !== undefined) {
      updateData.location = data.location.trim();
    }

    if (data.startAt !== undefined) {
      const date = new Date(data.startAt);

      if (Number.isNaN(date.getTime())) {
        throw new BadRequestException('Invalid start date');
      }

      updateData.startAt = date;
    }

    if (data.endAt !== undefined) {
      const date = new Date(data.endAt);

      if (Number.isNaN(date.getTime())) {
        throw new BadRequestException('Invalid end date');
      }

      updateData.endAt = date;
    }

    const finalStart = updateData.startAt ?? event.startAt;
    const finalEnd = updateData.endAt ?? event.endAt;

    if (finalEnd <= finalStart) {
      throw new BadRequestException(
        'Event end date must be after its start date',
      );
    }

    return this.prisma.event.update({
      where: { id: eventId },
      data: updateData,
    });
  }

  // -------------------------------------------------------
// PUBLIC-SAFE EVENT ATTENDEES
// -------------------------------------------------------

async getAttendees(user: JwtUser, eventId: string) {
  const event = await this.findEvent(eventId);

  // Allow members of the same institution to see attendees.
  // Keep other institutions restricted.
  this.assertSameInstitution(user, event);

  const attendees = await this.prisma.rsvp.findMany({
    where: {
      eventId,
    },
    include: {
      user: {
        select: {
          id: true,
          name: true,
          avatarUrl: true,
          role: true,
        },
      },
    },
    orderBy: {
      createdAt: 'desc',
    },
  });

  return attendees.map((registration) => ({
    name: registration.fullName ?? registration.user.name ?? '',
    avatarUrl: registration.user.avatarUrl,
    role: registration.user.role,
    isMe: registration.userId === user.id,
  }));
}

  // -------------------------------------------------------
  // DELETE EVENT
  // -------------------------------------------------------

  async delete(user: JwtUser, eventId: string) {
    const event = await this.findEvent(eventId);

    await this.assertCanManage(user, event);

    await this.prisma.event.delete({
      where: { id: eventId },
    });

    return {
      success: true,
      message: 'Event deleted successfully',
    };
  }
}