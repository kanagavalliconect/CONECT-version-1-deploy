import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { NotificationsService } from '../notifications/notifications.service';

const ADMIN = ['ADMIN', 'SUPER_ADMIN'];
const QUESTION_TYPES = ['SHORT_TEXT', 'LONG_TEXT', 'NUMBER', 'EMAIL', 'PHONE', 'DATE', 'TIME', 'DROPDOWN', 'MULTIPLE_CHOICE', 'SINGLE_CHOICE', 'CHECKBOXES', 'YES_NO', 'FILE', 'IMAGE', 'RATING', 'LINEAR_SCALE', 'SIGNATURE', 'SECTION', 'PARAGRAPH'];

@Injectable()
export class DigitalFormsService {
  constructor(private readonly prisma: PrismaService, private readonly notifications: NotificationsService) {}
  private admin(user: JwtUser) { return ADMIN.includes(user.role); }

  private async notifyAudience(form: any, actorId: string, type: string, title: string, message: string) {
    const recipients = new Set<string>(form.targetUserIds ?? []);
    const classIds: string[] = form.classRoomIds ?? [];
    const roles: string[] = form.targetRoles ?? [];
    if (roles.includes('STUDENT')) {
      const students = await this.prisma.studentProfile.findMany({ where: { schoolId: form.schoolId, status: 'ACTIVE', ...(classIds.length ? { classRoomId: { in: classIds } } : {}) }, select: { userId: true }, take: 5000 });
      students.forEach(student => recipients.add(student.userId));
    }
    if (roles.includes('TEACHER')) {
      const teachers = await this.prisma.user.findMany({ where: { schoolId: form.schoolId, role: 'TEACHER', status: 'ACTIVE', ...(classIds.length ? { classTeacherOf: { some: { id: { in: classIds } } } } : {}) }, select: { id: true }, take: 1000 });
      teachers.forEach(teacher => recipients.add(teacher.id));
    }
    if (roles.includes('PARENT')) {
      const links = await this.prisma.parentChild.findMany({ where: { child: { schoolId: form.schoolId, studentProfile: { is: { schoolId: form.schoolId, status: 'ACTIVE', ...(classIds.length ? { classRoomId: { in: classIds } } : {}) } } } }, select: { parentId: true }, take: 5000 });
      links.forEach(link => recipients.add(link.parentId));
    }
    await this.notifications.createNotifications([...recipients], { actorId, type, title, message, entityId: form.id, entityType: 'DigitalForm' });
  }

  private async audienceWhere(user: JwtUser) {
    if (this.admin(user)) return {};
    const where: any = {};
    if (user.role === 'TEACHER') {
      const classes = await this.prisma.classRoom.findMany({ where: { schoolId: user.schoolId, classTeacherId: user.id }, select: { id: true } });
      where.OR = [{ createdById: user.id }, ...(classes.length ? [{ classRoomIds: { hasSome: classes.map(x => x.id) } }] : []), { targetUserIds: { has: user.id } }];
    } else if (user.role === 'STUDENT') {
      const student = await this.prisma.studentProfile.findFirst({ where: { userId: user.id, schoolId: user.schoolId }, select: { classRoomId: true } });
      where.OR = [{ targetUserIds: { has: user.id } }, ...(student?.classRoomId ? [{ targetRoles: { has: user.role }, classRoomIds: { has: student.classRoomId } }] : [])];
    } else if (user.role === 'PARENT') {
      const children = await this.prisma.parentChild.findMany({ where: { parentId: user.id, child: { schoolId: user.schoolId } }, select: { childId: true } });
      const ids = children.map(row => row.childId);
      const students = ids.length ? await this.prisma.studentProfile.findMany({ where: { userId: { in: ids }, schoolId: user.schoolId }, select: { classRoomId: true } }) : [];
      const classes = [...new Set(students.map(s => s.classRoomId).filter(Boolean))] as string[];
      where.OR = [{ targetUserIds: { has: user.id } }, { targetUserIds: { hasSome: ids } }, ...(classes.length ? [{ targetRoles: { has: user.role }, classRoomIds: { hasSome: classes } }] : [])];
    }
    return where;
  }

