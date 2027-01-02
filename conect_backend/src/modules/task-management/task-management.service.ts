import { BadRequestException, ForbiddenException, Injectable, NotFoundException, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { PrismaService } from '../../database/prisma.service';
import { NotificationsService } from '../notifications/notifications.service';
import { feedR2Storage } from '../feeds/r2-storage.service';

const ADMIN = 'ADMIN';
const OPEN_STATUSES = ['ASSIGNED', 'ACKNOWLEDGED', 'IN_PROGRESS', 'SUBMITTED', 'UNDER_REVIEW', 'REVISION_REQUIRED'];
const TERMINAL = ['COMPLETED', 'REJECTED', 'CANCELLED'];

@Injectable()
export class TaskManagementService implements OnModuleInit, OnModuleDestroy {
  private reminderTimer?: NodeJS.Timeout;
  constructor(private readonly db: PrismaService, private readonly notifications: NotificationsService) {}
  onModuleInit() { this.reminderTimer = setInterval(() => { void this.sendReminders().catch(() => undefined); }, 60 * 60 * 1000); void this.sendReminders().catch(() => undefined); }
  onModuleDestroy() { if (this.reminderTimer) clearInterval(this.reminderTimer); }
  private async sendReminders() {
    const now = new Date(); const horizon = new Date(now.getTime() + 24 * 60 * 60 * 1000);
    const assignments = await this.db.taskAssignment.findMany({ where: { dueAt: { gt: now, lte: horizon }, status: { in: OPEN_STATUSES }, task: { enableReminder: true } }, select: { id: true, assigneeId: true, taskId: true, task: { select: { title: true, createdById: true, schoolId: true } } } });
    for (const assignment of assignments) {
      const existing = await this.db.notification.findFirst({ where: { recipientId: assignment.assigneeId, entityId: assignment.taskId, entityType: 'Task', type: 'TASK_DEADLINE_REMINDER' }, select: { id: true } });
      if (existing) continue;
      await this.notify([assignment.assigneeId], assignment.task.createdById, 'Task deadline approaching', `${assignment.task.title} is due within 24 hours.`, assignment.taskId, 'TASK_DEADLINE_REMINDER');
      await this.notifyParents([assignment.assigneeId], assignment.task.createdById, 'Task deadline approaching', `${assignment.task.title} is due within 24 hours.`, assignment.taskId, 'TASK_DEADLINE_REMINDER');
    }
    const overdue = await this.db.taskAssignment.findMany({ where: { dueAt: { lt: now }, status: { in: OPEN_STATUSES }, task: { enableReminder: true } }, select: { assigneeId: true, taskId: true, task: { select: { title: true, createdById: true } } } });
    for (const assignment of overdue) {
      const exists = await this.db.notification.findFirst({ where: { recipientId: assignment.assigneeId, entityId: assignment.taskId, entityType: 'Task', type: 'TASK_OVERDUE' }, select: { id: true } });
      if (!exists) {
        await this.notify([assignment.assigneeId], assignment.task.createdById, 'Task is overdue', `${assignment.task.title} is past its deadline.`, assignment.taskId, 'TASK_OVERDUE');
        await this.notifyParents([assignment.assigneeId], assignment.task.createdById, 'Task is overdue', `${assignment.task.title} is past its deadline.`, assignment.taskId, 'TASK_OVERDUE');
      }
    }
  }

  private admin(user: JwtUser) { if (user.role !== ADMIN) throw new ForbiddenException('Only school administrators can manage institutional tasks.'); }
  private async teacherClasses(user: JwtUser) {
    const profile = await this.db.teacherProfile.findFirst({ where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' }, select: { classRoomIds: true } });
    return profile?.classRoomIds ?? [];
  }
  private async parentChildren(user: JwtUser) {
    const links = await this.db.parentChild.findMany({ where: { parentId: user.id, child: { schoolId: user.schoolId } }, select: { childId: true, child: { select: { studentProfile: { select: { id: true, classRoomId: true } } } } } });
    return links.filter(link => link.child.studentProfile).map(link => ({ userId: link.childId, studentProfileId: link.child.studentProfile!.id, classRoomId: link.child.studentProfile!.classRoomId }));
  }
  private async scopedAssignment(user: JwtUser, id: string) {
    const row = await this.db.taskAssignment.findFirst({ where: { id, task: { schoolId: user.schoolId } }, include: { task: true, submissions: { orderBy: { submittedAt: 'desc' } } } });
    if (!row) throw new NotFoundException('Task assignment not found.');
    if (user.role === 'STUDENT' || user.role === 'STAFF') {
      if (row.assigneeId !== user.id) throw new ForbiddenException('This task is not assigned to your account.');
    } else if (user.role === 'PARENT') {
      const children = await this.parentChildren(user);
      if (!children.some(child => child.userId === row.assigneeId)) throw new ForbiddenException('This task is not assigned to one of your linked children.');
    } else if (user.role === 'TEACHER') {
      const classes = await this.teacherClasses(user);
      if (row.assigneeId !== user.id && row.task.createdById !== user.id && (!row.classRoomId || !classes.includes(row.classRoomId))) throw new ForbiddenException('This task is outside your assigned classes.');
    } else if (user.role !== ADMIN) throw new ForbiddenException('This account cannot access school tasks.');
    return row;
  }
  private async ownedTask(user: JwtUser, id: string) {
    const task = await this.db.task.findFirst({ where: { id, schoolId: user.schoolId }, include: { assignments: { include: { submissions: { orderBy: { submittedAt: 'desc' } } } }, comments: { orderBy: { createdAt: 'asc' } }, attachments: { orderBy: { createdAt: 'asc' } } } });
    if (!task) throw new NotFoundException('Task not found.');
    if (user.role !== ADMIN && task.createdById !== user.id) {
      if (user.role === 'TEACHER') {
        const classes = await this.teacherClasses(user);
        const assigned = task.assignments.some(item => item.assigneeId === user.id || (item.classRoomId && classes.includes(item.classRoomId)));
        if (!assigned) throw new ForbiddenException('This task is outside your assigned classes.');
      } else {
        const ids = user.role === 'PARENT' ? (await this.parentChildren(user)).map(row => row.userId) : [user.id];
        if (!task.assignments.some(item => ids.includes(item.assigneeId))) throw new ForbiddenException('This task is not assigned to you.');
      }
    }
    return task;
  }
  private async activity(taskId: string, actorId: string, action: string, details?: any) {
    const safeDetails = details == null ? undefined : JSON.parse(JSON.stringify(details));
    await this.db.taskActivity.create({ data: { taskId, actorId, action, details: safeDetails } });
  }
  private shiftDate(value: Date | null, rule: string) {
    if (!value) return null;
    const next = new Date(value);
    if (rule === 'DAILY') next.setDate(next.getDate() + 1);
    else if (rule === 'WEEKLY') next.setDate(next.getDate() + 7);
    else if (rule === 'MONTHLY') next.setMonth(next.getMonth() + 1);
    return next;
  }
  private async createRecurringNext(taskId: string, actorId: string) {
    const task = await this.db.task.findUnique({ where: { id: taskId }, include: { assignments: true, attachments: true } });
    if (!task || !['DAILY', 'WEEKLY', 'MONTHLY'].includes(task.recurringRule ?? '') || !task.assignments.length || task.assignments.some(item => item.status !== 'COMPLETED')) return;
    const claim = await this.db.task.updateMany({ where: { id: taskId, recurrenceNextCreatedAt: null }, data: { recurrenceNextCreatedAt: new Date() } });
    if (!claim.count) return;
    const dueAt = this.shiftDate(task.dueAt, task.recurringRule!);
    const startAt = this.shiftDate(task.startAt, task.recurringRule!);
    const next = await this.db.task.create({ data: { schoolId: task.schoolId, taskCode: `${task.taskCode}-R${Date.now().toString(36).toUpperCase()}`, title: task.title, description: task.description, category: task.category, taskType: task.taskType, priority: task.priority, status: 'ASSIGNED', subject: task.subject, academicYear: task.academicYear, classRoomIds: task.classRoomIds, startAt, dueAt, instructions: task.instructions, checklist: task.checklist ?? undefined, target: task.target ?? undefined, allowSubmission: task.allowSubmission, allowComments: task.allowComments, enableReminder: task.enableReminder, visibility: task.visibility, recurringRule: task.recurringRule, dependencyIds: task.dependencyIds, createdById: task.createdById, attachments: { create: task.attachments.map(file => ({ uploadedById: task.createdById, fileKey: file.fileKey, fileName: file.fileName, contentType: file.contentType, sizeBytes: file.sizeBytes })) }, assignments: { create: task.assignments.map(item => ({ assigneeId: item.assigneeId, studentProfileId: item.studentProfileId, classRoomId: item.classRoomId, dueAt: this.shiftDate(item.dueAt ?? task.dueAt, task.recurringRule!) })) } }, include: { assignments: true } });
    await this.activity(taskId, actorId, 'RECURRING_TASK_CREATED', { nextTaskId: next.id, nextTaskCode: next.taskCode });
    await this.activity(next.id, actorId, 'RECURRING_TASK_ASSIGNED', { sourceTaskId: taskId });
    await this.notify(next.assignments.map(item => item.assigneeId), actorId, 'Recurring task assigned', `${next.title} is due ${dueAt?.toLocaleDateString() ?? 'on its schedule'}.`, next.id);
    await this.notifyParents(next.assignments.filter(item => item.studentProfileId).map(item => item.assigneeId), actorId, 'Recurring task assigned', `${next.title} was assigned to your child.`, next.id);
  }
  private async notify(users: string[], actorId: string, title: string, message: string, entityId: string, type = 'TASK') {
    await this.notifications.createNotifications(users, { actorId, type, title, message, entityId, entityType: 'Task' });
  }
  async recipients(user: JwtUser, query: any) {
    if (!['ADMIN', 'TEACHER'].includes(user.role)) throw new ForbiddenException('Only administrators and teachers can assign tasks.');
    const classRoomIds = user.role === 'TEACHER' ? await this.teacherClasses(user) : undefined;
    const requestedClass = query.classRoomId ? String(query.classRoomId) : null;
    if (requestedClass && classRoomIds && !classRoomIds.includes(requestedClass)) throw new ForbiddenException('This class is outside your assigned classes.');
    const studentClassFilter = requestedClass ?? (classRoomIds ? { in: classRoomIds } : undefined);
    const [classRooms, students, teachers, staff] = await Promise.all([
      this.db.classRoom.findMany({ where: { schoolId: user.schoolId, ...(classRoomIds ? { id: { in: classRoomIds } } : {}) }, select: { id: true, name: true, section: true, academicYear: true }, orderBy: [{ name: 'asc' }, { section: 'asc' }] }),
      this.db.studentProfile.findMany({ where: { schoolId: user.schoolId, status: 'ACTIVE', ...(studentClassFilter ? { classRoomId: studentClassFilter } : {}) }, select: { id: true, userId: true, classRoomId: true, classRoom: { select: { name: true, section: true } }, user: { select: { name: true, email: true } } }, orderBy: [{ classRoom: { name: 'asc' } }, { user: { name: 'asc' } }] }),
      this.db.user.findMany({ where: { schoolId: user.schoolId, role: 'TEACHER', status: 'ACTIVE', ...(user.role === 'TEACHER' ? { id: user.id } : {}) }, select: { id: true, name: true, email: true }, orderBy: { name: 'asc' } }),
      user.role === ADMIN ? this.db.user.findMany({ where: { schoolId: user.schoolId, role: 'STAFF', status: 'ACTIVE' }, select: { id: true, name: true, email: true }, orderBy: { name: 'asc' } }) : Promise.resolve([]),
    ]);
    return { classRooms, students, teachers, staff };
  }
  async children(user: JwtUser) {
    if (user.role !== 'PARENT') throw new ForbiddenException('Only parents can view linked children.');
    return this.db.parentChild.findMany({ where: { parentId: user.id, child: { schoolId: user.schoolId } }, select: { child: { select: { id: true, name: true, studentProfile: { select: { id: true, classRoom: { select: { name: true, section: true } } } } } } } });
  }
  private async resolveAssignees(user: JwtUser, body: any) {
    const classes: string[] = Array.isArray(body.classRoomIds) ? [...new Set<string>(body.classRoomIds.map((value: any) => String(value)))] : [];
    const directIds: string[] = Array.isArray(body.assigneeIds) ? [...new Set<string>(body.assigneeIds.map((value: any) => String(value)))] : [];
    const teacherClasses = user.role === 'TEACHER' ? await this.teacherClasses(user) : undefined;
    if (teacherClasses && classes.some(classId => !teacherClasses.includes(classId))) throw new ForbiddenException('A teacher can assign tasks only to their assigned classes.');
    if (classes.length) {
      const known = await this.db.classRoom.findMany({ where: { id: { in: classes }, schoolId: user.schoolId }, select: { id: true } });
      if (known.length !== classes.length) throw new ForbiddenException('One or more selected classes are outside this school.');
    }
    const profileWhere: any = { schoolId: user.schoolId, status: 'ACTIVE' };
    if (teacherClasses !== undefined) profileWhere.classRoomId = { in: teacherClasses };
    else if (classes.length) profileWhere.OR = [{ classRoomId: { in: classes } }, ...(directIds.length ? [{ userId: { in: directIds } }] : [])];
    else if (directIds.length) profileWhere.userId = { in: directIds };
    const profiles = await this.db.studentProfile.findMany({ where: profileWhere, select: { id: true, userId: true, classRoomId: true } });
    const targetIds = new Set(directIds);
    if (classes.length) for (const profile of profiles) if (classes.includes(profile.classRoomId ?? '')) targetIds.add(profile.userId);
    if (!targetIds.size) throw new BadRequestException('Select at least one person or class to assign this task.');
    const users = await this.db.user.findMany({ where: { id: { in: [...targetIds] }, schoolId: user.schoolId, status: 'ACTIVE', role: { in: ['TEACHER', 'STAFF', 'STUDENT'] } }, select: { id: true, role: true } });
    if (users.length !== targetIds.size) throw new ForbiddenException('One or more assignees are not active users in this school.');
    if (user.role === 'TEACHER') {
      const allowed = new Set(profiles.map(profile => profile.userId));
      if (users.some(item => item.role !== 'STUDENT' || !allowed.has(item.id))) throw new ForbiddenException('Teachers can assign tasks only to students in their assigned classes.');
    }
    const profileByUser = new Map(profiles.map(profile => [profile.userId, profile]));
    return users.map(item => ({ assigneeId: item.id, studentProfileId: profileByUser.get(item.id)?.id ?? null, classRoomId: profileByUser.get(item.id)?.classRoomId ?? null }));
  }
  async create(user: JwtUser, body: any) {
    if (!['ADMIN', 'TEACHER'].includes(user.role)) throw new ForbiddenException('Only administrators and teachers can create tasks.');
    const title = String(body.title ?? '').trim(); const description = String(body.description ?? '').trim();
    if (!title || title.length > 180 || !description) throw new BadRequestException('Enter a task title and description.');
    const dueAt = body.dueAt ? new Date(body.dueAt) : null;
    const startAt = body.startAt ? new Date(body.startAt) : null;
    if (dueAt && Number.isNaN(dueAt.getTime())) throw new BadRequestException('Enter a valid due date.');
    if (startAt && Number.isNaN(startAt.getTime())) throw new BadRequestException('Enter a valid start date.');
    if (dueAt && startAt && dueAt < startAt) throw new BadRequestException('The due date must be after the start date.');
    const priority = String(body.priority ?? 'MEDIUM').toUpperCase();
    if (!['LOW', 'MEDIUM', 'HIGH', 'URGENT'].includes(priority)) throw new BadRequestException('Choose a valid priority.');
    const status = body.status === 'DRAFT' ? 'DRAFT' : 'ASSIGNED';
    const taskCode = `TASK-${Date.now().toString(36).toUpperCase()}`;
    const data: any = { schoolId: user.schoolId, taskCode, title, description, category: String(body.category ?? 'GENERAL').toUpperCase(), taskType: String(body.taskType ?? 'GENERAL').toUpperCase(), priority, status, subject: body.subject ? String(body.subject).trim() : null, academicYear: body.academicYear ? String(body.academicYear) : null, classRoomIds: Array.isArray(body.classRoomIds) ? body.classRoomIds.map(String) : [], startAt, dueAt, instructions: body.instructions ? String(body.instructions) : null, checklist: Array.isArray(body.checklist) ? body.checklist : [], target: { assigneeIds: Array.isArray(body.assigneeIds) ? body.assigneeIds : [] }, allowSubmission: body.allowSubmission !== false, allowComments: body.allowComments !== false, enableReminder: body.enableReminder !== false, visibility: String(body.visibility ?? 'ASSIGNEES'), recurringRule: body.recurringRule ? String(body.recurringRule) : null, dependencyIds: Array.isArray(body.dependencyIds) ? body.dependencyIds.map(String) : [], createdById: user.id };
    const files = Array.isArray(body.attachments) ? body.attachments : [];
    if (files.length > 20 || files.some(file => typeof file?.key !== 'string' || !file.key.startsWith(`school-tasks/${user.id}/`))) throw new ForbiddenException('Task attachments must be uploaded by your account.');
    if (status === 'ASSIGNED') {
      const assignees = await this.resolveAssignees(user, body);
      const task = await this.db.task.create({ data: { ...data, attachments: { create: files.map(file => ({ uploadedById: user.id, fileKey: file.key, fileName: file.name ?? 'Task attachment', contentType: file.contentType ?? 'application/octet-stream', sizeBytes: Number(file.size) || 0 })) }, assignments: { create: assignees.map(item => ({ ...item, dueAt })) } }, include: { assignments: true, attachments: true } });
      await this.activity(task.id, user.id, 'TASK_ASSIGNED', { count: assignees.length });
      await this.notify(assignees.map(item => item.assigneeId), user.id, 'New task assigned', `${title}${dueAt ? ` is due ${dueAt.toLocaleDateString()}` : ''}.`, task.id);
      await this.notifyParents(assignees.filter(item => item.studentProfileId).map(item => item.assigneeId), user.id, 'New task assigned', `${title} was assigned to your child.`, task.id);
      return task;
    }
    const task = await this.db.task.create({ data: { ...data, attachments: { create: files.map(file => ({ uploadedById: user.id, fileKey: file.key, fileName: file.name ?? 'Task attachment', contentType: file.contentType ?? 'application/octet-stream', sizeBytes: Number(file.size) || 0 })) } }, include: { attachments: true } });
    await this.activity(task.id, user.id, 'DRAFT_CREATED');
    return task;
  }
  private async notifyParents(studentUserIds: string[], actorId: string, title: string, message: string, entityId: string, type = 'TASK') {
    if (!studentUserIds.length) return;
    const actor = await this.db.user.findFirst({ where: { id: actorId }, select: { schoolId: true } });
    const links = await this.db.parentChild.findMany({ where: { childId: { in: studentUserIds }, parent: { schoolId: actor?.schoolId } }, select: { parentId: true } });
    await this.notify(links.map(item => item.parentId), actorId, title, message, entityId, type);
  }
  async update(user: JwtUser, id: string, body: any) {
    const task = await this.db.task.findFirst({ where: { id, schoolId: user.schoolId }, include: { assignments: true } });
    if (!task) throw new NotFoundException('Task not found.');
    if (user.role !== ADMIN && (user.role !== 'TEACHER' || task.createdById !== user.id)) throw new ForbiddenException('Only the task creator or school administrator can edit this task.');
    const data: any = {};
    for (const field of ['title', 'description', 'category', 'taskType', 'priority', 'subject', 'academicYear', 'instructions', 'visibility', 'recurringRule']) if (body[field] !== undefined) data[field] = body[field];
    if (body.dueAt !== undefined) { const date = body.dueAt ? new Date(body.dueAt) : null; if (date && Number.isNaN(date.getTime())) throw new BadRequestException('Enter a valid due date.'); data.dueAt = date; await this.db.taskAssignment.updateMany({ where: { taskId: id, status: { notIn: TERMINAL } }, data: { dueAt: date } }); }
    for (const field of ['allowSubmission', 'allowComments', 'enableReminder']) if (body[field] !== undefined) data[field] = body[field] === true;
    for (const field of ['checklist', 'classRoomIds', 'dependencyIds']) if (body[field] !== undefined) data[field] = body[field];
    if (body.status !== undefined) { if (!['DRAFT', 'ASSIGNED', 'CANCELLED'].includes(body.status)) throw new BadRequestException('Choose a valid task state.'); data.status = body.status; }
    if (body.assigneeIds !== undefined || body.classRoomIds !== undefined) data.target = { assigneeIds: body.assigneeIds ?? (task.target as any)?.assigneeIds ?? [] };
    const saved = await this.db.task.update({ where: { id }, data });
    if (Array.isArray(body.attachments)) {
      const existingFiles = await this.db.taskAttachment.findMany({ where: { taskId: id }, select: { fileKey: true } });
      const incoming = body.attachments.filter((file: any) => typeof file?.key === 'string' && file.key.startsWith(`school-tasks/${user.id}/`));
      const present = new Set(existingFiles.map(file => file.fileKey));
      await this.db.taskAttachment.createMany({ data: incoming.filter((file: any) => !present.has(file.key)).map((file: any) => ({ taskId: id, uploadedById: user.id, fileKey: file.key, fileName: file.name ?? 'Task attachment', contentType: file.contentType ?? 'application/octet-stream', sizeBytes: Number(file.size) || 0 })) });
    }
    if (data.status === 'ASSIGNED' && task.status === 'DRAFT') {
      const assignees = await this.resolveAssignees(user, { assigneeIds: body.assigneeIds ?? (task.target as any)?.assigneeIds ?? [], classRoomIds: body.classRoomIds ?? task.classRoomIds });
      await this.db.taskAssignment.createMany({ data: assignees.map(item => ({ ...item, taskId: id, dueAt: saved.dueAt })), skipDuplicates: true });
      await this.notify(assignees.map(item => item.assigneeId), user.id, 'New task assigned', `${saved.title}${saved.dueAt ? ` is due ${saved.dueAt.toLocaleDateString()}` : ''}.`, id);
      await this.notifyParents(assignees.filter(item => item.studentProfileId).map(item => item.assigneeId), user.id, 'New task assigned', `${saved.title} was assigned to your child.`, id);
    }
    if (data.status === 'CANCELLED') await this.db.taskAssignment.updateMany({ where: { taskId: id, status: { notIn: TERMINAL } }, data: { status: 'CANCELLED' } });
    await this.activity(id, user.id, 'TASK_UPDATED', data);
    return saved;
  }
  async reassign(user: JwtUser, id: string, body: any) {
    const task = await this.db.task.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!task) throw new NotFoundException('Task not found.');
    if (user.role !== ADMIN && (user.role !== 'TEACHER' || task.createdById !== user.id)) throw new ForbiddenException('Only the task creator or school administrator can reassign this task.');
    const assignees = await this.resolveAssignees(user, body);
    const selected = assignees.map(item => item.assigneeId);
    if (body.replace === true) await this.db.taskAssignment.updateMany({ where: { taskId: id, assigneeId: { notIn: selected }, status: { notIn: TERMINAL } }, data: { status: 'CANCELLED' } });
    for (const item of assignees) {
      await this.db.taskAssignment.upsert({
        where: { taskId_assigneeId: { taskId: id, assigneeId: item.assigneeId } },
        create: { ...item, taskId: id, dueAt: task.dueAt },
        update: { ...item, status: 'ASSIGNED', progress: 0, acknowledgedAt: null, startedAt: null, submittedAt: null, completedAt: null, dueAt: task.dueAt },
      });
    }
    await this.activity(id, user.id, 'TASK_REASSIGNED', { assignees: assignees.length });
    await this.notify(assignees.map(item => item.assigneeId), user.id, 'Task assigned', `${task.title} was assigned to you.`, task.id);
    await this.notifyParents(assignees.filter(item => item.studentProfileId).map(item => item.assigneeId), user.id, 'Task assigned', `${task.title} was assigned to your child.`, task.id);
    return { assigned: assignees.length };
  }
  private baseTaskWhere(user: JwtUser) {
    if (user.role === ADMIN) return { schoolId: user.schoolId };
    if (user.role === 'PARENT') return this.parentChildren(user).then(children => ({ schoolId: user.schoolId, assignments: { some: { assigneeId: { in: children.map(item => item.userId) } } } }));
    if (user.role === 'TEACHER') return this.teacherClasses(user).then(classes => ({ schoolId: user.schoolId, OR: [{ createdById: user.id }, { assignments: { some: { OR: [{ assigneeId: user.id }, { classRoomId: { in: classes } }] } } }] }));
    return { schoolId: user.schoolId, assignments: { some: { assigneeId: user.id } } };
  }
  async list(user: JwtUser, query: any) {
    const where: any = await this.baseTaskWhere(user);
    where.AND = [...(where.AND ?? [])];
    if (query.status && query.status !== 'ALL') where.AND.push({ assignments: { some: { status: String(query.status).toUpperCase(), ...(user.role === 'PARENT' ? { assigneeId: { in: (await this.parentChildren(user)).map(item => item.userId) } } : user.role === 'STUDENT' || user.role === 'STAFF' ? { assigneeId: user.id } : {}) } } });
    if (query.priority) where.priority = String(query.priority).toUpperCase();
    if (query.category) where.category = String(query.category).toUpperCase();
    if (query.search) where.AND.push({ OR: [{ title: { contains: String(query.search), mode: 'insensitive' } }, { taskCode: { contains: String(query.search), mode: 'insensitive' } }, { description: { contains: String(query.search), mode: 'insensitive' } }] });
    if (query.from || query.to) {
      const from = query.from ? new Date(String(query.from)) : null; const to = query.to ? new Date(String(query.to)) : null;
      if ((from && Number.isNaN(from.getTime())) || (to && Number.isNaN(to.getTime()))) throw new BadRequestException('Enter valid task filter dates.');
      if (to) to.setHours(23, 59, 59, 999);
      where.dueAt = { ...(from ? { gte: from } : {}), ...(to ? { lte: to } : {}) };
    }
    const page = Math.max(1, Number(query.page) || 1); const limit = Math.min(100, Math.max(1, Number(query.limit) || 50));
    const teacherClassIds = user.role === 'TEACHER' ? await this.teacherClasses(user) : [];
    const [rows, total] = await Promise.all([
      this.db.task.findMany({ where, include: { assignments: { where: ['STUDENT', 'STAFF'].includes(user.role) ? { assigneeId: user.id } : user.role === 'PARENT' ? { assigneeId: { in: (await this.parentChildren(user)).map(item => item.userId) } } : user.role === 'TEACHER' ? { OR: [{ assigneeId: user.id }, { classRoomId: { in: teacherClassIds } }] } : undefined, include: { submissions: { orderBy: { submittedAt: 'desc' }, take: 1 } } }, attachments: true }, orderBy: [{ dueAt: 'asc' }, { createdAt: 'desc' }], skip: (page - 1) * limit, take: limit }),
      this.db.task.count({ where }),
    ]);
    const allUserIds = [...new Set(rows.flatMap(row => [row.createdById, ...row.assignments.map(a => a.assigneeId)]))];
    const users = await this.db.user.findMany({ where: { id: { in: allUserIds } }, select: { id: true, name: true, role: true } });
    const userById = new Map(users.map(item => [item.id, item]));
    const shaped = rows.map(row => {
      const visibleAssignmentIds = new Set(row.assignments.map(item => item.id));
      return { ...row, creator: userById.get(row.createdById), canEdit: user.role === ADMIN || row.createdById === user.id, assignmentCount: row.assignments.length, attachments: row.attachments.filter(file => !file.assignmentId || visibleAssignmentIds.has(file.assignmentId)).map(file => ({ key: file.fileKey, name: file.fileName, contentType: file.contentType, size: file.sizeBytes })), assignments: row.assignments.map(item => ({ ...item, assignee: userById.get(item.assigneeId) })) };
    });
    return { items: shaped, total, page, limit, pages: Math.ceil(total / limit) };
  }
  async detail(user: JwtUser, id: string) {
    const task = await this.ownedTask(user, id);
    let visibleAssignments = task.assignments;
    if (user.role === 'STUDENT' || user.role === 'STAFF') visibleAssignments = visibleAssignments.filter(item => item.assigneeId === user.id);
    if (user.role === 'PARENT') { const children = await this.parentChildren(user); visibleAssignments = visibleAssignments.filter(item => children.some(child => child.userId === item.assigneeId)); }
    if (user.role === 'TEACHER') { const classes = await this.teacherClasses(user); visibleAssignments = visibleAssignments.filter(item => item.assigneeId === user.id || (item.classRoomId && classes.includes(item.classRoomId))); }
    const visibleAssignmentIds = new Set(visibleAssignments.map(item => item.id));
    const visibleComments = task.comments.filter(comment => !comment.assignmentId || visibleAssignmentIds.has(comment.assignmentId));
    const visibleAttachments = task.attachments.filter(file => !file.assignmentId || visibleAssignmentIds.has(file.assignmentId));
    const ids = [...new Set([task.createdById, ...visibleAssignments.map(item => item.assigneeId)])];
    const people = await this.db.user.findMany({ where: { id: { in: ids } }, select: { id: true, name: true, role: true } });
    return { ...task, comments: visibleComments, canEdit: user.role === ADMIN || task.createdById === user.id, creator: people.find(item => item.id === task.createdById), attachments: visibleAttachments.map(file => ({ key: file.fileKey, name: file.fileName, contentType: file.contentType, size: file.sizeBytes })), assignments: visibleAssignments.map(item => ({ ...item, assignee: people.find(person => person.id === item.assigneeId) })) };
  }
  async updateStatus(user: JwtUser, id: string, body: any) {
    const assignment = await this.scopedAssignment(user, id);
    if (user.role === 'PARENT') throw new ForbiddenException('Parents can monitor tasks but cannot update them.');
    const status = String(body.status ?? '').toUpperCase();
    if (!['ASSIGNED', 'ACKNOWLEDGED', 'IN_PROGRESS', 'SUBMITTED', 'COMPLETED', 'CANCELLED'].includes(status)) throw new BadRequestException('Choose a valid task status.');
    if (status === 'ASSIGNED' && !['ADMIN', 'TEACHER'].includes(user.role)) throw new ForbiddenException('Only an administrator or task owner can move work back to assigned.');
    if (user.role !== ADMIN && user.id !== assignment.assigneeId && assignment.task.createdById !== user.id) throw new ForbiddenException('Only the assignee or task owner can update this task.');
    if (status === 'IN_PROGRESS' && assignment.task.dependencyIds.length) {
      const dependencies = await this.db.task.findMany({ where: { id: { in: assignment.task.dependencyIds }, schoolId: user.schoolId }, select: { assignments: { select: { status: true } } } });
      if (dependencies.length !== assignment.task.dependencyIds.length || dependencies.some(task => !task.assignments.length || task.assignments.some(item => item.status !== 'COMPLETED'))) throw new BadRequestException('Complete all prerequisite tasks before starting this task.');
    }
    const progress = body.progress === undefined ? assignment.progress : Number(body.progress);
    if (!Number.isInteger(progress) || progress < 0 || progress > 100) throw new BadRequestException('Progress must be between 0 and 100.');
    const data: any = { status, progress };
    if (status === 'ACKNOWLEDGED') data.acknowledgedAt = new Date();
    if (status === 'IN_PROGRESS') data.startedAt = assignment.startedAt ?? new Date();
    if (status === 'COMPLETED') { data.completedAt = new Date(); data.progress = 100; }
    const saved = await this.db.taskAssignment.update({ where: { id }, data });
    await this.activity(assignment.taskId, user.id, `ASSIGNMENT_${status}`, { assignmentId: id, progress: data.progress });
    if (status === 'COMPLETED') {
      await this.notify([assignment.assigneeId], user.id, 'Task completed', `${assignment.task.title} was marked complete.`, assignment.taskId);
      await this.notifyParents([assignment.assigneeId], user.id, 'Task completed', `${assignment.task.title} was marked complete.`, assignment.taskId);
    }
    if (status === 'COMPLETED') await this.createRecurringNext(assignment.taskId, user.id);
    return saved;
  }
  async submit(user: JwtUser, id: string, body: any) {
    const assignment = await this.scopedAssignment(user, id);
    if (user.role === 'PARENT' || assignment.assigneeId !== user.id) throw new ForbiddenException('Only the assigned student or staff member can submit this task.');
    if (!assignment.task.allowSubmission) throw new BadRequestException('File submissions are not enabled for this task.');
    if (['COMPLETED', 'CANCELLED'].includes(assignment.status)) throw new BadRequestException('This task is already closed.');
    const files = Array.isArray(body.files) ? body.files : [];
    if (files.length > 10 || files.some(file => typeof file?.key !== 'string' || !file.key.startsWith(`school-tasks/${user.id}/`))) throw new BadRequestException('Upload up to 10 files from this account.');
    const submission = await this.db.taskSubmission.create({ data: { taskId: assignment.taskId, assignmentId: id, userId: user.id, status: 'SUBMITTED', files, comment: body.comment ? String(body.comment).slice(0, 5000) : null, revision: assignment.submissions.length + 1 } });
    if (files.length) await this.db.taskAttachment.createMany({ data: files.map(file => ({ taskId: assignment.taskId, assignmentId: id, uploadedById: user.id, fileKey: file.key, fileName: file.name ?? 'Task submission', contentType: file.contentType ?? 'application/octet-stream', sizeBytes: Number(file.size) || 0 })) });
    await this.db.taskAssignment.update({ where: { id }, data: { status: 'SUBMITTED', submittedAt: new Date(), progress: 100 } });
    await this.activity(assignment.taskId, user.id, 'SUBMITTED', { assignmentId: id, submissionId: submission.id, revision: submission.revision });
    const reviewers = assignment.task.createdById === user.id
      ? (await this.db.user.findMany({ where: { schoolId: user.schoolId, role: ADMIN, status: 'ACTIVE' }, select: { id: true } })).map(item => item.id)
      : [assignment.task.createdById];
    await this.notify(reviewers, user.id, 'Task submitted for review', `A submission was added to ${assignment.task.title}.`, assignment.taskId);
    await this.notifyParents([user.id], user.id, 'Task submitted', `${assignment.task.title} was submitted.`, assignment.taskId);
    return submission;
  }
  async review(user: JwtUser, id: string, body: any) {
    const submission = await this.db.taskSubmission.findFirst({ where: { id, task: { schoolId: user.schoolId } }, include: { task: true, assignment: true } });
    if (!submission) throw new NotFoundException('Submission not found.');
    const classes = user.role === 'TEACHER' ? await this.teacherClasses(user) : [];
    if (user.role !== ADMIN && (user.role !== 'TEACHER' || (submission.task.createdById !== user.id && (!submission.assignment.classRoomId || !classes.includes(submission.assignment.classRoomId))))) throw new ForbiddenException('Only the administrator or assigned teacher can review this submission.');
    const status = String(body.status ?? '').toUpperCase();
    if (!['COMPLETED', 'REVISION_REQUIRED', 'REJECTED'].includes(status)) throw new BadRequestException('Choose complete, request revision, or reject.');
    const marks = body.marks == null || body.marks === '' ? null : Number(body.marks);
    if (marks != null && (!Number.isFinite(marks) || marks < 0 || marks > 1000)) throw new BadRequestException('Enter valid marks.');
    const feedback = String(body.feedback ?? '').trim();
    if (['REVISION_REQUIRED', 'REJECTED'].includes(status) && !feedback) throw new BadRequestException('Add feedback for the student.');
    const saved = await this.db.taskSubmission.update({ where: { id }, data: { status, feedback: feedback || null, marks, reviewedAt: new Date(), reviewedById: user.id } });
    await this.db.taskAssignment.update({ where: { id: submission.assignmentId }, data: { status, ...(status === 'COMPLETED' ? { completedAt: new Date(), progress: 100 } : {}) } });
    await this.activity(submission.taskId, user.id, `SUBMISSION_${status}`, { submissionId: id, marks, feedback });
    const title = status === 'REVISION_REQUIRED' ? 'Task revision requested' : status === 'COMPLETED' ? 'Task completed' : 'Task submission rejected';
    await this.notify([submission.userId], user.id, title, `${submission.task.title}: ${feedback || 'Your submission was reviewed.'}`, submission.taskId);
    await this.notifyParents([submission.userId], user.id, title, `${submission.task.title}: ${feedback || 'Your child task submission was reviewed.'}`, submission.taskId);
    if (status === 'COMPLETED') await this.createRecurringNext(submission.taskId, user.id);
    return saved;
  }
  async comment(user: JwtUser, id: string, body: any) {
    if (user.role === 'PARENT') throw new ForbiddenException('Parents have read-only task access.');
    const task = await this.ownedTask(user, id);
    if (!task.allowComments) throw new ForbiddenException('Comments are disabled for this task.');
    const text = String(body.body ?? '').trim();
    if (!text || text.length > 5000) throw new BadRequestException('Enter a comment up to 5,000 characters.');
    const assignment = body.assignmentId ? await this.scopedAssignment(user, String(body.assignmentId)) : null;
    const comment = await this.db.taskComment.create({ data: { taskId: id, assignmentId: assignment?.id ?? null, authorId: user.id, body: text } });
    await this.activity(id, user.id, 'COMMENT_ADDED', { commentId: comment.id });
    return comment;
  }
  async history(user: JwtUser, id: string) {
    await this.ownedTask(user, id);
    const rows = await this.db.taskActivity.findMany({ where: { taskId: id }, orderBy: { createdAt: 'desc' }, take: 200 });
    const users = await this.db.user.findMany({ where: { id: { in: [...new Set(rows.map(row => row.actorId))] } }, select: { id: true, name: true, role: true } });
    const people = new Map(users.map(person => [person.id, person]));
    return rows.map(row => ({ ...row, actor: people.get(row.actorId) }));
  }
  async dashboard(user: JwtUser) {
    const now = new Date(); const tomorrow = new Date(now); tomorrow.setHours(24, 0, 0, 0);
    const taskWhere: any = await this.baseTaskWhere(user);
    const teacherClassIds = user.role === 'TEACHER' ? await this.teacherClasses(user) : [];
    const assignmentWhere = user.role === 'TEACHER' ? { OR: [{ assigneeId: user.id }, { classRoomId: { in: teacherClassIds } }] } : user.role === 'PARENT' ? { assigneeId: { in: (await this.parentChildren(user)).map(item => item.userId) } } : user.role === 'STUDENT' || user.role === 'STAFF' ? { assigneeId: user.id } : undefined;
    const tasks = await this.db.task.findMany({ where: taskWhere, select: { id: true, dueAt: true, status: true, assignments: { where: assignmentWhere, select: { status: true, progress: true, dueAt: true } } } });
    const assignments = tasks.flatMap(task => task.assignments.map(row => ({ ...row, dueAt: row.dueAt ?? task.dueAt })));
    const counts = (predicate: (row: any) => boolean) => assignments.filter(predicate).length;
    const overdue = (row: any) => row.dueAt && row.dueAt < now && !TERMINAL.includes(row.status);
    const completed = counts(row => row.status === 'COMPLETED');
    return { total: assignments.length, totalTasks: tasks.length, assigned: counts(row => row.status === 'ASSIGNED'), inProgress: counts(row => row.status === 'IN_PROGRESS'), submitted: counts(row => ['SUBMITTED', 'UNDER_REVIEW'].includes(row.status)), completed, pending: counts(row => ['ASSIGNED', 'ACKNOWLEDGED', 'IN_PROGRESS'].includes(row.status)), overdue: counts(overdue), dueToday: counts(row => row.dueAt && row.dueAt >= now && row.dueAt < tomorrow && !TERMINAL.includes(row.status)), completionPercent: assignments.length ? Math.round(completed * 100 / assignments.length) : 0 };
  }
  async upload(user: JwtUser, file: Express.Multer.File) {
    if (user.role === 'PARENT') throw new ForbiddenException('Parents have read-only task access.');
    const key = await feedR2Storage.uploadPrivateBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype, folder: 'school-tasks' });
    return { key, name: file.originalname, size: file.size, contentType: file.mimetype };
  }
  async fileLink(user: JwtUser, key: string) {
    if (!key.startsWith('school-tasks/')) throw new NotFoundException('Task file not found.');
    const attachment = await this.db.taskAttachment.findFirst({ where: { fileKey: key, task: { schoolId: user.schoolId } }, select: { taskId: true, assignmentId: true } });
    if (!attachment) throw new NotFoundException('Task file not found.');
    await this.ownedTask(user, attachment.taskId);
    if (attachment.assignmentId) await this.scopedAssignment(user, attachment.assignmentId);
    return { url: await feedR2Storage.signedReadUrl(key, 600) };
  }
  async templates(user: JwtUser) { if (!['ADMIN', 'TEACHER'].includes(user.role)) throw new ForbiddenException(); return this.db.taskTemplate.findMany({ where: { schoolId: user.schoolId, ...(user.role === 'TEACHER' ? { createdById: user.id } : {}) }, orderBy: { updatedAt: 'desc' } }); }
  async reportRows(user: JwtUser) {
    const where = await this.baseTaskWhere(user);
    const teacherClassIds = user.role === 'TEACHER' ? await this.teacherClasses(user) : [];
    const assignmentWhere = user.role === 'TEACHER' ? { OR: [{ assigneeId: user.id }, { classRoomId: { in: teacherClassIds } }] } : user.role === 'PARENT' ? { assigneeId: { in: (await this.parentChildren(user)).map(item => item.userId) } } : user.role === 'STUDENT' || user.role === 'STAFF' ? { assigneeId: user.id } : undefined;
    const rows = await this.db.task.findMany({ where, include: { assignments: { where: assignmentWhere, include: { submissions: { orderBy: { submittedAt: 'desc' }, take: 1 } } } }, orderBy: [{ dueAt: 'asc' }, { createdAt: 'desc' }], take: 5000 });
    const ids = [...new Set(rows.flatMap(task => task.assignments.map(item => item.assigneeId)))];
    const people = await this.db.user.findMany({ where: { id: { in: ids } }, select: { id: true, name: true } });
    const names = new Map(people.map(person => [person.id, person.name]));
    return rows.map(task => ({ ...task, assignments: task.assignments.map(item => ({ ...item, assignee: names.get(item.assigneeId) ?? 'Assignee' })) }));
  }
  async saveTemplate(user: JwtUser, body: any, id?: string) {
    if (!['ADMIN', 'TEACHER'].includes(user.role)) throw new ForbiddenException();
    const name = String(body.name ?? '').trim(); const title = String(body.title ?? '').trim(); const description = String(body.description ?? '').trim();
    if (!name || !title || !description) throw new BadRequestException('Enter template name, task title and description.');
    if (id) {
      const existing = await this.db.taskTemplate.findFirst({ where: { id, schoolId: user.schoolId } });
      if (!existing || (user.role !== ADMIN && existing.createdById !== user.id)) throw new NotFoundException('Task template not found.');
      return this.db.taskTemplate.update({ where: { id }, data: { name, title, description, category: body.category ?? 'GENERAL', taskType: body.taskType ?? 'GENERAL', priority: body.priority ?? 'MEDIUM', subject: body.subject ?? null, instructions: body.instructions ?? null, checklist: body.checklist ?? [] } });
    }
    return this.db.taskTemplate.create({ data: { schoolId: user.schoolId, createdById: user.id, name, title, description, category: body.category ?? 'GENERAL', taskType: body.taskType ?? 'GENERAL', priority: body.priority ?? 'MEDIUM', subject: body.subject ?? null, instructions: body.instructions ?? null, checklist: body.checklist ?? [] } });
  }
}
