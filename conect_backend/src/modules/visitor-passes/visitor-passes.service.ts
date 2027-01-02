import { BadRequestException, ForbiddenException, Injectable, NotFoundException, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { createHmac, randomBytes } from 'crypto';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { PrismaService } from '../../database/prisma.service';
import { NotificationsService } from '../notifications/notifications.service';
import { feedR2Storage } from '../feeds/r2-storage.service';

const CATEGORIES = ['Parent / Guardian', 'Guest', 'Vendor / Supplier', 'Delivery', 'Former Student', 'Educational Representative', 'Government Official', 'Maintenance', 'Emergency', 'Other'];
const ADMIN_ROLES = ['ADMIN', 'SUPER_ADMIN'];
const SELECT = {
  requester: { select: { id: true, name: true, role: true } },
  approver: { select: { id: true, name: true } },
  meetingPerson: { select: { id: true, name: true, role: true } },
  auditHistory: { orderBy: { createdAt: 'desc' as const }, take: 30, include: { actor: { select: { name: true, role: true } } } },
};

@Injectable()
export class VisitorPassesService implements OnModuleInit, OnModuleDestroy {
  private reminderTimer?: ReturnType<typeof setInterval>;
  constructor(private readonly prisma: PrismaService, private readonly notifications: NotificationsService) {}

  onModuleInit() {
    this.reminderTimer = setInterval(() => { void this.sendVisitReminders().catch(() => undefined); }, 5 * 60 * 1000);
    void this.sendVisitReminders().catch(() => undefined);
  }

  onModuleDestroy() {
    if (this.reminderTimer) clearInterval(this.reminderTimer);
  }

  private async sendVisitReminders() {
    const now = new Date();
    await this.prisma.visitorPass.updateMany({ where: { status: { in: ['APPROVED', 'SCHEDULED'] }, validUntil: { lt: now } }, data: { status: 'EXPIRED' } });
    const nextDay = new Date(now.getTime() + 24 * 60 * 60 * 1000);
    const upcoming = await this.prisma.visitorPass.findMany({ where: { status: { in: ['APPROVED', 'SCHEDULED'] }, validFrom: { gte: now, lte: nextDay }, reminderSentAt: null }, select: { id: true, schoolId: true, requesterId: true, meetingPersonId: true, visitorName: true, validFrom: true }, take: 250 });
    for (const pass of upcoming) {
      const claimed = await this.prisma.visitorPass.updateMany({ where: { id: pass.id, reminderSentAt: null, status: { in: ['APPROVED', 'SCHEDULED'] } }, data: { reminderSentAt: now } });
      if (!claimed.count) continue;
      await this.notifications.createNotifications([pass.requesterId, pass.meetingPersonId ?? ''], { type: 'VISITOR_REMINDER', title: 'Upcoming visitor appointment', message: `${pass.visitorName} is expected at school within 24 hours.`, entityId: pass.id, entityType: 'VisitorPass' });
    }
  }

  private admin(user: JwtUser) { return ADMIN_ROLES.includes(user.role); }
  private gate(user: JwtUser) { return this.admin(user) || user.role === 'STAFF'; }
  private async expireStale(schoolId: string) {
    await this.prisma.visitorPass.updateMany({ where: { schoolId, status: { in: ['APPROVED', 'SCHEDULED'] }, validUntil: { lt: new Date() } }, data: { status: 'EXPIRED' } });
  }
  private async idHash(schoolId: string, value: string) {
    const secret = process.env.VISITOR_ID_HMAC_SECRET || process.env.JWT_SECRET;
    if (!secret) throw new BadRequestException('Visitor ID protection is not configured.');
    return createHmac('sha256', secret).update(`${schoolId}:${value.replace(/\s+/g, '').toUpperCase()}`).digest('hex');
  }
  private async audit(passId: string, user: JwtUser, action: string, details?: string) {
    return this.prisma.visitorPassAudit.create({ data: { schoolId: user.schoolId, passId, actorId: user.id, action, details: details?.slice(0, 500) ?? null } });
  }
  private async notify(ids: string[], user: JwtUser, type: string, title: string, message: string, id: string) {
    const recipients = [...new Set(ids.filter(value => value && value !== user.id))];
    if (!recipients.length) return;
    await this.notifications.createNotifications(recipients, { actorId: user.id, type, title, message, entityId: id, entityType: 'VisitorPass' });
  }
  private async linkedStudent(user: JwtUser, requested?: string) {
    if (user.role === 'STUDENT') return user.id;
    if (user.role !== 'PARENT') return requested || null;
    if (!requested) throw new BadRequestException('Select your linked child.');
    const link = await this.prisma.parentChild.findFirst({ where: { parentId: user.id, childId: requested, child: { schoolId: user.schoolId, studentProfile: { is: { schoolId: user.schoolId, status: 'ACTIVE' } } } } });
    if (!link) throw new ForbiddenException('That student is not linked to your parent account.');
    return requested;
  }
  private async scope(user: JwtUser): Promise<Record<string, any>> {
    if (this.admin(user) || user.role === 'STAFF') return {};
    if (user.role === 'TEACHER') return { OR: [{ requesterId: user.id }, { meetingPersonId: user.id }] };
    if (user.role === 'PARENT') {
      const children = await this.prisma.parentChild.findMany({ where: { parentId: user.id }, select: { childId: true } });
      return { OR: [{ requesterId: user.id }, { linkedStudentId: { in: children.map(row => row.childId) } }] };
    }
    return { OR: [{ requesterId: user.id }, { linkedStudentId: user.id }] };
  }
  private async allowed(user: JwtUser, id: string) {
    const pass = await this.prisma.visitorPass.findFirst({ where: { id, schoolId: user.schoolId, ...(await this.scope(user)) }, include: SELECT });
    if (!pass) throw new NotFoundException('Visitor request not found.');
    return pass;
  }
  async options(user: JwtUser) {
    const [staff, children, school] = await Promise.all([
      this.prisma.user.findMany({ where: { schoolId: user.schoolId, status: 'ACTIVE', role: { in: ['TEACHER', 'ADMIN'] } }, select: { id: true, name: true, role: true }, orderBy: { name: 'asc' }, take: 250 }),
      user.role === 'PARENT'
        ? this.prisma.parentChild.findMany({
            where: {
              parentId: user.id,
              child: {
                schoolId: user.schoolId,
                studentProfile: { is: { status: 'ACTIVE' } },
              },
            },
            select: {
              child: {
                select: {
                  id: true,
                  name: true,
                  studentProfile: {
                    select: {
                      admissionNo: true,
                      classRoom: { select: { name: true, section: true } },
                    },
                  },
                },
              },
            },
          })
        : Promise.resolve([]),
      this.prisma.school.findUnique({ where: { id: user.schoolId }, select: { name: true, logoUrl: true, teacherVisitorApprovalEnabled: true } }),
    ]);
    return { currentUserId: user.id, school, teacherVisitorApprovalEnabled: school?.teacherVisitorApprovalEnabled ?? true, categories: CATEGORIES, staff, children: children.map(row => ({ id: row.child.id, name: row.child.name, admissionNo: row.child.studentProfile?.admissionNo, className: row.child.studentProfile?.classRoom?.name, section: row.child.studentProfile?.classRoom?.section })) };
  }
  async setTeacherApprovalEnabled(user: JwtUser, enabled: boolean) {
    if (!this.admin(user)) throw new ForbiddenException('Only administrators can change visitor approval permissions.');
    if (typeof enabled !== 'boolean') throw new BadRequestException('Choose whether teachers may approve their own visitor requests.');
    return this.prisma.school.update({ where: { id: user.schoolId }, data: { teacherVisitorApprovalEnabled: enabled }, select: { teacherVisitorApprovalEnabled: true } });
  }
  async create(user: JwtUser, body: any, photo?: Express.Multer.File) {
    const name = String(body.visitorName ?? '').trim();
    const phone = String(body.visitorPhone ?? '').trim();
    const purpose = String(body.purpose ?? '').trim();
    const category = String(body.category ?? '').trim();
    const date = new Date(body.visitDate);
    const time = String(body.arrivalTime ?? '09:00').trim();
    const untilTime = String(body.departureTime ?? '16:00').trim();
    if (!name || name.length > 140) throw new BadRequestException('Enter the visitor name (up to 140 characters).');
    if (!/^[+\d][\d\s()+.-]{6,23}$/.test(phone)) throw new BadRequestException('Enter a valid visitor mobile number.');
    if (!CATEGORIES.includes(category)) throw new BadRequestException('Choose a valid visitor category.');
    if (!purpose || purpose.length > 1000) throw new BadRequestException('Enter the purpose of visit (up to 1000 characters).');
    if (Number.isNaN(date.getTime())) throw new BadRequestException('Choose a valid visit date.');
    if (date.toISOString().slice(0, 10) < new Date().toISOString().slice(0, 10)) throw new BadRequestException('Visitor appointments cannot be requested for a past date.');
    const validFrom = body.arrivalAt ? new Date(body.arrivalAt) : new Date(`${date.toISOString().slice(0, 10)}T${time}:00`);
    const validUntil = body.departureAt ? new Date(body.departureAt) : new Date(`${date.toISOString().slice(0, 10)}T${untilTime}:00`);
    if (Number.isNaN(validFrom.getTime()) || Number.isNaN(validUntil.getTime()) || validUntil <= validFrom || validUntil <= new Date()) throw new BadRequestException('Choose future visit times and make departure later than arrival.');
    const linkedStudentId = ['STUDENT', 'PARENT'].includes(user.role) ? await this.linkedStudent(user, body.linkedStudentId?.toString()) : null;
    if (user.role === 'STUDENT' && !['Parent / Guardian', 'Other'].includes(category)) throw new ForbiddenException('Students may request a parent, guardian or other visitor appointment.');
    if (category === 'Emergency' && !this.admin(user) && user.role !== 'STAFF') throw new ForbiddenException('Only reception or administrators can register emergency visitors.');
    const meetingPersonId = String(body.meetingPersonId ?? '').trim() || null;
    if (meetingPersonId) {
      const meetingPerson = await this.prisma.user.findFirst({ where: { id: meetingPersonId, schoolId: user.schoolId, status: 'ACTIVE', role: { in: ['ADMIN', 'TEACHER'] } }, select: { id: true } });
      if (!meetingPerson) throw new BadRequestException('Choose an active teacher or administrator at this school.');
    }
    let visitorPhotoKey: string | null = null;
    if (photo) {
      if (!['image/jpeg', 'image/png', 'image/webp'].includes(photo.mimetype)) throw new BadRequestException('Upload a JPG, PNG or WebP visitor photo.');
      visitorPhotoKey = await feedR2Storage.uploadPrivateBuffer({ buffer: photo.buffer, ownerId: user.id, originalName: photo.originalname, contentType: photo.mimetype, folder: 'visitor-passes' });
    }
    const idValue = String(body.governmentIdNumber ?? '').trim();
    const linkedStudent = linkedStudentId ? await this.prisma.user.findFirst({ where: { id: linkedStudentId, schoolId: user.schoolId }, select: { name: true, studentProfile: { select: { admissionNo: true, classRoom: { select: { name: true, section: true } } } } } }) : null;
    const created = await this.prisma.visitorPass.create({ data: {
      schoolId: user.schoolId,
      requesterId: user.id,
      meetingPersonId,
      linkedStudentId,
      visitorName: name,
      visitorPhone: phone,
      visitorEmail: String(body.visitorEmail ?? '').trim().slice(0, 180) || null,
      visitorPhotoKey,
      category,
      relationship: String(body.relationship ?? '').trim().slice(0, 60) || null,
      organization: String(body.organization ?? '').trim().slice(0, 180) || null,
      address: this.admin(user) ? String(body.address ?? '').trim().slice(0, 400) || null : null,
      governmentIdType: this.admin(user) ? String(body.governmentIdType ?? '').trim().slice(0, 50) || null : null,
      governmentIdHash: this.admin(user) && idValue ? await this.idHash(user.schoolId, idValue) : null,
      governmentIdLast4: this.admin(user) && idValue ? idValue.slice(-4) : null,
      purpose,
      department: String(body.department ?? '').trim().slice(0, 100) || null,
      className: linkedStudent?.studentProfile?.classRoom ? `${linkedStudent.studentProfile.classRoom.name}${linkedStudent.studentProfile.classRoom.section ? ` - ${linkedStudent.studentProfile.classRoom.section}` : ''}` : String(body.className ?? '').trim().slice(0, 100) || null,
      studentName: String(linkedStudent?.name ?? body.studentName ?? '').trim().slice(0, 140) || null,
      admissionNo: String(linkedStudent?.studentProfile?.admissionNo ?? body.admissionNo ?? '').trim().slice(0, 50) || null,
      visitDate: new Date(`${date.toISOString().slice(0, 10)}T00:00:00`),
      validFrom,
      validUntil,
      remarks: String(body.remarks ?? '').trim().slice(0, 1000) || null,
      status: 'PENDING',
    }, include: SELECT });
    await this.audit(created.id, user, 'REQUESTED', 'Visitor appointment request submitted.');
    const admins = await this.prisma.user.findMany({ where: { schoolId: user.schoolId, role: { in: ['ADMIN', 'SUPER_ADMIN'] }, status: 'ACTIVE' }, select: { id: true } });
    await this.notify(admins.map(row => row.id), user, 'VISITOR_REQUEST', 'New visitor request', `${name} requested a visit for ${validFrom.toLocaleString()}.`, created.id);
    if (created.meetingPersonId) await this.notify([created.meetingPersonId], user, 'VISITOR_REQUEST', 'Visitor appointment request', `${name} requested a meeting with you.`, created.id);
    return created;
  }
  private async publicPass(pass: any, user: JwtUser) {
    const value = { ...pass, governmentIdHash: undefined, governmentIdLast4: this.admin(user) ? pass.governmentIdLast4 : undefined, verificationCode: pass.requesterId === user.id || this.admin(user) || this.gate(user) || pass.meetingPersonId === user.id ? pass.verificationCode : undefined };
    delete value.visitorPhotoKey;
    value.visitorPhotoUrl = pass.visitorPhotoKey ? await feedR2Storage.signedReadUrl(pass.visitorPhotoKey) : null;
    return value;
  }
  async list(user: JwtUser, query: Record<string, string>) {
    await this.expireStale(user.schoolId);
    const page = Math.max(1, Number.parseInt(query.page || '', 10) || 1);
    const take = Math.min(100, Math.max(1, Number.parseInt(query.pageSize || '', 10) || 50));
    const visibility = await this.scope(user);
    const where: any = { schoolId: user.schoolId, ...(visibility.OR ? { AND: [{ OR: visibility.OR }] } : {}) };
    if (query.status && query.status !== 'ALL') where.status = query.status.toUpperCase();
    if (query.category && query.category !== 'ALL') where.category = query.category;
    if (query.search?.trim()) where.AND = [...(where.AND ?? []), { OR: [{ visitorName: { contains: query.search.trim(), mode: 'insensitive' } }, { visitorPhone: { contains: query.search.trim() } }, { passNumber: { contains: query.search.trim(), mode: 'insensitive' } }] }];
    if (query.from || query.to) {
      const from = query.from ? new Date(query.from) : undefined;
      const to = query.to ? new Date(query.to) : undefined;
      if ((from && Number.isNaN(from.getTime())) || (to && Number.isNaN(to.getTime()))) throw new BadRequestException('Invalid date filter.');
      where.visitDate = { ...(from ? { gte: from } : {}), ...(to ? { lte: to } : {}) };
    }
    const [total, rows] = await Promise.all([this.prisma.visitorPass.count({ where }), this.prisma.visitorPass.findMany({ where, include: SELECT, orderBy: [{ visitDate: 'desc' }, { createdAt: 'desc' }], skip: (page - 1) * take, take })]);
    return { items: await Promise.all(rows.map(row => this.publicPass(row, user))), total, page, pageSize: take, hasMore: page * take < total };
  }
  async exportReport(user: JwtUser, query: Record<string, string>) {
    if (!this.admin(user)) throw new ForbiddenException('Only administrators can export visitor reports.');
    const where: any = { schoolId: user.schoolId };
    if (query.status && query.status !== 'ALL') where.status = query.status.toUpperCase();
    if (query.category && query.category !== 'ALL') where.category = query.category;
    if (query.from || query.to) {
      const from = query.from ? new Date(query.from) : undefined;
      const to = query.to ? new Date(query.to) : undefined;
      if ((from && Number.isNaN(from.getTime())) || (to && Number.isNaN(to.getTime()))) throw new BadRequestException('Invalid date filter.');
      where.visitDate = { ...(from ? { gte: from } : {}), ...(to ? { lte: to } : {}) };
    }
    const rows = await this.prisma.visitorPass.findMany({ where, include: { meetingPerson: { select: { name: true } } }, orderBy: { visitDate: 'desc' }, take: 5000 });
    const columns = ['Pass Number', 'Visitor', 'Mobile', 'Category', 'Purpose', 'Meeting With', 'Class', 'Visit Date', 'Valid From', 'Valid Until', 'Status', 'Entry', 'Exit'];
    const quote = (value: unknown) => `"${String(value ?? '').replace(/"/g, '""')}"`;
    const csv = [columns, ...rows.map(row => [row.passNumber, row.visitorName, row.visitorPhone, row.category, row.purpose, row.meetingPerson?.name, row.className, row.visitDate.toISOString(), row.validFrom.toISOString(), row.validUntil.toISOString(), row.status, row.actualEntryAt?.toISOString(), row.actualExitAt?.toISOString()])].map(row => row.map(quote).join(',')).join('\r\n');
    const reportRows = rows.map(row => ({ passNumber: row.passNumber, visitorName: row.visitorName, visitorPhone: row.visitorPhone, category: row.category, purpose: row.purpose, meetingPerson: row.meetingPerson?.name ?? '', className: row.className ?? '', visitDate: row.visitDate.toISOString(), validFrom: row.validFrom.toISOString(), validUntil: row.validUntil.toISOString(), status: row.status, actualEntryAt: row.actualEntryAt?.toISOString() ?? '', actualExitAt: row.actualExitAt?.toISOString() ?? '' }));
    return { fileName: `visitor-report-${new Date().toISOString().slice(0, 10)}.csv`, csv, rows: reportRows };
  }
  async detail(user: JwtUser, id: string) { return this.publicPass(await this.allowed(user, id), user); }
  async dashboard(user: JwtUser) {
    await this.expireStale(user.schoolId);
    const now = new Date();
    const today = new Date(now.getFullYear(), now.getMonth(), now.getDate());
    const tomorrow = new Date(today.getTime() + 86400000);
    const where = { schoolId: user.schoolId, ...(await this.scope(user)) };
    const count = (extra: any) => this.prisma.visitorPass.count({ where: { ...where, ...extra } });
    const [totalVisitorsToday, pendingApproval, approvedVisitors, visitorsInside, checkedOut, rejectedRequests, cancelledRequests, scheduledVisits, emergencyVisitors, pendingVerification, invalidPasses, todayRows] = await Promise.all([
      count({ visitDate: { gte: today, lt: tomorrow } }), count({ status: 'PENDING' }), count({ status: 'APPROVED' }), count({ status: 'CHECKED_IN' }), count({ status: 'CHECKED_OUT' }), count({ status: 'REJECTED' }), count({ status: 'CANCELLED' }), count({ status: 'SCHEDULED', visitDate: { gte: today } }), count({ category: 'Emergency' }),
      this.prisma.visitorSecurityIncident.count({ where: { schoolId: user.schoolId, status: 'OPEN', ...(user.role === 'STAFF' ? { reporterId: user.id } : {}) } }),
      this.prisma.visitorSecurityIncident.count({ where: { schoolId: user.schoolId, incidentType: 'INVALID_PASS', ...(user.role === 'STAFF' ? { reporterId: user.id } : {}), createdAt: { gte: today, lt: tomorrow } } }),
      this.prisma.visitorPass.findMany({ where: { ...where, visitDate: { gte: today, lt: tomorrow } }, include: SELECT, orderBy: { validFrom: 'asc' }, take: 100 }),
    ]);
    return { totalVisitorsToday, pendingApproval, approvedVisitors, visitorsInside, checkedOut, rejectedRequests, cancelledRequests, scheduledVisits, emergencyVisitors, pendingVerification, invalidPasses, today: await Promise.all(todayRows.map(row => this.publicPass(row, user))) };
  }

  async incidents(user: JwtUser) {
    const where = { schoolId: user.schoolId, ...(user.role === 'STAFF' ? { reporterId: user.id } : {}) };
    const rows = await this.prisma.visitorSecurityIncident.findMany({ where, include: { reporter: { select: { id: true, name: true } }, pass: { select: { id: true, passNumber: true, visitorName: true, status: true } }, resolvedBy: { select: { id: true, name: true } } }, orderBy: { createdAt: 'desc' }, take: 100 });
    return rows;
  }

  async reportIncident(user: JwtUser, body: any) {
    if (!this.gate(user)) throw new ForbiddenException('Only reception or administrators can report security incidents.');
    const description = String(body.description ?? '').trim();
    if (description.length < 10 || description.length > 2000) throw new BadRequestException('Describe the incident in 10 to 2000 characters.');
    const passId = String(body.passId ?? '').trim() || null;
    if (passId) {
      const pass = await this.prisma.visitorPass.findFirst({ where: { id: passId, schoolId: user.schoolId } });
      if (!pass) throw new NotFoundException('The related visitor pass was not found.');
    }
    const incident = await this.prisma.visitorSecurityIncident.create({ data: {
      schoolId: user.schoolId,
      reporterId: user.id,
      passId,
      visitorName: String(body.visitorName ?? '').trim().slice(0, 140) || null,
      visitorPhone: String(body.visitorPhone ?? '').trim().slice(0, 24) || null,
      incidentType: String(body.incidentType ?? 'SUSPICIOUS_VISITOR').trim().slice(0, 60),
      description,
    }, include: { reporter: { select: { id: true, name: true } } } });
    if (passId) await this.audit(passId, user, 'SECURITY_INCIDENT_REPORTED', description);
    const admins = await this.prisma.user.findMany({ where: { schoolId: user.schoolId, role: { in: ['ADMIN', 'SUPER_ADMIN'] }, status: 'ACTIVE' }, select: { id: true } });
    await this.notify(admins.map(row => row.id), user, 'VISITOR_SECURITY_INCIDENT', 'Security incident reported', `${incident.visitorName || 'An unidentified visitor'}: ${description}`, incident.id);
    return incident;
  }

  async resolveIncident(user: JwtUser, id: string, body: any) {
    if (!this.admin(user)) throw new ForbiddenException('Only administrators can resolve security incidents.');
    const incident = await this.prisma.visitorSecurityIncident.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!incident) throw new NotFoundException('Security incident not found.');
    if (incident.status !== 'OPEN') throw new BadRequestException('This incident has already been resolved.');
    const resolution = String(body.resolution ?? '').trim();
    if (resolution.length < 3 || resolution.length > 1000) throw new BadRequestException('Enter a resolution between 3 and 1000 characters.');
    const updated = await this.prisma.visitorSecurityIncident.update({ where: { id }, data: { status: 'RESOLVED', resolution, resolvedById: user.id, resolvedAt: new Date() } });
    if (incident.passId) await this.audit(incident.passId, user, 'SECURITY_INCIDENT_RESOLVED', resolution);
    await this.notify([incident.reporterId], user, 'VISITOR_SECURITY_INCIDENT_RESOLVED', 'Security incident reviewed', 'An administrator reviewed your visitor security report.', incident.id);
    return updated;
  }
  async review(user: JwtUser, id: string, body: any) {
    const pass = await this.allowed(user, id);
    const decision = String(body.decision ?? '').toUpperCase();
    if (!['APPROVE', 'REJECT', 'HOLD'].includes(decision)) throw new BadRequestException('Choose approve, reject or hold.');
    if (pass.status !== 'PENDING' && pass.status !== 'ON_HOLD') throw new BadRequestException('This request is no longer awaiting approval.');
    if (pass.validUntil <= new Date()) throw new BadRequestException('This appointment time has passed. Reschedule it before approval.');
    if (!this.admin(user)) {
      const school = await this.prisma.school.findUnique({ where: { id: user.schoolId }, select: { teacherVisitorApprovalEnabled: true } });
      if (user.role !== 'TEACHER' || pass.meetingPersonId !== user.id || school?.teacherVisitorApprovalEnabled !== true) throw new ForbiddenException('Only administrators or permitted teachers can review visitor requests.');
    }
    if (body.meetingPersonId) {
      const meetingPerson = await this.prisma.user.findFirst({ where: { id: String(body.meetingPersonId), schoolId: user.schoolId, status: 'ACTIVE', role: { in: ['ADMIN', 'TEACHER'] } }, select: { id: true } });
      if (!meetingPerson) throw new BadRequestException('Choose an active teacher or administrator at this school.');
    }
    if (decision === 'REJECT' && !String(body.reason ?? '').trim()) throw new BadRequestException('Add a reason when rejecting a visitor request.');
    let passNumber = pass.passNumber;
    let verificationCode = pass.verificationCode;
    if (decision === 'APPROVE') {
      passNumber ||= `VP-${new Date().getFullYear()}-${randomBytes(6).toString('hex').toUpperCase()}`;
      verificationCode ||= randomBytes(32).toString('base64url');
    }
    const updated = await this.prisma.visitorPass.update({ where: { id }, data: { status: decision === 'APPROVE' ? (pass.validFrom > new Date() ? 'SCHEDULED' : 'APPROVED') : decision === 'REJECT' ? 'REJECTED' : 'ON_HOLD', approverId: user.id, approvedAt: decision === 'APPROVE' ? new Date() : null, passNumber, verificationCode, decisionReason: decision === 'REJECT' || decision === 'HOLD' ? String(body.reason ?? '').trim().slice(0, 500) || null : null, ...(body.meetingPersonId ? { meetingPersonId: String(body.meetingPersonId) } : {}) }, include: SELECT });
    await this.audit(id, user, `REQUEST_${decision}`, updated.decisionReason ?? undefined);
    await this.notify([pass.requesterId], user, `VISITOR_${decision}`, decision === 'APPROVE' ? 'Visitor request approved' : decision === 'REJECT' ? 'Visitor request rejected' : 'Visitor request on hold', decision === 'APPROVE' ? `Visitor pass ${passNumber} is ready.` : updated.decisionReason || 'Your visitor request status changed.', id);
    return this.publicPass(updated, user);
  }
  async reschedule(user: JwtUser, id: string, body: any) {
    const pass = await this.allowed(user, id);
    if (!this.admin(user) && pass.requesterId !== user.id && pass.meetingPersonId !== user.id) throw new ForbiddenException('You cannot reschedule this request.');
    if (!['PENDING', 'ON_HOLD', 'APPROVED', 'SCHEDULED'].includes(pass.status)) throw new BadRequestException('This visit cannot be rescheduled.');
    if (['PARENT', 'STUDENT'].includes(user.role) && !['PENDING', 'ON_HOLD'].includes(pass.status)) throw new BadRequestException('Only pending appointments can be rescheduled.');
    const date = new Date(body.visitDate);
    const arrival = String(body.arrivalTime ?? '').trim();
    const departure = String(body.departureTime ?? '').trim();
    if (Number.isNaN(date.getTime())) throw new BadRequestException('Choose a valid date.');
    const validFrom = body.arrivalAt ? new Date(body.arrivalAt) : new Date(`${date.toISOString().slice(0, 10)}T${arrival}:00`);
    const validUntil = body.departureAt ? new Date(body.departureAt) : new Date(`${date.toISOString().slice(0, 10)}T${departure}:00`);
    if (Number.isNaN(validFrom.getTime()) || Number.isNaN(validUntil.getTime()) || validUntil <= validFrom || validUntil <= new Date()) throw new BadRequestException('Enter future visit times and make departure later than arrival.');
    const updated = await this.prisma.visitorPass.update({ where: { id }, data: { visitDate: new Date(`${date.toISOString().slice(0, 10)}T00:00:00`), validFrom, validUntil, status: 'PENDING', approverId: null, approvedAt: null, reminderSentAt: null, passNumber: null, verificationCode: null, decisionReason: null }, include: SELECT });
    await this.audit(id, user, 'RESCHEDULED');
    const admins = await this.prisma.user.findMany({ where: { schoolId: user.schoolId, role: { in: ['ADMIN', 'SUPER_ADMIN'] }, status: 'ACTIVE' }, select: { id: true } });
    await this.notify([...admins.map(row => row.id), pass.requesterId, pass.meetingPersonId || ''], user, 'VISITOR_RESCHEDULED', 'Visitor visit rescheduled', `${pass.visitorName} requested a new visit time.`, id);
    return this.publicPass(updated, user);
  }
  async cancel(user: JwtUser, id: string, body: any) {
    const pass = await this.allowed(user, id);
    if (!this.admin(user) && pass.requesterId !== user.id) throw new ForbiddenException('Only the requester or an administrator can cancel this pass.');
    if (!this.admin(user) && !['PENDING', 'ON_HOLD'].includes(pass.status)) throw new BadRequestException('Only pending appointments can be cancelled by the requester.');
    if (['CHECKED_IN', 'CHECKED_OUT', 'CANCELLED', 'EXPIRED', 'REJECTED'].includes(pass.status)) throw new BadRequestException('This pass can no longer be cancelled.');
    const updated = await this.prisma.visitorPass.update({ where: { id }, data: { status: 'CANCELLED', cancelledAt: new Date(), decisionReason: String(body.reason ?? '').trim().slice(0, 500) || null }, include: SELECT });
    await this.audit(id, user, 'CANCELLED', updated.decisionReason ?? undefined);
    await this.notify([pass.requesterId, pass.meetingPersonId || ''], user, 'VISITOR_CANCELLED', 'Visitor pass cancelled', `${pass.visitorName}'s visit was cancelled.`, id);
    return this.publicPass(updated, user);
  }
  async verifyAtGate(user: JwtUser, code: string) {
    if (!this.gate(user)) throw new ForbiddenException('Only reception or administrators can verify visitor passes.');
    if (!code?.trim()) throw new BadRequestException('Scan or enter the visitor QR code.');
    const pass = await this.prisma.visitorPass.findFirst({ where: { schoolId: user.schoolId, verificationCode: code.trim() }, include: SELECT });
    if (!pass) {
      await this.reportIncident(user, { incidentType: 'INVALID_PASS', description: 'Reception scanned a QR code that does not match an active visitor pass.' });
      throw new NotFoundException('Invalid visitor pass. Do not allow campus entry.');
    }
    const now = new Date();
    if (pass.status !== 'CHECKED_IN' && pass.validFrom > now) throw new BadRequestException('This visitor pass is not valid yet.');
    if (['CANCELLED', 'REJECTED', 'EXPIRED'].includes(pass.status) || (pass.status !== 'CHECKED_IN' && pass.validUntil < now)) {
      if (!['CANCELLED', 'REJECTED', 'EXPIRED'].includes(pass.status) && pass.validUntil < now) await this.prisma.visitorPass.update({ where: { id: pass.id }, data: { status: 'EXPIRED' } });
      await this.audit(pass.id, user, 'INVALID_PASS_ATTEMPT', `Pass status: ${pass.status}`);
      await this.reportIncident(user, { passId: pass.id, visitorName: pass.visitorName, visitorPhone: pass.visitorPhone, incidentType: 'INVALID_PASS', description: `Visitor presented a ${pass.status.toLowerCase()} pass.` });
      throw new BadRequestException(`This visitor pass is ${pass.status.toLowerCase()}. Do not allow campus entry.`);
    }
    return this.publicPass(pass, user);
  }
  async gateAction(user: JwtUser, code: string, action: 'CHECKED_IN' | 'CHECKED_OUT') {
    const pass = await this.verifyAtGate(user, code);
    const now = new Date();
    if (action === 'CHECKED_IN' && !['APPROVED', 'SCHEDULED'].includes(pass.status)) throw new BadRequestException(pass.status === 'CHECKED_IN' ? 'This visitor is already checked in.' : 'Only an approved pass can be checked in.');
    if (action === 'CHECKED_OUT' && pass.status !== 'CHECKED_IN') throw new BadRequestException('This visitor is not currently checked in.');
    const result = await this.prisma.visitorPass.updateMany({
      where: action === 'CHECKED_IN'
        ? { id: pass.id, schoolId: user.schoolId, status: { in: ['APPROVED', 'SCHEDULED'] }, validFrom: { lte: now }, validUntil: { gte: now } }
        : { id: pass.id, schoolId: user.schoolId, status: 'CHECKED_IN' },
      data: action === 'CHECKED_IN' ? { status: 'CHECKED_IN', actualEntryAt: now } : { status: 'CHECKED_OUT', actualExitAt: now },
    });
    if (result.count !== 1) throw new BadRequestException(action === 'CHECKED_IN' ? 'This pass is already checked in or outside its valid visit time.' : 'This visitor is not currently checked in.');
    const updated = await this.prisma.visitorPass.findUniqueOrThrow({ where: { id: pass.id }, include: SELECT });
    await this.audit(pass.id, user, action);
    const admins = await this.prisma.user.findMany({ where: { schoolId: user.schoolId, role: { in: ['ADMIN', 'SUPER_ADMIN'] }, status: 'ACTIVE' }, select: { id: true } });
    await this.notify([...admins.map(row => row.id), pass.requesterId, pass.meetingPersonId || ''], user, `VISITOR_${action}`, action === 'CHECKED_IN' ? 'Visitor arrived at school' : 'Visitor checked out', `${pass.visitorName} ${action === 'CHECKED_IN' ? 'checked in' : 'checked out'}.`, pass.id);
    return this.publicPass(updated, user);
  }
}