  private async getVisible(user: JwtUser, id: string, forManage = false) {
    const form = await this.prisma.digitalForm.findFirst({ where: { id, schoolId: user.schoolId }, include: { createdBy: { select: { id: true, name: true } } } });
    if (!form) throw new NotFoundException('Form not found.');
    if (forManage) {
      if (this.admin(user)) return form;
      if (user.role === 'TEACHER' && form.createdById === user.id) return form;
      throw new ForbiddenException('You do not have permission to manage this form.');
    }
    if (this.admin(user) || (user.role === 'TEACHER' && form.createdById === user.id)) return form;
    if (['STUDENT', 'PARENT'].includes(user.role) && form.status !== 'PUBLISHED') throw new NotFoundException('Form not found.');
    const visible = await this.prisma.digitalForm.findFirst({ where: { id, schoolId: user.schoolId, ...await this.audienceWhere(user) } });
    if (!visible) throw new NotFoundException('Form not found.');
    return form;
  }

  private validateBody(body: any) {
    const title = String(body.title ?? '').trim();
    if (!title || title.length > 180) throw new BadRequestException('Enter a form title (up to 180 characters).');
    const questions = Array.isArray(body.questions) ? body.questions : [];
    if (questions.length > 100) throw new BadRequestException('A form can contain at most 100 questions.');
    for (const q of questions) {
      if (!q || !QUESTION_TYPES.includes(String(q.type).toUpperCase()) || !String(q.title ?? '').trim()) throw new BadRequestException('Each form question needs a supported type and title.');
      if (['DROPDOWN', 'MULTIPLE_CHOICE', 'SINGLE_CHOICE', 'CHECKBOXES'].includes(String(q.type).toUpperCase()) && (!Array.isArray(q.options) || !q.options.length)) throw new BadRequestException(`Add at least one option for “${q.title}”.`);
    }
    const roles: string[] = Array.isArray(body.targetRoles)
      ? [...new Set<string>((body.targetRoles as any[]).map((role) => String(role).toUpperCase()))]
      : [];
    if (roles.some((r: string) => !['STUDENT', 'PARENT', 'TEACHER'].includes(r))) throw new BadRequestException('Choose valid form audiences.');
    const deadline = body.deadline ? new Date(body.deadline) : null;
    const startsAt = body.startsAt ? new Date(body.startsAt) : null;
    if ((deadline && Number.isNaN(deadline.getTime())) || (startsAt && Number.isNaN(startsAt.getTime()))) throw new BadRequestException('Choose valid form dates.');
    if (deadline && startsAt && deadline < startsAt) throw new BadRequestException('The deadline must be after the start date.');
    return { title, questions, targetRoles: roles, startsAt, deadline };
  }

  async options(user: JwtUser) {
    const [classes, children] = await Promise.all([
      this.prisma.classRoom.findMany({ where: { schoolId: user.schoolId, ...(user.role === 'TEACHER' ? { classTeacherId: user.id } : {}) }, select: { id: true, name: true, section: true, academicYear: true }, orderBy: [{ name: 'asc' }, { section: 'asc' }] }),
      user.role === 'PARENT' ? this.prisma.parentChild.findMany({ where: { parentId: user.id, child: { schoolId: user.schoolId } }, select: { child: { select: { id: true, name: true } } }, orderBy: { child: { name: 'asc' } } }) : Promise.resolve([]),
    ]);
    return { classes, children: children.map(row => row.child), academicYear: (await this.prisma.school.findUnique({ where: { id: user.schoolId }, select: { academicYear: true } }))?.academicYear };
  }

