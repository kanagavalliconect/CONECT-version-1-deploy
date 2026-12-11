import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { AnnouncementCategory, Audience, EventType } from '@prisma/client';

const CATEGORIES = new Set(Object.values(AnnouncementCategory));
const AUDIENCES = new Set(Object.values(Audience));
const EVENT_TYPES = new Set(Object.values(EventType));

const STUDENT_ROLES = ['COLLEGE_STUDENT', 'STUDENT'];
const TEACHER_ROLES = ['COLLEGE_FACULTY', 'TEACHER'];
const STAFF_ROLES = ['COLLEGE_FACULTY', 'COLLEGE_ADMIN', 'TEACHER', 'ADMIN'];

@Injectable()
export class NotificationsService {
  constructor(private prisma: PrismaService) {}

  private resolveCollege(user: JwtUser, override?: string): string {
    if (user.role === 'SUPER_ADMIN') {
      if (!override) {
        throw new BadRequestException(
          'overrideCollegeId is required for super admin',
        );
      }
      return override;
    }
    if (override && user.collegeId && override !== user.collegeId) {
      throw new ForbiddenException('Not your college');
    }
    if (!user.collegeId) throw new ForbiddenException('No college assigned');
    return user.collegeId;
  }

  private str(v: any): string | null {
    if (v === undefined || v === null) return null;
    const s = String(v).trim();
    return s === '' ? null : s;
  }

  // ── Announcements ──────────────────────────────────────
  async createAnnouncement(user: JwtUser, body: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const title = this.str(body.title);
    const message = this.str(body.message);
    if (!title || !message) {
      throw new BadRequestException('title and message are required');
    }
    const category = (this.str(body.category) ?? 'GENERAL').toUpperCase();
    if (!CATEGORIES.has(category as AnnouncementCategory)) {
      throw new BadRequestException(`Invalid category "${category}"`);
    }
    const audience = (this.str(body.audience) ?? 'ALL').toUpperCase();
    if (!AUDIENCES.has(audience as Audience)) {
      throw new BadRequestException(`Invalid audience "${audience}"`);
    }

    const announcement = await this.prisma.announcement.create({
      data: {
        collegeId,
        title,
        message,
        category: category as AnnouncementCategory,
        audience: audience as Audience,
        departmentId: this.str(body.departmentId),
        courseId: this.str(body.courseId),
        priority: this.str(body.priority) ?? 'NORMAL',
        attachmentUrl: this.str(body.attachmentUrl),
        createdBy: user.id,
      },
    });

    await this.fanOut(
      collegeId,
      announcement.id,
      title,
      message,
      category as AnnouncementCategory,
      audience as Audience,
      this.str(body.departmentId),
      this.str(body.courseId),
    );

    return announcement;
  }

  private async fanOut(
    collegeId: string,
    announcementId: string,
    title: string,
    message: string,
    category: AnnouncementCategory,
    audience: Audience,
    departmentId: string | null,
    courseId: string | null,
  ) {
    const roleFilter: any = {};
    if (audience === 'STUDENT') roleFilter.in = STUDENT_ROLES;
    else if (audience === 'TEACHER') roleFilter.in = TEACHER_ROLES;
    else if (audience === 'STAFF') roleFilter.in = STAFF_ROLES;

    const users = await this.prisma.user.findMany({
      where: {
        collegeId,
        isActive: true,
        ...(audience === 'ALL' ? {} : { role: roleFilter }),
      },
      select: {
        id: true,
        student: { select: { departmentId: true, courseId: true } },
        staff: { select: { departmentId: true } },
      },
    });

    const recipients = users.filter((u) => {
      if (!departmentId && !courseId) return true;
      const dep = u.student?.departmentId ?? u.staff?.departmentId ?? null;
      const crs = u.student?.courseId ?? null;
      if (departmentId && dep !== departmentId) return false;
      if (courseId && crs !== courseId) return false;
      return true;
    });

    if (recipients.length === 0) return;

    await this.prisma.notification.createMany({
      data: recipients.map((u) => ({
        collegeId,
        userId: u.id,
        title,
        message,
        category,
        announcementId,
      })),
    });
  }

  async listAnnouncements(user: JwtUser, query: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const where: any = { collegeId };
    if (query.category) where.category = query.category;
    if (query.audience) where.audience = query.audience;
    const items = await this.prisma.announcement.findMany({
      where,
      orderBy: { createdAt: 'desc' },
      take: Math.min(Math.max(parseInt(query.take) || 50, 1), 100),
    });
    return { data: items };
  }

