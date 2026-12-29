import { BadRequestException, ForbiddenException, Injectable, NotFoundException, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { PrismaService } from '../../database/prisma.service';
import { NotificationsService } from '../notifications/notifications.service';
import { feedR2Storage } from '../feeds/r2-storage.service';

const ADMIN = 'ADMIN';
const statuses = ['DRAFT', 'SUBMITTED', 'UNDER_REVIEW', 'DOCUMENTS_REQUIRED', 'ELIGIBLE', 'APPROVED', 'REJECTED', 'DISBURSED'];

@Injectable()
export class ScholarshipsService implements OnModuleInit, OnModuleDestroy {
  private reminderTimer?: NodeJS.Timeout;
  constructor(private readonly db: PrismaService, private readonly notifications: NotificationsService) {}
  onModuleInit() {
    this.reminderTimer = setInterval(() => { void this.sendDeadlineReminders().catch(() => undefined); }, 6 * 60 * 60 * 1000);
    void this.sendDeadlineReminders().catch(() => undefined);
  }
  onModuleDestroy() { if (this.reminderTimer) clearInterval(this.reminderTimer); }
  private async sendDeadlineReminders() {
    const now = new Date();
    const due = new Date(now.getTime() + 48 * 60 * 60 * 1000);
    const scholarships = await this.db.scholarship.findMany({ where: { isActive: true, deadline: { gt: now, lte: due } }, select: { id: true, schoolId: true, name: true, deadline: true, createdById: true } });
    for (const scholarship of scholarships) {
      const recipients = await this.db.user.findMany({ where: { schoolId: scholarship.schoolId, role: { in: ['STUDENT', 'PARENT'] }, status: 'ACTIVE' }, select: { id: true } });
      if (!recipients.length) continue;
      const alreadyNotified = await this.db.notification.findMany({ where: { recipientId: { in: recipients.map(row => row.id) }, entityId: scholarship.id, entityType: 'Scholarship', type: 'SCHOLARSHIP_DEADLINE', createdAt: { gte: new Date(now.getFullYear(), now.getMonth(), now.getDate()) } }, select: { recipientId: true } });
      const notified = new Set(alreadyNotified.map(row => row.recipientId));
      const remaining = recipients.map(row => row.id).filter(id => !notified.has(id));
      await this.notifications.createNotifications(remaining, { actorId: scholarship.createdById, type: 'SCHOLARSHIP_DEADLINE', title: 'Scholarship deadline approaching', message: `Applications for ${scholarship.name} close on ${scholarship.deadline.toLocaleDateString()}.`, entityId: scholarship.id, entityType: 'Scholarship' });
    }
  }
  private admin(user: JwtUser) { if (user.role !== ADMIN) throw new ForbiddenException('Only school administrators can manage scholarships.'); }
  private async owned(user: JwtUser, id: string) {
    const row = await this.db.scholarship.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Scholarship not found in this school.');
    return row;
  }
  private async student(user: JwtUser, requested?: string) {
    if (user.role === 'STUDENT') {
      const row = await this.db.studentProfile.findFirst({ where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' } });
      if (!row || (requested && requested !== row.id)) throw new ForbiddenException('Student profile not found in this school.');
      return row;
    }
    if (user.role !== 'PARENT' || !requested) throw new BadRequestException('Choose one of your linked children.');
    const link = await this.db.parentChild.findFirst({ where: { parentId: user.id, child: { schoolId: user.schoolId, studentProfile: { is: { id: requested, status: 'ACTIVE' } } } }, select: { child: { select: { studentProfile: true } } } });
    if (!link?.child.studentProfile) throw new ForbiddenException('This student is not linked to your parent account.');
    return link.child.studentProfile;
  }
  private async teacherClasses(user: JwtUser) {
    const profile = await this.db.teacherProfile.findFirst({ where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' }, select: { classRoomIds: true } });
    if (!profile) throw new ForbiddenException('Active teacher profile not found.');
    return profile.classRoomIds;
  }
  async list(user: JwtUser, query: any) {
    const where: any = { schoolId: user.schoolId };
    if (user.role !== ADMIN) where.isActive = true;
    if (query.academicYear) where.academicYear = String(query.academicYear);
    if (query.search) where.OR = [{ name: { contains: String(query.search), mode: 'insensitive' } }, { code: { contains: String(query.search), mode: 'insensitive' } }];
    const rows = await this.db.scholarship.findMany({ where, include: { _count: { select: { applications: true } } }, orderBy: { deadline: 'asc' } });
    if (user.role === 'TEACHER') {
      const ids = await this.teacherClasses(user);
      return rows.filter(row => !row.classRoomIds.length || row.classRoomIds.some(id => ids.includes(id)));
    }
    return rows;
  }
  async children(user: JwtUser) {
    if (user.role !== 'PARENT') throw new ForbiddenException('Only parents can list linked children.');
    const links = await this.db.parentChild.findMany({
      where: { parentId: user.id, child: { schoolId: user.schoolId } },
      select: { child: { select: { id: true, name: true, studentProfile: { select: { id: true, admissionNo: true, classRoom: { select: { name: true, section: true } } } } } } },
    });
    return links.map(link => ({ ...link.child, studentProfile: link.child.studentProfile })).filter(row => row.studentProfile);
  }
  async students(user: JwtUser) {
    if (user.role !== 'TEACHER') throw new ForbiddenException('Only teachers can view their assigned students.');
    const classRoomIds = await this.teacherClasses(user);
    return this.db.studentProfile.findMany({ where: { schoolId: user.schoolId, status: 'ACTIVE', classRoomId: { in: classRoomIds } }, select: { id: true, admissionNo: true, rollNo: true, classRoom: { select: { name: true, section: true } }, user: { select: { name: true } } }, orderBy: [{ classRoom: { name: 'asc' } }, { admissionNo: 'asc' }] });
  }
  async classes(user: JwtUser) {
    this.admin(user);
    return this.db.classRoom.findMany({ where: { schoolId: user.schoolId }, select: { id: true, name: true, section: true, academicYear: true }, orderBy: [{ academicYear: 'desc' }, { name: 'asc' }, { section: 'asc' }] });
  }
  async save(user: JwtUser, body: any, id?: string) {
    this.admin(user);
    const name = String(body.name ?? '').trim(); const code = String(body.code ?? '').trim().toUpperCase();
    const category = String(body.category ?? '').trim(); const description = String(body.description ?? '').trim();
    const amount = Number(body.amount); const start = new Date(body.applicationStart); const deadline = new Date(body.deadline);
    if (!name || name.length > 160 || !code || code.length > 40 || !category || !description) throw new BadRequestException('Enter a name, unique ID, category and description.');
    if (!Number.isFinite(amount) || amount < 0 || amount > 100000000) throw new BadRequestException('Enter a valid scholarship amount.');
    if (Number.isNaN(start.getTime()) || Number.isNaN(deadline.getTime()) || deadline < start) throw new BadRequestException('Enter valid application dates.');
    const seats = body.seats == null || body.seats === '' ? null : Number(body.seats);
    if (seats != null && (!Number.isInteger(seats) || seats < 1)) throw new BadRequestException('Available seats must be a positive whole number.');
    const data = { name, code, category, description, provider: body.provider ? String(body.provider).trim() : null, academicYear: String(body.academicYear ?? '').trim() || '2026-2027', classRoomIds: Array.isArray(body.classRoomIds) ? body.classRoomIds.map(String) : [], eligibleCategories: Array.isArray(body.eligibleCategories) ? body.eligibleCategories.map(String) : [], amount, isFullScholarship: body.isFullScholarship === true, applicationStart: start, deadline, eligibility: body.eligibility ?? null, requiredDocuments: body.requiredDocuments ?? [], seats, terms: body.terms ? String(body.terms) : null, contact: body.contact ? String(body.contact) : null, isActive: body.isActive !== false };
    try {
      const saved = id ? await (async () => { await this.owned(user, id); return this.db.scholarship.update({ where: { id }, data }); })() : await this.db.scholarship.create({ data: { ...data, schoolId: user.schoolId, createdById: user.id } });
      await this.db.scholarshipAudit.create({ data: { schoolId: user.schoolId, scholarshipId: saved.id, actorId: user.id, action: id ? 'UPDATED' : 'CREATED' } });
      if (!id && saved.isActive) {
        const recipients = await this.db.user.findMany({ where: { schoolId: user.schoolId, role: { in: ['STUDENT', 'PARENT'] }, status: 'ACTIVE' }, select: { id: true } });
        await this.notifications.createNotifications(recipients.map(x => x.id), { actorId: user.id, type: 'SCHOLARSHIP', title: 'New scholarship available', message: `${saved.name} is open until ${saved.deadline.toLocaleDateString()}.`, entityId: saved.id, entityType: 'Scholarship' });
      }
      return saved;
    } catch (error: any) { if (error?.code === 'P2002') throw new BadRequestException('That scholarship ID is already in use.'); throw error; }
  }
  async remove(user: JwtUser, id: string) { this.admin(user); await this.owned(user, id); const count = await this.db.scholarshipApplication.count({ where: { scholarshipId: id } }); if (count) throw new BadRequestException('Scholarships with applications cannot be deleted. Deactivate it to preserve application history.'); await this.db.scholarship.delete({ where: { id } }); return { success: true }; }
  async eligibility(user: JwtUser, id: string, profileId?: string) {
    const scholarship = await this.owned(user, id);
    let target: any;
    if (user.role === ADMIN) { if (!profileId) throw new BadRequestException('Choose a student profile.'); target = await this.db.studentProfile.findFirst({ where: { id: profileId, schoolId: user.schoolId, status: 'ACTIVE' }, include: { classRoom: true } }); }
    else if (user.role === 'TEACHER') { const ids = await this.teacherClasses(user); if (!profileId) throw new BadRequestException('Choose a student profile.'); target = await this.db.studentProfile.findFirst({ where: { id: profileId, schoolId: user.schoolId, classRoomId: { in: ids } }, include: { classRoom: true } }); }
    else target = await this.student(user, profileId);
    if (!target) throw new ForbiddenException('Student is outside your school or assigned classes.');
    const reasons: string[] = []; const pending: string[] = []; const criteria = scholarship.eligibility as any ?? {};
    if (scholarship.classRoomIds.length && !scholarship.classRoomIds.includes(target.classRoomId ?? '')) reasons.push('Student class is not included.');
    const application = await this.db.scholarshipApplication.findUnique({ where: { scholarshipId_studentProfileId: { scholarshipId: id, studentProfileId: target.id } }, select: { academicPercentage: true, familyAnnualIncome: true, attendancePercent: true, studentCategory: true } });
    if (Number(criteria.minimumPercentage) > 0) {
      if (application?.academicPercentage == null) pending.push('Academic percentage needs verification.');
      else if (application.academicPercentage < Number(criteria.minimumPercentage)) reasons.push(`Academic percentage is below ${criteria.minimumPercentage}%.`);
    }
    if (Number(criteria.maximumFamilyIncome) > 0) {
      if (application?.familyAnnualIncome == null) pending.push('Family income needs verification.');
      else if (application.familyAnnualIncome > Number(criteria.maximumFamilyIncome)) reasons.push(`Annual family income exceeds ₹${criteria.maximumFamilyIncome}.`);
    }
    if (Number(criteria.minimumAttendance) > 0) {
      if (application?.attendancePercent == null) pending.push('Attendance needs verification.');
      else if (application.attendancePercent < Number(criteria.minimumAttendance)) reasons.push(`Attendance is below ${criteria.minimumAttendance}%.`);
    }
    if (Array.isArray(scholarship.eligibleCategories) && scholarship.eligibleCategories.length) {
      if (!application?.studentCategory) pending.push('Student category needs verification.');
      else if (!scholarship.eligibleCategories.includes(application.studentCategory)) reasons.push('Student category is not included.');
    }
    return { eligible: reasons.length === 0 && pending.length === 0, pendingVerification: pending.length > 0, reasons: [...reasons, ...pending], studentProfileId: target.id };
  }
  async apply(user: JwtUser, id: string, body: any) {
    if (!['STUDENT', 'PARENT'].includes(user.role)) throw new ForbiddenException('Only students or their linked parents can apply.');
    const scholarship = await this.owned(user, id); const student = await this.student(user, body.studentProfileId);
    if (!scholarship.isActive || new Date() < scholarship.applicationStart || new Date() > scholarship.deadline) throw new BadRequestException('Applications for this scholarship are not currently open.');
    if (scholarship.classRoomIds.length && !scholarship.classRoomIds.includes(student.classRoomId ?? '')) throw new BadRequestException('This student class is not eligible to apply.');
    const submit = body.submit === true; const status = submit ? 'SUBMITTED' : 'DRAFT';
    const documents = Array.isArray(body.documents) ? body.documents : [];
    if (documents.length > 12) throw new BadRequestException('Upload up to 12 application documents.');
    const ownPrefix = `scholarships/${user.id.replace(/[^a-zA-Z0-9_-]/g, '_')}/`;
    if (documents.some((document: any) => typeof document?.key !== 'string' || !document.key.startsWith(ownPrefix))) throw new ForbiddenException('Each application document must be uploaded from this account.');
    const existing = await this.db.scholarshipApplication.findUnique({ where: { scholarshipId_studentProfileId: { scholarshipId: id, studentProfileId: student.id } }, select: { status: true } });
    if (existing && !['DRAFT', 'DOCUMENTS_REQUIRED'].includes(existing.status)) throw new BadRequestException('Submitted applications cannot be edited. Contact the school if you need to correct your information.');
    const data = { schoolId: user.schoolId, studentProfileId: student.id, applicantUserId: student.userId, submittedById: user.id, status, academicPercentage: this.optionalNumber(body.academicPercentage), familyAnnualIncome: this.optionalNumber(body.familyAnnualIncome), attendancePercent: this.optionalNumber(body.attendancePercent), studentCategory: body.studentCategory ? String(body.studentCategory) : null, answers: body.answers ?? null, documents, submittedAt: submit ? new Date() : null };
    const row = await this.db.scholarshipApplication.upsert({ where: { scholarshipId_studentProfileId: { scholarshipId: id, studentProfileId: student.id } }, create: { scholarshipId: id, ...data }, update: { ...data, ...(submit ? {} : { submittedAt: null }) } });
    await this.db.scholarshipAudit.create({ data: { schoolId: user.schoolId, scholarshipId: id, applicationId: row.id, actorId: user.id, action: status } });
    if (submit) {
      const admins = await this.db.user.findMany({ where: { schoolId: user.schoolId, role: ADMIN, status: 'ACTIVE' }, select: { id: true } });
      await this.notifications.createNotifications(admins.map(x => x.id), { actorId: user.id, type: 'SCHOLARSHIP', title: 'Scholarship application submitted', message: `An application for ${scholarship.name} is ready for review.`, entityId: row.id, entityType: 'Scholarship' });
      if (student.userId !== user.id) await this.notifications.createNotification({ recipientId: student.userId, actorId: user.id, type: 'SCHOLARSHIP', title: 'Application submitted', message: `Your application for ${scholarship.name} was submitted.`, entityId: row.id, entityType: 'Scholarship' });
    }
    return row;
  }
  private optionalNumber(value: any) { if (value == null || value === '') return null; const number = Number(value); if (!Number.isFinite(number) || number < 0) throw new BadRequestException('Application values must be valid non-negative numbers.'); return number; }
  async applications(user: JwtUser, query: any) {
    const where: any = { schoolId: user.schoolId, ...(query.status ? { status: String(query.status).toUpperCase() } : {}), ...(query.scholarshipId ? { scholarshipId: String(query.scholarshipId) } : {}) };
    if (user.role === 'STUDENT') { const row = await this.student(user); where.studentProfileId = row.id; }
    if (user.role === 'PARENT') {
      const links = await this.db.parentChild.findMany({
        where: { parentId: user.id, child: { schoolId: user.schoolId } },
        select: { child: { select: { studentProfile: { select: { id: true } } } } },
      });
      where.studentProfileId = { in: links.map(x => x.child.studentProfile?.id).filter(Boolean) };
    }
    if (user.role === 'TEACHER') { const ids = await this.teacherClasses(user); where.student = { classRoomId: { in: ids } }; }
    if (query.search) where.OR = [{ student: { user: { name: { contains: String(query.search), mode: 'insensitive' } } }}, { scholarship: { name: { contains: String(query.search), mode: 'insensitive' } } }];
    return this.db.scholarshipApplication.findMany({ where, include: { scholarship: true, student: { include: { user: { select: { id: true, name: true, email: true } }, classRoom: true } }, reviewer: { select: { name: true } } }, orderBy: { updatedAt: 'desc' } });
  }
  async reportRows(user: JwtUser) {
    this.admin(user);
    return this.db.scholarshipApplication.findMany({ where: { schoolId: user.schoolId }, include: { scholarship: { select: { name: true } }, student: { select: { admissionNo: true, user: { select: { name: true } }, classRoom: { select: { name: true, section: true } } } } }, orderBy: [{ scholarship: { name: 'asc' } }, { createdAt: 'desc' }] });
  }
  async documentLink(user: JwtUser, id: string, index: number) {
    if (!Number.isInteger(index) || index < 0 || index > 20) throw new BadRequestException('Document not found.');
    const application = await this.db.scholarshipApplication.findFirst({ where: { id, schoolId: user.schoolId }, select: { studentProfileId: true, student: { select: { userId: true, classRoomId: true } }, documents: true } });
    if (!application) throw new NotFoundException('Application not found.');
    if (user.role === 'PARENT') await this.student(user, application.studentProfileId);
    else if (user.role === 'STUDENT' && application.student.userId !== user.id) throw new ForbiddenException('This application is not yours.');
    else if (user.role === 'TEACHER') { const ids = await this.teacherClasses(user); if (!application.student.classRoomId || !ids.includes(application.student.classRoomId)) throw new ForbiddenException('This student is outside your assigned classes.'); }
    else if (!['ADMIN', 'TEACHER', 'STUDENT', 'PARENT'].includes(user.role)) throw new ForbiddenException('This account cannot view application documents.');
    const documents = Array.isArray(application.documents) ? application.documents as any[] : [];
    const key = documents[index]?.key;
    if (typeof key !== 'string' || !key.startsWith('scholarships/')) throw new NotFoundException('Document not found.');
    return { url: await feedR2Storage.signedReadUrl(key, 600), name: String(documents[index].name ?? 'Scholarship document') };
  }
  async review(user: JwtUser, id: string, body: any) {
    this.admin(user); const row = await this.db.scholarshipApplication.findFirst({ where: { id, schoolId: user.schoolId }, include: { scholarship: true, student: { include: { user: true } } } });
    if (!row) throw new NotFoundException('Application not found.'); const status = String(body.status ?? '').toUpperCase(); if (!statuses.filter(s => s !== 'DRAFT').includes(status)) throw new BadRequestException('Choose a valid review status.');
    const remarks = String(body.remarks ?? '').trim(); if (status === 'REJECTED' && !remarks) throw new BadRequestException('Enter the rejection reason.');
    const amount = body.disbursedAmount == null ? undefined : Number(body.disbursedAmount); if (amount !== undefined && (!Number.isFinite(amount) || amount < 0 || amount > row.scholarship.amount)) throw new BadRequestException('Enter a valid disbursement amount.');
    const saved = await this.db.$transaction(async tx => { const updated = await tx.scholarshipApplication.update({ where: { id }, data: { status, reviewRemarks: remarks || null, rejectionReason: status === 'REJECTED' ? remarks : null, reviewedById: user.id, reviewedAt: new Date(), ...(amount !== undefined ? { disbursedAmount: amount } : {}), ...(status === 'DISBURSED' ? { disbursedAt: new Date(), disbursedAmount: amount ?? row.disbursedAmount ?? row.scholarship.amount } : {}) } }); await tx.scholarshipAudit.create({ data: { schoolId: user.schoolId, scholarshipId: row.scholarshipId, applicationId: id, actorId: user.id, action: status, details: { remarks } } }); return updated; });
    const message = status === 'DOCUMENTS_REQUIRED' ? `Additional documents are required for ${row.scholarship.name}.` : status === 'APPROVED' ? `Your ${row.scholarship.name} application has been approved.` : status === 'REJECTED' ? `Your ${row.scholarship.name} application was not approved. ${remarks}` : status === 'DISBURSED' ? `The scholarship funds for ${row.scholarship.name} have been marked as disbursed.` : `Your ${row.scholarship.name} application status is ${status.toLowerCase().replaceAll('_', ' ')}.`;
    const parents = await this.db.parentChild.findMany({ where: { childId: row.student.userId, parent: { schoolId: user.schoolId } }, select: { parentId: true } });
    await this.notifications.createNotifications([row.student.userId, ...parents.map(x => x.parentId)], { actorId: user.id, type: 'SCHOLARSHIP', title: 'Scholarship application update', message, entityId: id, entityType: 'Scholarship' });
    return saved;
  }
  async recommend(user: JwtUser, id: string, body: any) {
    if (user.role !== 'TEACHER') throw new ForbiddenException('Only teachers can recommend students.'); const ids = await this.teacherClasses(user); await this.owned(user, id);
    const student = await this.db.studentProfile.findFirst({ where: { id: String(body.studentProfileId ?? ''), schoolId: user.schoolId, classRoomId: { in: ids } } }); if (!student) throw new ForbiddenException('Student is outside your assigned classes.');
    const remarks = String(body.remarks ?? '').trim(); if (remarks.length > 1000) throw new BadRequestException('Recommendation remarks are too long.');
    const result = await this.db.scholarshipRecommendation.upsert({ where: { scholarshipId_studentProfileId_teacherId: { scholarshipId: id, studentProfileId: student.id, teacherId: user.id } }, create: { schoolId: user.schoolId, scholarshipId: id, studentProfileId: student.id, teacherId: user.id, remarks }, update: { remarks, status: 'RECOMMENDED' } });
    const parents = await this.db.parentChild.findMany({ where: { childId: student.userId, parent: { schoolId: user.schoolId } }, select: { parentId: true } }); await this.notifications.createNotifications(parents.map(x => x.parentId), { actorId: user.id, type: 'SCHOLARSHIP', title: 'Scholarship opportunity', message: 'A teacher recommended your child for a scholarship. Open Scholarships to review the opportunity.', entityId: id, entityType: 'Scholarship' }); return result;
  }
  async dashboard(user: JwtUser) {
    if (user.role === ADMIN) { const [total, active, applications, pending, approved, rejected, distributed, disbursed, beneficiaries] = await Promise.all([this.db.scholarship.count({ where: { schoolId: user.schoolId } }), this.db.scholarship.count({ where: { schoolId: user.schoolId, isActive: true } }), this.db.scholarshipApplication.count({ where: { schoolId: user.schoolId } }), this.db.scholarshipApplication.count({ where: { schoolId: user.schoolId, status: { in: ['SUBMITTED', 'UNDER_REVIEW', 'DOCUMENTS_REQUIRED', 'ELIGIBLE'] } } }), this.db.scholarshipApplication.count({ where: { schoolId: user.schoolId, status: 'APPROVED' } }), this.db.scholarshipApplication.count({ where: { schoolId: user.schoolId, status: 'REJECTED' } }), this.db.scholarship.aggregate({ where: { schoolId: user.schoolId, isActive: true }, _sum: { amount: true } }), this.db.scholarshipApplication.aggregate({ where: { schoolId: user.schoolId, status: 'DISBURSED' }, _sum: { disbursedAmount: true } }), this.db.scholarshipApplication.count({ where: { schoolId: user.schoolId, status: { in: ['APPROVED', 'DISBURSED'] } } })]); return { total, active, applications, pending, approved, rejected, totalAmount: distributed._sum.amount ?? 0, disbursedAmount: disbursed._sum.disbursedAmount ?? 0, beneficiaries }; }
    const available = await this.list(user, {}); const rows = await this.applications(user, {}); return { total: available.length, active: available.length, applications: rows.length, pending: rows.filter(x => !['APPROVED', 'REJECTED', 'DISBURSED'].includes(x.status)).length, approved: rows.filter(x => ['APPROVED', 'DISBURSED'].includes(x.status)).length, rejected: rows.filter(x => x.status === 'REJECTED').length, totalAmount: 0, disbursedAmount: rows.filter(x => x.status === 'DISBURSED').reduce((sum, x) => sum + (x.disbursedAmount ?? 0), 0), beneficiaries: rows.filter(x => ['APPROVED', 'DISBURSED'].includes(x.status)).length };
  }
  async upload(user: JwtUser, file: Express.Multer.File) { if (!['STUDENT', 'PARENT'].includes(user.role)) throw new ForbiddenException('Only students and parents can upload application documents.'); if (file.size > 12 * 1024 * 1024) throw new BadRequestException('Documents must be 12 MB or smaller.'); const key = await feedR2Storage.uploadPrivateBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype, folder: 'scholarships' }); return { key, name: file.originalname, size: file.size, contentType: file.mimetype }; }
}