  async dashboard(user: JwtUser) {
    const forms = await this.list(user, {});
    const all = forms.items;
    const ids = all.map((f: any) => f.id);
    const counts = ids.length ? await this.prisma.digitalFormSubmission.groupBy({ by: ['formId', 'status'], where: { schoolId: user.schoolId, formId: { in: ids } }, _count: { _all: true } }) : [];
    const submissions = counts.reduce((sum, row) => sum + row._count._all, 0);
    const pending = counts.filter(row => row.status === 'SUBMITTED' || row.status === 'UNDER_REVIEW').reduce((sum, row) => sum + row._count._all, 0);
    let completed = 0;
    if (['STUDENT', 'PARENT'].includes(user.role) && ids.length) {
      const studentIds = user.role === 'STUDENT'
        ? [user.id]
        : (await this.prisma.parentChild.findMany({ where: { parentId: user.id }, select: { childId: true } })).map(row => row.childId);
      completed = await this.prisma.digitalFormSubmission.count({ where: { schoolId: user.schoolId, formId: { in: ids }, OR: [{ submittedById: user.id }, ...(studentIds.length ? [{ studentId: { in: studentIds } }] : [])] } });
    }
    return { totalForms: all.length, published: all.filter((f: any) => f.status === 'PUBLISHED').length, drafts: all.filter((f: any) => f.status === 'DRAFT').length, active: all.filter((f: any) => f.status === 'PUBLISHED' && (!f.deadline || new Date(f.deadline) >= new Date())).length, closed: all.filter((f: any) => f.status === 'CLOSED' || (f.deadline && new Date(f.deadline) < new Date())).length, totalSubmissions: submissions, pendingSubmissions: pending, completedForms: completed, pendingForms: Math.max(all.length - completed, 0), forms: all.slice(0, 8) };
  }

  async list(user: JwtUser, query: any) {
    const audience = await this.audienceWhere(user);
    const where: any = { schoolId: user.schoolId, ...audience };
    if (user.role === 'ADMIN' || user.role === 'SUPER_ADMIN') delete where.OR;
    if (['STUDENT', 'PARENT'].includes(user.role)) where.status = 'PUBLISHED';
    else if (query.status && query.status !== 'ALL') where.status = String(query.status).toUpperCase();
    if (query.search) where.title = { contains: String(query.search).trim(), mode: 'insensitive' };
    const forms = await this.prisma.digitalForm.findMany({ where, orderBy: { updatedAt: 'desc' }, take: 100, include: { createdBy: { select: { id: true, name: true } }, _count: { select: { submissions: true } } } });
    return { items: forms, total: forms.length };
  }

  async create(user: JwtUser, body: any) {
    if (!['ADMIN', 'SUPER_ADMIN', 'TEACHER'].includes(user.role)) throw new ForbiddenException('Only administrators and teachers can create forms.');
    const value = this.validateBody(body);
    let classRoomIds: string[] = Array.isArray(body.classRoomIds) ? [...new Set<string>((body.classRoomIds as any[]).map(item => String(item)))] : [];
    if (user.role === 'TEACHER' && !classRoomIds.length) {
      classRoomIds = (await this.prisma.classRoom.findMany({ where: { schoolId: user.schoolId, classTeacherId: user.id }, select: { id: true } })).map(row => row.id);
      if (!classRoomIds.length) throw new ForbiddenException('You need an assigned class to create a class form.');
    }
    if (classRoomIds.length) {
      const valid = await this.prisma.classRoom.count({ where: { id: { in: classRoomIds }, schoolId: user.schoolId, ...(user.role === 'TEACHER' ? { classTeacherId: user.id } : {}) } });
      if (valid !== classRoomIds.length) throw new ForbiddenException('One or more selected classes are unavailable to your account.');
    }
    const targetUserIds: string[] = Array.isArray(body.targetUserIds) ? [...new Set<string>((body.targetUserIds as any[]).map(item => String(item)))] : [];
    if (targetUserIds.length > 1000) throw new BadRequestException('A form can target at most 1,000 specific users.');
    if (targetUserIds.length && await this.prisma.user.count({ where: { id: { in: targetUserIds }, schoolId: user.schoolId, ...(value.targetRoles.length ? { role: { in: value.targetRoles as any } } : {}) } }) !== targetUserIds.length) throw new BadRequestException('Some selected recipients are invalid for this school or audience.');
    const status = body.status === 'PUBLISHED' && this.admin(user) ? 'PUBLISHED' : 'DRAFT';
    return this.prisma.digitalForm.create({ data: { schoolId: user.schoolId, createdById: user.id, title: value.title, description: String(body.description ?? '').trim() || null, category: String(body.category ?? 'General').trim().slice(0, 80) || 'General', status, targetRoles: value.targetRoles, classRoomIds, targetUserIds, questions: value.questions, allowMultiple: body.allowMultiple === true, allowEdit: body.allowEdit === true, maxResponses: body.maxResponses ? Math.min(Math.max(Number(body.maxResponses) || 0, 1), 1000000) : null, startsAt: value.startsAt, deadline: value.deadline } });
  }