  async removeAnnouncement(user: JwtUser, id: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const a = await this.prisma.announcement.findUnique({ where: { id } });
    if (!a) throw new NotFoundException('Announcement not found');
    if (a.collegeId !== collegeId) {
      throw new ForbiddenException('Not your college');
    }
    await this.prisma.notification.deleteMany({
      where: { announcementId: id },
    });
    await this.prisma.announcement.delete({ where: { id } });
    return { success: true, message: 'Announcement deleted' };
  }

  // ── Notifications (self) ───────────────────────────────
  async listMine(user: JwtUser, query: any) {
    const where: any = { userId: user.id };
    if (query.unread === 'true') where.isRead = false;
    const page = Math.max(parseInt(query.page) || 1, 1);
    const take = Math.min(Math.max(parseInt(query.take) || 20, 1), 100);
    const [data, total] = await Promise.all([
      this.prisma.notification.findMany({
        where,
        orderBy: { createdAt: 'desc' },
        skip: (page - 1) * take,
        take,
      }),
      this.prisma.notification.count({ where }),
    ]);
    return {
      data,
      meta: {
        total,
        page,
        take,
        totalPages: Math.ceil(total / take),
        hasNext: page * take < total,
        hasPrev: page > 1,
      },
    };
  }

  async unreadCount(user: JwtUser) {
    const count = await this.prisma.notification.count({
      where: { userId: user.id, isRead: false },
    });
    return { count };
  }

  async markRead(user: JwtUser, id: string) {
    const n = await this.prisma.notification.findUnique({ where: { id } });
    if (!n) throw new NotFoundException('Notification not found');
    if (n.userId !== user.id)
      throw new ForbiddenException('Not your notification');
    await this.prisma.notification.update({
      where: { id },
      data: { isRead: true, readAt: new Date() },
    });
    return { success: true };
  }

  async markAllRead(user: JwtUser) {
    await this.prisma.notification.updateMany({
      where: { userId: user.id, isRead: false },
      data: { isRead: true, readAt: new Date() },
    });
    return { success: true };
  }

  // ── Events ─────────────────────────────────────────────
  async createEvent(user: JwtUser, body: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const title = this.str(body.title);
    const venue = this.str(body.venue);
    const startAt = this.str(body.startAt);
    if (!title || !venue || !startAt) {
      throw new BadRequestException('title, venue and startAt are required');
    }
    const eventType = (this.str(body.eventType) ?? 'ACADEMIC').toUpperCase();
    if (!EVENT_TYPES.has(eventType as EventType)) {
      throw new BadRequestException(`Invalid eventType "${eventType}"`);
    }
    const audience = (this.str(body.audience) ?? 'ALL').toUpperCase();
    if (!AUDIENCES.has(audience as Audience)) {
      throw new BadRequestException(`Invalid audience "${audience}"`);
    }
    return this.prisma.campusEvent.create({
      data: {
        collegeId,
        title,
        description: this.str(body.description),
        eventType: eventType as EventType,
        startAt: new Date(startAt),
        endAt: this.str(body.endAt) ? new Date(this.str(body.endAt)!) : null,
        venue,
        audience: audience as Audience,
        departmentId: this.str(body.departmentId),
        courseId: this.str(body.courseId),
        imageUrl: this.str(body.imageUrl),
        createdBy: user.id,
      },
    });
  }

  async listEvents(user: JwtUser, query: any, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const where: any = { collegeId };
    if (query.eventType) where.eventType = query.eventType;
    const items = await this.prisma.campusEvent.findMany({
      where,
      orderBy: { startAt: 'desc' },
      take: Math.min(Math.max(parseInt(query.take) || 50, 1), 100),
    });
    return { data: items };
  }

  async removeEvent(user: JwtUser, id: string, override?: string) {
    const collegeId = this.resolveCollege(user, override);
    const e = await this.prisma.campusEvent.findUnique({ where: { id } });
    if (!e) throw new NotFoundException('Event not found');
    if (e.collegeId !== collegeId) {
      throw new ForbiddenException('Not your college');
    }
    await this.prisma.campusEvent.delete({ where: { id } });
    return { success: true, message: 'Event deleted' };
  }
}
