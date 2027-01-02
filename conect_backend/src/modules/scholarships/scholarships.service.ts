import { BadRequestException, ForbiddenException, Injectable, NotFoundException, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { PrismaService } from '../../database/prisma.service';
import { NotificationsService } from '../notifications/notifications.service';
import { feedR2Storage } from '../feeds/r2-storage.service';

const ADMIN = 'ADMIN';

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
    if (query.category) where.category = String(query.category);
    if (query.status) where.status = String(query.status).toUpperCase();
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
    if (!['TEACHER', ADMIN].includes(user.role)) throw new ForbiddenException('Only school administrators and teachers can view scholarship student profiles.');
    const classRoomIds = user.role === 'TEACHER' ? await this.teacherClasses(user) : null;
    return this.db.studentProfile.findMany({ where: { schoolId: user.schoolId, status: 'ACTIVE', ...(classRoomIds ? { classRoomId: { in: classRoomIds } } : {}) }, select: { id: true, admissionNo: true, rollNo: true, classRoom: { select: { name: true, section: true } }, user: { select: { name: true } } }, orderBy: [{ classRoom: { name: 'asc' } }, { admissionNo: 'asc' }] });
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
    const publicationStatus = String(body.status ?? (body.isActive === false ? 'INACTIVE' : 'ACTIVE')).toUpperCase();
    if (!['DRAFT', 'ACTIVE', 'INACTIVE', 'CLOSED'].includes(publicationStatus)) throw new BadRequestException('Choose a valid scholarship status.');
    const isActive = publicationStatus === 'ACTIVE';
    const data = { name, code, category, description, provider: body.provider ? String(body.provider).trim() : null, academicYear: String(body.academicYear ?? '').trim() || '2026-2027', classRoomIds: Array.isArray(body.classRoomIds) ? body.classRoomIds.map(String) : [], eligibleCategories: Array.isArray(body.eligibleCategories) ? body.eligibleCategories.map(String) : [], amount, isFullScholarship: body.isFullScholarship === true, applicationStart: start, deadline, eligibility: body.eligibility ?? null, requiredDocuments: body.requiredDocuments ?? [], seats, terms: body.terms ? String(body.terms) : null, contact: body.contact ? String(body.contact) : null, isActive, status: publicationStatus };
    try {
      const previous = id ? await this.owned(user, id) : null;
      const saved = id ? await this.db.scholarship.update({ where: { id }, data }) : await this.db.scholarship.create({ data: { ...data, schoolId: user.schoolId, createdById: user.id } });
      await this.db.scholarshipAudit.create({ data: { schoolId: user.schoolId, scholarshipId: saved.id, actorId: user.id, action: !id ? 'CREATED' : previous?.status !== publicationStatus ? `STATUS_${publicationStatus}` : 'UPDATED', details: { status: publicationStatus } } });
      if (saved.isActive && (!previous || previous.status !== 'ACTIVE')) {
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
    if (submit && user.role === 'PARENT' && body.parentConsent !== true) throw new BadRequestException('Parent consent is required before submitting this application.');
    const documents = Array.isArray(body.documents) ? body.documents : [];
    if (documents.length > 12) throw new BadRequestException('Upload up to 12 application documents.');
    const ownPrefix = `scholarships/${user.id.replace(/[^a-zA-Z0-9_-]/g, '_')}/`;
    if (documents.some((document: any) => typeof document?.key !== 'string' || !document.key.startsWith(ownPrefix))) throw new ForbiddenException('Each application document must be uploaded from this account.');
    const existing = await this.db.scholarshipApplication.findUnique({ where: { scholarshipId_studentProfileId: { scholarshipId: id, studentProfileId: student.id } }, select: { status: true } });
    if (existing && !['DRAFT', 'DOCUMENTS_REQUIRED'].includes(existing.status)) throw new BadRequestException('Submitted applications cannot be edited. Contact the school if you need to correct your information.');
    const data = { schoolId: user.schoolId, studentProfileId: student.id, applicantUserId: student.userId, submittedById: user.id, status, academicPercentage: this.optionalNumber(body.academicPercentage), familyAnnualIncome: this.optionalNumber(body.familyAnnualIncome), attendancePercent: this.optionalNumber(body.attendancePercent), studentCategory: body.studentCategory ? String(body.studentCategory) : null, parentConsent: user.role === 'PARENT' && body.parentConsent === true, teacherVerificationStatus: 'PENDING', teacherRemarks: null, teacherVerifiedById: null, teacherVerifiedAt: null, answers: body.answers ?? null, documents, submittedAt: submit ? new Date() : null };
    const row = await this.db.scholarshipApplication.upsert({ where: { scholarshipId_studentProfileId: { scholarshipId: id, studentProfileId: student.id } }, create: { scholarshipId: id, ...data }, update: { ...data, ...(submit ? {} : { submittedAt: null }) } });
    await this.db.scholarshipAudit.create({ data: { schoolId: user.schoolId, scholarshipId: id, applicationId: row.id, actorId: user.id, action: status } });
    if (submit) {
      const teacherProfiles = student.classRoomId ? await this.db.teacherProfile.findMany({ where: { schoolId: user.schoolId, status: 'ACTIVE', classRoomIds: { has: student.classRoomId } }, select: { userId: true } }) : [];
      const teacherIds = teacherProfiles.map(x => x.userId);
      if (teacherIds.length) {
        await this.notifications.createNotifications(teacherIds, { actorId: user.id, type: 'SCHOLARSHIP', title: 'Application needs teacher verification', message: `A student submitted an application for ${scholarship.name}. Verify the academic details and documents, then forward it to the administrator.`, entityId: row.id, entityType: 'Scholarship' });
      } else {
        const admins = await this.db.user.findMany({ where: { schoolId: user.schoolId, role: ADMIN, status: 'ACTIVE' }, select: { id: true } });
        await this.notifications.createNotifications(admins.map(x => x.id), { actorId: user.id, type: 'SCHOLARSHIP', title: 'Scholarship application needs review', message: `No class teacher is assigned. Review the application for ${scholarship.name}.`, entityId: row.id, entityType: 'Scholarship' });
      }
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
  async verifyApplication(user: JwtUser, id: string, body: any) {
    if (user.role !== 'TEACHER') throw new ForbiddenException('Only teachers can verify scholarship applications.');
    const classRoomIds = await this.teacherClasses(user);
    const row = await this.db.scholarshipApplication.findFirst({
      where: { id, schoolId: user.schoolId, student: { classRoomId: { in: classRoomIds } } },
      include: { scholarship: true, student: { include: { user: true } } },
    });
    if (!row) throw new NotFoundException('Application not found in your assigned classes.');
    if (row.status === 'DRAFT') throw new BadRequestException('Only submitted applications can be teacher verified.');
    if (['APPROVED', 'REJECTED', 'DISBURSED'].includes(row.status)) throw new BadRequestException('Finalized applications cannot be teacher verified.');
    const decision = String(body.decision ?? '').toUpperCase();
    if (!['VERIFIED', 'CORRECTION_REQUIRED'].includes(decision)) throw new BadRequestException('Choose verify or request correction.');
    const remarks = String(body.remarks ?? '').trim();
    if (remarks.length > 2000) throw new BadRequestException('Teacher remarks must be 2,000 characters or fewer.');
    if (decision === 'CORRECTION_REQUIRED' && !remarks) throw new BadRequestException('Explain what needs correction.');
    const status = decision === 'VERIFIED' ? 'TEACHER_VERIFIED' : 'DOCUMENTS_REQUIRED';
    const saved = await this.db.$transaction(async tx => {
      const updated = await tx.scholarshipApplication.update({ where: { id }, data: { status, teacherVerificationStatus: decision, teacherRemarks: remarks || null, teacherVerifiedById: user.id, teacherVerifiedAt: new Date() } });
      await tx.scholarshipAudit.create({ data: { schoolId: user.schoolId, scholarshipId: row.scholarshipId, applicationId: id, actorId: user.id, action: `TEACHER_${decision}`, details: { remarks } } });
      return updated;
    });
    const parents = await this.db.parentChild.findMany({ where: { childId: row.student.userId, parent: { schoolId: user.schoolId } }, select: { parentId: true } });
    const recipients = decision === 'VERIFIED'
      ? await this.db.user.findMany({ where: { schoolId: user.schoolId, role: ADMIN, status: 'ACTIVE' }, select: { id: true } })
      : [{ id: row.student.userId }, ...parents.map(parent => ({ id: parent.parentId }))];
    await this.notifications.createNotifications(recipients.map(recipient => recipient.id), { actorId: user.id, type: 'SCHOLARSHIP', title: decision === 'VERIFIED' ? 'Application forwarded for admin review' : 'Scholarship application needs corrections', message: decision === 'VERIFIED' ? `${row.student.user.name}'s application for ${row.scholarship.name} passed teacher verification and is ready for admin review.` : `Corrections are needed for ${row.scholarship.name}: ${remarks}`, entityId: id, entityType: 'Scholarship' });
    return saved;
  }
  async applicationHistory(user: JwtUser, id: string) {
    const application = await this.db.scholarshipApplication.findFirst({
      where: { id, schoolId: user.schoolId },
      select: { studentProfileId: true, student: { select: { userId: true, classRoomId: true } } },
    });
    if (!application) throw new NotFoundException('Application not found.');
    if (user.role === 'STUDENT' && application.student.userId !== user.id) throw new ForbiddenException('This application is not yours.');
    if (user.role === 'PARENT') await this.student(user, application.studentProfileId);
    if (user.role === 'TEACHER') {
      const ids = await this.teacherClasses(user);
      if (!application.student.classRoomId || !ids.includes(application.student.classRoomId)) throw new ForbiddenException('This student is outside your assigned classes.');
    }
    if (!['ADMIN', 'TEACHER', 'STUDENT', 'PARENT'].includes(user.role)) throw new ForbiddenException('This account cannot view application history.');
    return this.db.scholarshipAudit.findMany({ where: { schoolId: user.schoolId, applicationId: id }, include: { actor: { select: { name: true, role: true } } }, orderBy: { createdAt: 'desc' } });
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
    if (!row) throw new NotFoundException('Application not found.'); const status = String(body.status ?? '').toUpperCase(); if (!['UNDER_REVIEW', 'DOCUMENTS_REQUIRED', 'ELIGIBLE', 'APPROVED', 'REJECTED', 'DISBURSED'].includes(status)) throw new BadRequestException('Choose a valid review status.');
    const remarks = String(body.remarks ?? '').trim(); if (status === 'REJECTED' && !remarks) throw new BadRequestException('Enter the rejection reason.');
    if (['ELIGIBLE', 'APPROVED'].includes(status) && row.teacherVerificationStatus !== 'VERIFIED') throw new BadRequestException('A teacher must verify and forward this application before it can be approved.');
    if (status === 'DISBURSED' && row.status !== 'APPROVED') throw new BadRequestException('Only approved applications can be marked as disbursed.');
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
    const now = new Date();
    if (user.role === ADMIN) {
      const [total, active, upcoming, applications, pending, approved, rejected, distributed, disbursed, beneficiaries] = await Promise.all([
        this.db.scholarship.count({ where: { schoolId: user.schoolId } }),
        this.db.scholarship.count({ where: { schoolId: user.schoolId, status: 'ACTIVE', isActive: true } }),
        this.db.scholarship.count({ where: { schoolId: user.schoolId, isActive: true, applicationStart: { gt: now } } }),
        this.db.scholarshipApplication.count({ where: { schoolId: user.schoolId } }),
        this.db.scholarshipApplication.count({ where: { schoolId: user.schoolId, status: { in: ['SUBMITTED', 'UNDER_REVIEW', 'DOCUMENTS_REQUIRED', 'ELIGIBLE', 'TEACHER_VERIFIED'] } } }),
        this.db.scholarshipApplication.count({ where: { schoolId: user.schoolId, status: 'APPROVED' } }),
        this.db.scholarshipApplication.count({ where: { schoolId: user.schoolId, status: 'REJECTED' } }),
        this.db.scholarship.aggregate({ where: { schoolId: user.schoolId, isActive: true }, _sum: { amount: true } }),
        this.db.scholarshipApplication.aggregate({ where: { schoolId: user.schoolId, status: 'DISBURSED' }, _sum: { disbursedAmount: true } }),
        this.db.scholarshipApplication.count({ where: { schoolId: user.schoolId, status: { in: ['APPROVED', 'DISBURSED'] } } }),
      ]);
      return { total, active, upcoming, applications, pending, approved, rejected, totalAmount: distributed._sum.amount ?? 0, disbursedAmount: disbursed._sum.disbursedAmount ?? 0, beneficiaries };
    }
    if (user.role === 'TEACHER') {
      const classRoomIds = await this.teacherClasses(user);
      const applicationWhere = { schoolId: user.schoolId, student: { classRoomId: { in: classRoomIds } } };
      const soon = new Date(now.getTime() + 14 * 24 * 60 * 60 * 1000);
      const [assigned, pendingVerification, verified, corrections, eligibleStudents, upcomingDeadlines] = await Promise.all([
        this.db.scholarshipApplication.count({ where: applicationWhere }),
        this.db.scholarshipApplication.count({ where: { ...applicationWhere, teacherVerificationStatus: 'PENDING', status: { in: ['SUBMITTED', 'UNDER_REVIEW', 'DOCUMENTS_REQUIRED'] } } }),
        this.db.scholarshipApplication.count({ where: { ...applicationWhere, teacherVerificationStatus: 'VERIFIED' } }),
        this.db.scholarshipApplication.count({ where: { ...applicationWhere, teacherVerificationStatus: 'CORRECTION_REQUIRED' } }),
        this.db.studentProfile.count({ where: { schoolId: user.schoolId, status: 'ACTIVE', classRoomId: { in: classRoomIds } } }),
        this.db.scholarship.count({ where: { schoolId: user.schoolId, isActive: true, deadline: { gt: now, lte: soon }, OR: [{ classRoomIds: { isEmpty: true } }, { classRoomIds: { hasSome: classRoomIds } }] } }),
      ]);
      return { assigned, pendingVerification, verified, corrections, eligibleStudents, upcomingDeadlines, total: eligibleStudents, active: eligibleStudents, applications: assigned, pending: pendingVerification, approved: verified, rejected: corrections, totalAmount: 0, disbursedAmount: 0, beneficiaries: verified };
    }
    const available = await this.list(user, {});
    const rows = await this.applications(user, {});
    const approved = rows.filter(row => ['APPROVED', 'DISBURSED'].includes(row.status)).length;
    const disbursedAmount = rows.filter(row => row.status === 'DISBURSED').reduce((sum, row) => sum + (row.disbursedAmount ?? 0), 0);
    return { total: available.length, active: available.length, eligible: available.length, applications: rows.length, pending: rows.filter(row => !['APPROVED', 'REJECTED', 'DISBURSED'].includes(row.status)).length, approved, rejected: rows.filter(row => row.status === 'REJECTED').length, totalAmount: 0, disbursedAmount, beneficiaries: approved };
  }
  async upload(user: JwtUser, file: Express.Multer.File) { if (!['STUDENT', 'PARENT'].includes(user.role)) throw new ForbiddenException('Only students and parents can upload application documents.'); if (file.size > 12 * 1024 * 1024) throw new BadRequestException('Documents must be 12 MB or smaller.'); const key = await feedR2Storage.uploadPrivateBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype, folder: 'scholarships' }); return { key, name: file.originalname, size: file.size, contentType: file.mimetype }; }
}