  async detail(user: JwtUser, id: string) { return this.getVisible(user, id); }
  async update(user: JwtUser, id: string, body: any) {
    const form = await this.getVisible(user, id, true);
    if (form.status === 'CLOSED') throw new BadRequestException('Closed forms cannot be edited.');
    const value = this.validateBody({ ...form, ...body });
    return this.prisma.digitalForm.update({ where: { id }, data: { title: value.title, description: String(body.description ?? form.description ?? '').trim() || null, category: String(body.category ?? form.category), targetRoles: value.targetRoles, classRoomIds: Array.isArray(body.classRoomIds) ? body.classRoomIds as string[] : form.classRoomIds, targetUserIds: Array.isArray(body.targetUserIds) ? body.targetUserIds as string[] : form.targetUserIds, questions: value.questions, allowMultiple: body.allowMultiple ?? form.allowMultiple, allowEdit: body.allowEdit ?? form.allowEdit, maxResponses: body.maxResponses === undefined ? form.maxResponses : (body.maxResponses ? Number(body.maxResponses) : null), startsAt: value.startsAt, deadline: value.deadline } });
  }

  async publish(user: JwtUser, id: string) {
    const form = await this.getVisible(user, id, true);
    if (!Array.isArray(form.questions) || !(form.questions as any[]).some(q => ['SHORT_TEXT', 'LONG_TEXT', 'NUMBER', 'EMAIL', 'PHONE', 'DATE', 'TIME', 'DROPDOWN', 'MULTIPLE_CHOICE', 'SINGLE_CHOICE', 'CHECKBOXES', 'YES_NO', 'FILE', 'IMAGE', 'RATING', 'LINEAR_SCALE', 'SIGNATURE'].includes(String(q.type).toUpperCase()))) throw new BadRequestException('Add at least one answerable question before publishing.');
    if (!form.targetRoles.length && !form.targetUserIds.length) throw new BadRequestException('Choose at least one audience before publishing.');
    if (user.role === 'TEACHER') return this.prisma.digitalForm.update({ where: { id }, data: { status: 'PENDING_APPROVAL' } }).then(result => ({ ...result, approvalRequired: true }));
    const published = await this.prisma.digitalForm.update({ where: { id }, data: { status: 'PUBLISHED' } });
    await this.notifyAudience(published, user.id, 'DIGITAL_FORM_PUBLISHED', 'New digital form', `${published.title} is ready for your response.`);
    return published;
  }
  async approve(user: JwtUser, id: string, body: any) {
    if (!this.admin(user)) throw new ForbiddenException('Only administrators can approve teacher forms.');
    const form = await this.getVisible(user, id, true);
    if (form.status !== 'PENDING_APPROVAL') throw new BadRequestException('This form is not waiting for approval.');
    const updated = await this.prisma.digitalForm.update({ where: { id }, data: { status: body.approved === true ? 'PUBLISHED' : 'DRAFT' } });
    if (body.approved === true) await this.notifyAudience(updated, user.id, 'DIGITAL_FORM_PUBLISHED', 'New digital form', `${updated.title} is ready for your response.`);
    else await this.notifications.createNotification({ recipientId: form.createdById, actorId: user.id, type: 'DIGITAL_FORM_RETURNED', title: 'Form needs changes', message: `${form.title} was returned to drafts.`, entityId: form.id, entityType: 'DigitalForm' });
    return updated;
  }
  async setStatus(user: JwtUser, id: string, status: string) {
    const form = await this.getVisible(user, id, true);
    const next = String(status ?? '').toUpperCase();
    if (!['DRAFT', 'CLOSED'].includes(next)) throw new BadRequestException('Choose Draft or Closed.');
    if (next === 'DRAFT' && form.status === 'CLOSED') throw new BadRequestException('Create a duplicate to reopen a closed form.');
    return this.prisma.digitalForm.update({ where: { id }, data: { status: next } });
  }
  async duplicate(user: JwtUser, id: string) {
    const form = await this.getVisible(user, id, true);
    return this.prisma.digitalForm.create({
      data: {
        schoolId: user.schoolId,
        createdById: user.id,
        title: `${form.title} (copy)`.slice(0, 180),
        description: form.description,
        category: form.category,
        targetRoles: form.targetRoles,
        classRoomIds: form.classRoomIds,
        targetUserIds: form.targetUserIds,
        questions: form.questions === null ? Prisma.JsonNull : (form.questions as Prisma.InputJsonValue),
        allowMultiple: form.allowMultiple,
        allowEdit: form.allowEdit,
        maxResponses: form.maxResponses,
        startsAt: form.startsAt,
        deadline: form.deadline,
        status: 'DRAFT',
      },
    });
  }
  async remove(user: JwtUser, id: string) { await this.getVisible(user, id, true); await this.prisma.digitalForm.delete({ where: { id } }); return { success: true }; }

