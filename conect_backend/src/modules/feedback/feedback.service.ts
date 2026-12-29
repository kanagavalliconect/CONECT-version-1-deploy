import {
  BadRequestException,
  ForbiddenException,
  Injectable,
  NotFoundException,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

const ADMIN = 'ADMIN';
const TEACHER = 'TEACHER';
const STUDENT = 'STUDENT';
const PARENT = 'PARENT';
const statuses = ['NEW', 'UNDER_REVIEW', 'RESOLVED', 'REJECTED'];
const recipientRoles: Record<string, string[]> = {
  ADMIN: ['TEACHER', 'STUDENT', 'PARENT'],
  SUPER_ADMIN: ['TEACHER', 'STUDENT', 'PARENT'],
  TEACHER: ['ADMIN', 'STUDENT', 'PARENT'],
  STUDENT: ['ADMIN', 'TEACHER'],
  PARENT: ['ADMIN', 'TEACHER'],
};

@Injectable()
export class FeedbackService {
  constructor(private readonly prisma: PrismaService) {}

  private isAdmin(user: JwtUser) { return user.role === ADMIN || user.role === 'SUPER_ADMIN'; }

  private async visibleWhere(user: JwtUser) {
    const base: any = { schoolId: user.schoolId };
    if (this.isAdmin(user)) return base;
    if (user.role === TEACHER) {
      return { ...base, OR: [{ assignedToId: user.id }, { submittedById: user.id }, { recipientId: user.id }] };
    }
    if (user.role === STUDENT) return { ...base, OR: [{ submittedById: user.id }, { recipientId: user.id }] };
    if (user.role === PARENT) {
      const links = await this.prisma.parentChild.findMany({
        where: { parentId: user.id }, select: { childId: true },
      });
      const childIds = links.map((link) => link.childId);
      const students = await this.prisma.studentProfile.findMany({
        where: { schoolId: user.schoolId, userId: { in: childIds } },
        select: { id: true },
      });
      return { ...base, OR: [{ submittedById: user.id }, { recipientId: user.id }, { relatedStudentId: { in: students.map((s) => s.id) } }] };
    }
    throw new ForbiddenException('Feedback is not available for this role');
  }

  private async canSee(user: JwtUser, item: any) {
    if (item.schoolId !== user.schoolId) return false;
    if (this.isAdmin(user)) return true;
    if (user.role === TEACHER) {
      return item.assignedToId === user.id || item.submittedById === user.id || item.recipientId === user.id;
    }
    if (user.role === STUDENT) return item.submittedById === user.id || item.recipientId === user.id;
    if (user.role === PARENT) {
      if (item.submittedById === user.id || item.recipientId === user.id) return true;
      if (!item.relatedStudent?.userId) return false;
      const link = await this.prisma.parentChild.findFirst({
        where: { parentId: user.id, childId: item.relatedStudent.userId }, select: { id: true },
      });
      return !!link;
    }
    return false;
  }

  private shape(item: any, user: JwtUser) {
    const canSeeIdentity = this.isAdmin(user) || item.submittedById === user.id;
    // Do not leak the submitter's database id (or linked student identity)
    // through the otherwise useful record fields for anonymous submissions.
    const { submittedById, ...record } = item;
    return {
      ...record,
      ...(item.anonymous && !canSeeIdentity ? {} : { submittedById }),
      submittedBy: item.anonymous && !canSeeIdentity
        ? null
        : { id: item.submittedBy.id, name: item.submittedBy.name, role: item.submittedBy.role },
      messages: (item.messages ?? []).filter((message: any) => !message.internal || this.isAdmin(user)),
      student: item.relatedStudent && !(item.anonymous && !canSeeIdentity)
        ? { id: item.relatedStudent.id, name: item.relatedStudent.user.name }
        : null,
    };
  }

  async children(user: JwtUser) {
    if (user.role !== PARENT) throw new ForbiddenException('Only parents can view linked children.');
    const links = await this.prisma.parentChild.findMany({
      where: { parentId: user.id, child: { schoolId: user.schoolId, studentProfile: { is: { schoolId: user.schoolId, status: 'ACTIVE' } } } },
      select: { child: { select: { id: true, name: true, studentProfile: { select: { id: true, classRoom: { select: { name: true, section: true } } } } } } },
      orderBy: { child: { name: 'asc' } },
    });
    return links.map(({ child }) => ({
      userId: child.id,
      studentId: child.studentProfile?.id,
      name: child.name,
      class: child.studentProfile?.classRoom ? `${child.studentProfile.classRoom.name} ${child.studentProfile.classRoom.section}` : '',
    }));
  }

  async list(user: JwtUser, query: any) {
    const where: any = await this.visibleWhere(user);
    if (query.status && statuses.includes(String(query.status).toUpperCase())) where.status = String(query.status).toUpperCase();
    if (query.category) where.category = { equals: String(query.category), mode: 'insensitive' };
    if (query.role && this.isAdmin(user)) where.submittedByRole = String(query.role).toUpperCase();
    if (query.from || query.to) {
      const from = query.from ? new Date(String(query.from)) : undefined;
      const to = query.to ? new Date(String(query.to)) : undefined;
      if ((from && Number.isNaN(from.getTime())) || (to && Number.isNaN(to.getTime()))) {
        throw new BadRequestException('Invalid feedback date range.');
      }
      where.createdAt = {
        ...(from ? { gte: from } : {}),
        ...(to ? { lte: to } : {}),
      };
    }
    if (query.search) {
      const search = String(query.search).trim();
      where.AND = [...(where.AND ?? []), { OR: [
        { subject: { contains: search, mode: 'insensitive' } },
        { description: { contains: search, mode: 'insensitive' } },
      ] }];
    }
    const take = Math.min(Math.max(Number(query.limit) || 30, 1), 100);
    const skip = Math.max(Number(query.offset) || 0, 0);
    const [items, total] = await Promise.all([
      this.prisma.schoolFeedback.findMany({
        where, take, skip, orderBy: { createdAt: 'desc' },
        include: { submittedBy: { select: { id: true, name: true, role: true } },
          relatedStudent: { include: { user: { select: { name: true } } } },
          assignedTo: { select: { id: true, name: true } },
          recipient: { select: { id: true, name: true, role: true } },
          messages: { orderBy: { createdAt: 'asc' }, include: { author: { select: { id: true, name: true, role: true } } } },
          history: { orderBy: { createdAt: 'desc' }, include: { actor: { select: { name: true } } } } },
      }),
      this.prisma.schoolFeedback.count({ where }),
    ]);
    return { items: items.map((item) => this.shape(item, user)), total, limit: take, offset: skip };
  }

  async stats(user: JwtUser) {
    const where: any = await this.visibleWhere(user);
    const [total, fresh, review, resolved, avg] = await Promise.all([
      this.prisma.schoolFeedback.count({ where }),
      this.prisma.schoolFeedback.count({ where: { ...where, status: 'NEW' } }),
      this.prisma.schoolFeedback.count({ where: { ...where, status: 'UNDER_REVIEW' } }),
      this.prisma.schoolFeedback.count({ where: { ...where, status: 'RESOLVED' } }),
      this.prisma.schoolFeedback.aggregate({ where: { ...where, rating: { not: null } }, _avg: { rating: true } }),
    ]);
    return { total, new: fresh, underReview: review, resolved, averageRating: avg._avg.rating ?? 0 };
  }

  async analytics(user: JwtUser, query: any = {}) {
    if (!this.isAdmin(user)) throw new ForbiddenException('Only school admins can view feedback analytics.');
    const from = query.from ? new Date(String(query.from)) : undefined;
    const to = query.to ? new Date(String(query.to)) : undefined;
    if ((from && Number.isNaN(from.getTime())) || (to && Number.isNaN(to.getTime()))) {
      throw new BadRequestException('Invalid analytics date range.');
    }
    const categories = await this.prisma.schoolFeedback.groupBy({
      by: ['category'],
      where: { schoolId: user.schoolId, ...(from || to ? { createdAt: { ...(from ? { gte: from } : {}), ...(to ? { lte: to } : {}) } } : {}) },
      _count: { id: true },
      orderBy: { _count: { id: 'desc' } },
    });
    return categories.map((item) => ({ category: item.category, count: item._count.id }));
  }

  async staff(user: JwtUser) {
    if (!this.isAdmin(user)) throw new ForbiddenException('Only school admins can assign feedback.');
    return this.prisma.user.findMany({
      where: { schoolId: user.schoolId, role: { in: ['ADMIN', 'TEACHER', 'STAFF'] } },
      select: { id: true, name: true, role: true },
      orderBy: { name: 'asc' },
    });
  }

  async recipients(user: JwtUser, requestedRole: string) {
    const role = String(requestedRole ?? '').toUpperCase();
    if (!(recipientRoles[user.role] ?? []).includes(role)) {
      throw new BadRequestException('That recipient role is not allowed for your account.');
    }
    const activeStudents = role === STUDENT
      ? { studentProfile: { is: { schoolId: user.schoolId, status: 'ACTIVE' } } }
      : {};
    return this.prisma.user.findMany({
      where: { schoolId: user.schoolId, role: role as any, ...activeStudents },
      select: { id: true, name: true, role: true },
      orderBy: { name: 'asc' },
    });
  }

  async create(user: JwtUser, body: any) {
    const category = String(body.category ?? '').trim();
    const subject = String(body.subject ?? '').trim();
    const description = String(body.description ?? '').trim();
    const recipientId = String(body.recipientId ?? '').trim();
    const rating = body.rating == null ? null : Number(body.rating);
    if (!category || category.length > 80 || !subject || subject.length > 160 || description.length < 8 || description.length > 8000 || !recipientId) {
      throw new BadRequestException('Choose a recipient and enter a category, subject, and feedback between 8 and 8000 characters.');
    }
    if (rating != null && (!Number.isInteger(rating) || rating < 1 || rating > 5)) throw new BadRequestException('Rating must be between 1 and 5.');
    const recipient = await this.prisma.user.findFirst({ where: { id: recipientId, schoolId: user.schoolId } });
    if (!recipient || !(recipientRoles[user.role] ?? []).includes(recipient.role)) {
      throw new BadRequestException('Choose an allowed recipient from your school.');
    }
    let studentId: string | null = null;
    if (user.role === STUDENT) {
      const student = await this.prisma.studentProfile.findUnique({ where: { userId: user.id }, select: { id: true, schoolId: true } });
      if (!student || student.schoolId !== user.schoolId) throw new ForbiddenException('Student profile is missing.');
      studentId = student.id;
    } else if (user.role === PARENT && body.relatedStudentId) {
      const student = await this.prisma.studentProfile.findFirst({ where: { id: String(body.relatedStudentId), schoolId: user.schoolId }, select: { id: true, userId: true } });
      const link = student ? await this.prisma.parentChild.findFirst({ where: { parentId: user.id, childId: student.userId }, select: { id: true } }) : null;
      if (!student || !link) throw new ForbiddenException('That student is not linked to your parent account.');
      studentId = student.id;
    }
    const assignedToId = body.assignedToId ? String(body.assignedToId) : null;
    if (assignedToId) {
      if (!this.isAdmin(user)) throw new ForbiddenException('Only school admins can assign feedback.');
      const staff = await this.prisma.user.findFirst({ where: { id: assignedToId, schoolId: user.schoolId, role: { in: ['TEACHER', 'ADMIN', 'STAFF'] } }, select: { id: true } });
      if (!staff) throw new BadRequestException('Choose a staff member from this school.');
    }
    const item = await this.prisma.schoolFeedback.create({
      data: { schoolId: user.schoolId, submittedById: user.id, submittedByRole: user.role,
        relatedStudentId: studentId, assignedToId, recipientId, category, subject, description, rating,
        anonymous: body.anonymous === true,
        priority: ['LOW', 'NORMAL', 'HIGH', 'URGENT'].includes(String(body.priority).toUpperCase()) ? String(body.priority).toUpperCase() : 'NORMAL' },
    });
    await this.prisma.schoolFeedbackHistory.create({ data: { feedbackId: item.id, actorId: user.id, action: 'CREATED' } });
    return this.get(user, item.id);
  }

  async get(user: JwtUser, id: string) {
    const item = await this.prisma.schoolFeedback.findFirst({ where: { id, schoolId: user.schoolId }, include: {
      submittedBy: { select: { id: true, name: true, role: true } },
      relatedStudent: { include: { user: { select: { name: true } } } },
      assignedTo: { select: { id: true, name: true } },
      recipient: { select: { id: true, name: true, role: true } },
      messages: { orderBy: { createdAt: 'asc' }, include: { author: { select: { id: true, name: true, role: true } } } },
      history: { orderBy: { createdAt: 'desc' }, include: { actor: { select: { name: true } } } },
    } });
    if (!item || !(await this.canSee(user, item))) throw new NotFoundException('Feedback not found.');
    return this.shape(item, user);
  }

  async update(user: JwtUser, id: string, body: any) {
    if (!this.isAdmin(user) && user.role !== TEACHER) throw new ForbiddenException('Only school staff can manage feedback.');
    const item = await this.prisma.schoolFeedback.findFirst({ where: { id, schoolId: user.schoolId }, select: { id: true, assignedToId: true, recipientId: true } });
    if (!item) throw new NotFoundException('Feedback not found.');
    if (!this.isAdmin(user) && item.assignedToId !== user.id && item.recipientId !== user.id) throw new NotFoundException('Feedback not found.');
    const data: any = {};
    if (body.status !== undefined) {
      const status = String(body.status).toUpperCase();
      if (!statuses.includes(status)) throw new BadRequestException('Invalid feedback status.');
      if (!this.isAdmin(user) && status !== 'UNDER_REVIEW') throw new ForbiddenException('Teachers can only mark assigned feedback as under review.');
      data.status = status;
    }
    if (body.priority !== undefined && this.isAdmin(user)) {
      const priority = String(body.priority).toUpperCase();
      if (!['LOW', 'NORMAL', 'HIGH', 'URGENT'].includes(priority)) throw new BadRequestException('Invalid priority.');
      data.priority = priority;
    }
    if (body.assignedToId !== undefined && this.isAdmin(user)) {
      if (body.assignedToId == null || body.assignedToId === '') data.assignedToId = null;
      else {
        const assignee = await this.prisma.user.findFirst({ where: { id: String(body.assignedToId), schoolId: user.schoolId, role: { in: ['TEACHER', 'ADMIN', 'STAFF'] } }, select: { id: true } });
        if (!assignee) throw new BadRequestException('Choose a staff member from this school.');
        data.assignedToId = assignee.id;
      }
    }
    if (!Object.keys(data).length) throw new BadRequestException('No changes supplied.');
    await this.prisma.schoolFeedback.update({ where: { id }, data });
    await this.prisma.schoolFeedbackHistory.create({ data: { feedbackId: id, actorId: user.id, action: 'UPDATED', details: JSON.stringify(data) } });
    return this.get(user, id);
  }

  async message(user: JwtUser, id: string, body: any) {
    const item = await this.prisma.schoolFeedback.findFirst({ where: { id, schoolId: user.schoolId }, include: { relatedStudent: { select: { userId: true } } } });
    if (!item || !(await this.canSee(user, item))) throw new NotFoundException('Feedback not found.');
    const text = String(body.body ?? '').trim();
    if (text.length < 1 || text.length > 4000) throw new BadRequestException('Reply must contain 1 to 4000 characters.');
    const internal = body.internal === true;
    if (internal && !this.isAdmin(user)) throw new ForbiddenException('Only admins can add internal notes.');
    await this.prisma.schoolFeedbackMessage.create({ data: { feedbackId: id, authorId: user.id, body: text, internal } });
    await this.prisma.schoolFeedbackHistory.create({ data: { feedbackId: id, actorId: user.id, action: internal ? 'INTERNAL_NOTE' : 'REPLIED' } });
    if (this.isAdmin(user) && item.status === 'NEW') await this.prisma.schoolFeedback.update({ where: { id }, data: { status: 'UNDER_REVIEW' } });
    return this.get(user, id);
  }
}