  private async validateAnswers(form: any, answers: any) {
    if (!answers || typeof answers !== 'object' || Array.isArray(answers)) throw new BadRequestException('Provide answers for this form.');
    const fields = Array.isArray(form.questions) ? form.questions : [];
    const out: Record<string, any> = {};
    for (const q of fields) {
      if (!['SHORT_TEXT', 'LONG_TEXT', 'NUMBER', 'EMAIL', 'PHONE', 'DATE', 'TIME', 'DROPDOWN', 'MULTIPLE_CHOICE', 'SINGLE_CHOICE', 'CHECKBOXES', 'YES_NO', 'FILE', 'IMAGE', 'RATING', 'LINEAR_SCALE', 'SIGNATURE'].includes(String(q.type).toUpperCase())) continue;
      const val = answers[q.id];
      if (q.required && (val === undefined || val === null || val === '' || (Array.isArray(val) && !val.length))) throw new BadRequestException(`“${q.title}” is required.`);
      if (val === undefined || val === null || val === '') continue;
      if (['DROPDOWN', 'MULTIPLE_CHOICE', 'SINGLE_CHOICE', 'CHECKBOXES'].includes(String(q.type).toUpperCase())) {
        const values = Array.isArray(val) ? val : [val];
        if (values.some(v => !(q.options ?? []).includes(v))) throw new BadRequestException(`Choose a valid option for “${q.title}”.`);
        out[q.id] = val;
      } else if (['SHORT_TEXT', 'LONG_TEXT', 'EMAIL', 'PHONE'].includes(String(q.type).toUpperCase())) {
        if (typeof val !== 'string' || val.length > 10000) throw new BadRequestException(`Enter a valid response for “${q.title}”.`);
        if (q.type === 'EMAIL' && !/^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(val)) throw new BadRequestException(`Enter a valid email for “${q.title}”.`);
        out[q.id] = val;
      } else if (q.type === 'NUMBER' || q.type === 'RATING' || q.type === 'LINEAR_SCALE') {
        const n = Number(val); if (!Number.isFinite(n)) throw new BadRequestException(`Enter a valid number for “${q.title}”.`);
        if (q.min != null && n < Number(q.min) || q.max != null && n > Number(q.max)) throw new BadRequestException(`Response for “${q.title}” is outside its allowed range.`);
        out[q.id] = n;
      } else out[q.id] = val;
    }
    return out;
  }

  async submit(user: JwtUser, id: string, body: any) {
    const form = await this.getVisible(user, id);
    if (form.status !== 'PUBLISHED' || form.startsAt && form.startsAt > new Date() || form.deadline && form.deadline < new Date()) throw new BadRequestException('This form is not accepting responses.');
    if (form.targetRoles.length && !form.targetRoles.includes(user.role) && !form.targetUserIds.includes(user.id)) throw new ForbiddenException('This form is not assigned to your account.');
    const studentId = user.role === 'STUDENT' ? user.id : user.role === 'PARENT' ? String(body.studentId ?? '') || null : null;
    if (user.role === 'PARENT' && studentId) {
      const linked = await this.prisma.parentChild.findFirst({ where: { parentId: user.id, childId: studentId, child: { schoolId: user.schoolId } } });
      if (!linked) throw new ForbiddenException('Choose a child linked to your parent account.');
    }
    const answers = await this.validateAnswers(form, body.answers);
    const count = await this.prisma.digitalFormSubmission.count({ where: { schoolId: user.schoolId, formId: id } });
    if (form.maxResponses && count >= form.maxResponses) throw new BadRequestException('This form has reached its response limit.');
    const existing = await this.prisma.digitalFormSubmission.findFirst({ where: { schoolId: user.schoolId, formId: id, submittedById: user.id, ...(studentId ? { studentId } : {}) } });
    if (existing && !form.allowMultiple) {
      if (!form.allowEdit) throw new BadRequestException('You have already submitted this form.');
      return this.prisma.digitalFormSubmission.update({ where: { id: existing.id }, data: { answers, status: 'SUBMITTED', submittedAt: new Date() } });
    }
    const submission = await this.prisma.digitalFormSubmission.create({ data: { schoolId: user.schoolId, formId: id, submittedById: user.id, studentId, answers } });
    await this.notifications.createNotification({ recipientId: form.createdById, actorId: user.id, type: 'DIGITAL_FORM_RESPONSE', title: 'New form response', message: `A response was submitted for ${form.title}.`, entityId: form.id, entityType: 'DigitalForm' });
    return submission;
  }

  async submissions(user: JwtUser, id: string) {
    const form = await this.getVisible(user, id);
    if (!this.admin(user) && !(user.role === 'TEACHER' && form.createdById === user.id)) {
      const childIds = user.role === 'PARENT'
        ? (await this.prisma.parentChild.findMany({ where: { parentId: user.id }, select: { childId: true } })).map(row => row.childId)
        : [];
      const rows = await this.prisma.digitalFormSubmission.findMany({
        where: { schoolId: user.schoolId, formId: id, OR: [{ submittedById: user.id }, ...(childIds.length ? [{ studentId: { in: childIds } }] : [])] },
        orderBy: { submittedAt: 'desc' },
      });
      return { items: rows, total: rows.length };
    }
    const rows = await this.prisma.digitalFormSubmission.findMany({ where: { schoolId: user.schoolId, formId: id }, orderBy: { submittedAt: 'desc' }, include: { submittedBy: { select: { id: true, name: true, role: true } }, reviewedBy: { select: { id: true, name: true } } } });
    return { items: rows, total: rows.length };
  }

  async review(user: JwtUser, id: string, sid: string, body: any) {
    const form = await this.getVisible(user, id, true);
    if (!this.admin(user) && form.createdById !== user.id) throw new ForbiddenException('Only the form owner or an administrator can review responses.');
    const status = String(body.status ?? '').toUpperCase();
    if (!['UNDER_REVIEW', 'APPROVED', 'REJECTED'].includes(status)) throw new BadRequestException('Choose Under Review, Approved or Rejected.');
    const submission = await this.prisma.digitalFormSubmission.findFirst({ where: { id: sid, formId: id, schoolId: user.schoolId } });
    if (!submission) throw new NotFoundException('Submission not found.');
    return this.prisma.digitalFormSubmission.update({ where: { id: sid }, data: { status, internalNote: String(body.internalNote ?? '').slice(0, 2000) || null, reviewedById: user.id, reviewedAt: new Date() } });
  }
}
