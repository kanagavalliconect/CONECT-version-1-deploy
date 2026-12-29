import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { PrismaService } from '../../database/prisma.service';
import { NotificationsService } from '../notifications/notifications.service';
import { feedR2Storage } from '../feeds/r2-storage.service';

const EMPLOYEE_ROLES = ['TEACHER', 'STAFF'];
const ACTIVE_REQUESTS = ['PENDING'];
const TERMINAL_STATUSES = ['APPROVED', 'REJECTED', 'CANCELLED'];

@Injectable()
export class SchoolLeavesService {
  constructor(private readonly prisma: PrismaService, private readonly notifications: NotificationsService) {}

  private admin(user: JwtUser) {
    if (user.role !== 'ADMIN') throw new ForbiddenException('Only school administrators can manage leave policies and approvals.');
  }

  private async studentFor(user: JwtUser, studentProfileId?: string) {
    if (user.role === 'STUDENT') {
      const profile = await this.prisma.studentProfile.findFirst({ where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' }, select: { id: true, userId: true } });
      if (!profile || (studentProfileId && studentProfileId !== profile.id)) throw new ForbiddenException('Student profile not found in this school.');
      return profile;
    }
    if (user.role !== 'PARENT' || !studentProfileId) throw new BadRequestException('Choose a linked student.');
    const link = await this.prisma.parentChild.findFirst({
      where: { parentId: user.id, child: { schoolId: user.schoolId, studentProfile: { is: { id: studentProfileId, schoolId: user.schoolId, status: 'ACTIVE' } } } },
      select: { child: { select: { studentProfile: { select: { id: true, userId: true } } } } },
    });
    const profile = link?.child.studentProfile;
    if (!profile) throw new ForbiddenException('This student is not linked to your parent account.');
    return profile;
  }

  private async applicantUserIds(user: JwtUser) {
    if (user.role === 'ADMIN') return undefined;
    if (user.role === 'PARENT') {
      const links = await this.prisma.parentChild.findMany({ where: { parentId: user.id, child: { schoolId: user.schoolId } }, select: { childId: true } });
      return links.map(link => link.childId);
    }
    return [user.id];
  }

  async policies(user: JwtUser) {
    const role = user.role === 'PARENT' ? 'STUDENT' : user.role;
    // Give a school a usable first-run request type without bypassing review.
    // Only create this starter when the school has never configured a policy
    // for the role; an administrator's disabled policies remain respected.
    if (['STUDENT', ...EMPLOYEE_ROLES].includes(role)) {
      const configured = await this.prisma.leavePolicy.findFirst({
        where: { schoolId: user.schoolId, applicableRole: role },
        select: { id: true },
      });
      if (!configured) {
        await this.prisma.leavePolicy.upsert({
          where: {
            schoolId_applicableRole_leaveType: {
              schoolId: user.schoolId,
              applicableRole: role,
              leaveType: 'General Leave',
            },
          },
          create: {
            schoolId: user.schoolId,
            applicableRole: role,
            leaveType: 'General Leave',
            maximumDays: null,
            advanceNoticeDays: 0,
            requiresDocument: false,
            isPaid: null,
            markAttendanceOnApproval: false,
            allowHalfDay: false,
            isActive: true,
          },
          update: {},
        });
      }
    }
    return this.prisma.leavePolicy.findMany({ where: { schoolId: user.schoolId, ...(user.role === 'ADMIN' ? {} : { applicableRole: role, isActive: true }) }, orderBy: [{ applicableRole: 'asc' }, { leaveType: 'asc' }] });
  }

  async savePolicy(user: JwtUser, body: any, id?: string) {
    this.admin(user);
    const applicableRole = String(body.applicableRole ?? '').toUpperCase();
    const leaveType = String(body.leaveType ?? '').trim();
    if (!['STUDENT', ...EMPLOYEE_ROLES].includes(applicableRole)) throw new BadRequestException('Choose Student, Teacher, or Staff.');
    if (!leaveType || leaveType.length > 60) throw new BadRequestException('Enter a leave type up to 60 characters.');
    const maximumDays = body.maximumDays === '' || body.maximumDays == null ? null : Number(body.maximumDays);
    const advanceNoticeDays = Number(body.advanceNoticeDays ?? 0);
    if (maximumDays != null && (!Number.isInteger(maximumDays) || maximumDays < 1 || maximumDays > 365)) throw new BadRequestException('Maximum days must be between 1 and 365, or empty for no configured balance.');
    if (!Number.isInteger(advanceNoticeDays) || advanceNoticeDays < 0 || advanceNoticeDays > 365) throw new BadRequestException('Advance notice must be between 0 and 365 days.');
    const data = { applicableRole, leaveType, maximumDays, advanceNoticeDays, requiresDocument: Boolean(body.requiresDocument), isPaid: body.isPaid == null ? null : Boolean(body.isPaid), markAttendanceOnApproval: Boolean(body.markAttendanceOnApproval), allowHalfDay: Boolean(body.allowHalfDay), isActive: body.isActive !== false };
    if (id) {
      const existing = await this.prisma.leavePolicy.findFirst({ where: { id, schoolId: user.schoolId } });
      if (!existing) throw new NotFoundException('Leave policy not found.');
      return this.prisma.leavePolicy.update({ where: { id }, data });
    }
    return this.prisma.leavePolicy.upsert({ where: { schoolId_applicableRole_leaveType: { schoolId: user.schoolId, applicableRole, leaveType } }, create: { schoolId: user.schoolId, ...data }, update: data });
  }

  async create(user: JwtUser, body: any) {
    if (!['STUDENT', 'PARENT', ...EMPLOYEE_ROLES].includes(user.role)) throw new ForbiddenException('This account cannot apply for school leave.');
    const applicantRole = user.role === 'PARENT' ? 'STUDENT' : user.role;
    const leaveType = String(body.leaveType ?? '').trim();
    const reason = String(body.reason ?? '').trim();
    const fromDate = new Date(body.fromDate);
    const toDate = new Date(body.toDate);
    if (!leaveType || leaveType.length > 60) throw new BadRequestException('Choose a leave type.');
    if (!reason || reason.length > 4000) throw new BadRequestException('Enter a reason up to 4000 characters.');
    if (Number.isNaN(fromDate.getTime()) || Number.isNaN(toDate.getTime())) throw new BadRequestException('Choose valid leave dates.');
    fromDate.setHours(0, 0, 0, 0); toDate.setHours(0, 0, 0, 0);
    if (toDate < fromDate) throw new BadRequestException('The end date must be on or after the start date.');
    const halfDay = body.halfDay === true;
    if (halfDay && fromDate.getTime() !== toDate.getTime()) throw new BadRequestException('Half-day leave must start and end on the same date.');
    const totalDays = halfDay ? 0.5 : Math.floor((toDate.getTime() - fromDate.getTime()) / 86400000) + 1;
    const policy = await this.prisma.leavePolicy.findFirst({ where: { schoolId: user.schoolId, applicableRole: applicantRole, leaveType, isActive: true } });
    if (!policy) throw new BadRequestException('This leave type is not currently configured by your school.');
    if (halfDay && !policy.allowHalfDay) throw new BadRequestException('Half-day leave is not enabled for this leave type.');
    if (policy.maximumDays != null && totalDays > policy.maximumDays) throw new BadRequestException(`This policy allows up to ${policy.maximumDays} days per request.`);
    if (policy.requiresDocument && !body.attachmentKey) throw new BadRequestException('This leave type requires a supporting document.');
    if (body.attachmentKey && !this.ownsAttachment(user.id, String(body.attachmentKey))) throw new ForbiddenException('Supporting document does not belong to this account.');
    const notice = Math.ceil((fromDate.getTime() - new Date().setHours(0, 0, 0, 0)) / 86400000);
    if (notice < policy.advanceNoticeDays) throw new BadRequestException(`Apply at least ${policy.advanceNoticeDays} day(s) in advance for this leave type.`);

    let applicantId = user.id;
    let studentProfileId: string | null = null;
    if (applicantRole === 'STUDENT') {
      const student = await this.studentFor(user, body.studentProfileId);
      applicantId = student.userId;
      studentProfileId = student.id;
    } else if (applicantRole === 'TEACHER') {
      const teacher = await this.prisma.teacherProfile.findFirst({ where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' }, select: { userId: true } });
      if (!teacher) throw new ForbiddenException('Active teacher profile not found.');
    } else {
      const staff = await this.prisma.staffProfile.findFirst({ where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' }, select: { userId: true } });
      if (!staff) throw new ForbiddenException('Active staff profile not found.');
    }

    const overlap = await this.prisma.teacherLeave.findFirst({ where: { schoolId: user.schoolId, teacherId: applicantId, status: { notIn: ['REJECTED', 'CANCELLED'] }, fromDate: { lte: toDate }, toDate: { gte: fromDate } }, select: { id: true } });
    if (overlap) throw new BadRequestException('This applicant already has a pending or approved leave that overlaps these dates.');
    const request = await this.prisma.$transaction(async tx => {
      const created = await tx.teacherLeave.create({ data: {
        schoolId: user.schoolId, teacherId: applicantId, applicantRole, studentProfileId, leaveType,
        totalDays, fromDate, toDate, reason, attachmentKey: body.attachmentKey ?? null,
        appliedById: user.id, status: 'PENDING',
      } });
      await tx.schoolLeaveAudit.create({ data: { schoolId: user.schoolId, leaveRequestId: created.id, actorId: user.id, action: 'SUBMITTED' } });
      return created;
    });
    const admins = await this.prisma.user.findMany({ where: { schoolId: user.schoolId, role: 'ADMIN', status: 'ACTIVE' }, select: { id: true } });
    const name = (await this.prisma.user.findFirst({ where: { id: applicantId, schoolId: user.schoolId }, select: { name: true } }))?.name ?? 'Applicant';
    await this.notifications.createNotifications(admins.map(admin => admin.id), { actorId: user.id, type: 'SCHOOL_LEAVE', title: 'Leave request needs review', message: `${name} requested ${leaveType} from ${fromDate.toLocaleDateString()} to ${toDate.toLocaleDateString()}.`, entityId: request.id, entityType: 'SchoolLeave' });
    return { ...request, reference: request.id };
  }

  private ownsAttachment(userId: string, key: string) {
    const safeOwner = userId.replace(/[^a-zA-Z0-9_-]/g, '_').slice(0, 80) || 'user';
    return key.startsWith(`school-leave/${safeOwner}/`);
  }

  async uploadAttachment(user: JwtUser, file: Express.Multer.File) {
    if (!['STUDENT', 'PARENT', ...EMPLOYEE_ROLES].includes(user.role)) throw new ForbiddenException('This account cannot attach leave documents.');
    const allowed = ['application/pdf', 'image/jpeg', 'image/png'];
    if (!allowed.includes(file.mimetype)) throw new BadRequestException('Upload a PDF, JPG, or PNG document.');
    const attachmentKey = await feedR2Storage.uploadPrivateBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype, folder: 'school-leave' });
    return { attachmentKey };
  }

  async requests(user: JwtUser, query: any = {}) {
    const applicantIds = await this.applicantUserIds(user);
    const where: any = { schoolId: user.schoolId, ...(applicantIds ? { teacherId: { in: applicantIds } } : {}) };
    if (user.role === 'PARENT') where.applicantRole = 'STUDENT';
    if (query.status && ['PENDING', ...TERMINAL_STATUSES].includes(String(query.status).toUpperCase())) where.status = String(query.status).toUpperCase();
    if (query.applicantRole && user.role === 'ADMIN' && ['STUDENT', ...EMPLOYEE_ROLES].includes(String(query.applicantRole).toUpperCase())) where.applicantRole = String(query.applicantRole).toUpperCase();
    if (query.leaveType) where.leaveType = String(query.leaveType);
    if (query.from || query.to) {
      const from = query.from ? new Date(query.from) : undefined;
      const to = query.to ? new Date(query.to) : undefined;
      if ((from && Number.isNaN(from.getTime())) || (to && Number.isNaN(to.getTime()))) throw new BadRequestException('Invalid date filter.');
      if (query.overlap === 'true' && from && to) {
        where.fromDate = { lte: to };
        where.toDate = { gte: from };
      } else {
        where.fromDate = { ...(from ? { gte: from } : {}), ...(to ? { lte: to } : {}) };
      }
    }
    const rows = await this.prisma.teacherLeave.findMany({
      where,
      include: { auditHistory: { orderBy: { createdAt: 'asc' }, select: { action: true, actorId: true, remarks: true, createdAt: true } } },
      orderBy: { createdAt: 'desc' },
      take: 200,
    });
    const applicantUserIds = [...new Set(rows.map(row => row.teacherId))];
    const [people, students, teachers, staff] = await Promise.all([
      this.prisma.user.findMany({ where: { schoolId: user.schoolId, id: { in: applicantUserIds } }, select: { id: true, name: true, username: true } }),
      this.prisma.studentProfile.findMany({ where: { schoolId: user.schoolId, id: { in: rows.map(row => row.studentProfileId).filter(Boolean) as string[] } }, select: { id: true, rollNo: true, admissionNo: true, classRoom: { select: { name: true, section: true } } } }),
      this.prisma.teacherProfile.findMany({ where: { schoolId: user.schoolId, userId: { in: applicantUserIds } }, select: { userId: true, employeeNo: true } }),
      this.prisma.staffProfile.findMany({ where: { schoolId: user.schoolId, userId: { in: applicantUserIds } }, select: { userId: true, employeeNo: true, designation: true, department: true } }),
    ]);
    const names = new Map(people.map(person => [person.id, person]));
    const studentMap = new Map(students.map(student => [student.id, student]));
    const teacherMap = new Map(teachers.map(person => [person.userId, person]));
    const staffMap = new Map(staff.map(person => [person.userId, person]));
    const mapped = await Promise.all(rows.map(async row => {
      const student = row.studentProfileId ? studentMap.get(row.studentProfileId) : undefined;
      const staffProfile = staffMap.get(row.teacherId);
      const person = names.get(row.teacherId);
      return {
        ...row,
        applicantId: row.teacherId,
        applicantName: person?.name ?? 'Applicant',
        applicantUsername: person?.username,
        employeeNo: teacherMap.get(row.teacherId)?.employeeNo ?? staffProfile?.employeeNo ?? null,
        designation: staffProfile?.designation ?? null,
        department: staffProfile?.department ?? null,
        student: student ? { id: student.id, rollNo: student.rollNo, admissionNo: student.admissionNo, className: student.classRoom?.name, section: student.classRoom?.section } : null,
        attachmentUrl: row.attachmentKey ? await feedR2Storage.signedReadUrl(row.attachmentKey) : null,
      };
    }));
    const search = String(query.search ?? '').trim().toLowerCase();
    return search ? mapped.filter(row => [row.applicantName, row.applicantUsername, row.employeeNo, row.student?.admissionNo, row.student?.rollNo, row.student?.className, row.student?.section, row.designation, row.department].some(value => String(value ?? '').toLowerCase().includes(search))) : mapped;
  }

  async review(user: JwtUser, id: string, status: 'APPROVED' | 'REJECTED', body: any) {
    this.admin(user);
    const remarks = String(body.remarks ?? '').trim();
    if (status === 'REJECTED' && !remarks) throw new BadRequestException('A rejection reason is required.');
    if (remarks.length > 2000) throw new BadRequestException('Remarks must be 2000 characters or fewer.');
    const row = await this.prisma.teacherLeave.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Leave request not found.');
    if (row.status !== 'PENDING') throw new BadRequestException('Only pending leave requests can be reviewed.');
    const policy = await this.prisma.leavePolicy.findFirst({ where: { schoolId: user.schoolId, applicableRole: row.applicantRole, leaveType: row.leaveType, isActive: true } });
    const updated = await this.prisma.$transaction(async tx => {
      const result = await tx.teacherLeave.updateMany({ where: { id, schoolId: user.schoolId, status: 'PENDING' }, data: { status, reviewedById: user.id, approvedBy: status === 'APPROVED' ? user.id : null, reviewedAt: new Date(), approvalRemarks: status === 'APPROVED' ? remarks || null : null, rejectionRemarks: status === 'REJECTED' ? remarks : null } });
      if (result.count !== 1) throw new BadRequestException('This request has already been reviewed. Refresh and try again.');
      await tx.schoolLeaveAudit.create({ data: { schoolId: row.schoolId, leaveRequestId: id, actorId: user.id, action: status, remarks: remarks || null } });
      if (status === 'APPROVED' && policy?.markAttendanceOnApproval) await this.applyLeaveAttendance(tx, row, user.id);
      return tx.teacherLeave.findUnique({ where: { id } });
    });
    const recipientIds = [row.teacherId];
    if (row.applicantRole === 'STUDENT') {
      const parents = await this.prisma.parentChild.findMany({ where: { childId: row.teacherId, parent: { schoolId: user.schoolId } }, select: { parentId: true } });
      recipientIds.push(...parents.map(parent => parent.parentId));
    }
    await this.notifications.createNotifications(recipientIds, { actorId: user.id, type: 'SCHOOL_LEAVE', title: status === 'APPROVED' ? 'Leave approved' : 'Leave rejected', message: `${row.leaveType} (${row.fromDate.toLocaleDateString()}–${row.toDate.toLocaleDateString()}) was ${status.toLowerCase()}.${remarks ? ` ${remarks}` : ''}`, entityId: id, entityType: 'SchoolLeave' });
    return updated;
  }

  private async applyLeaveAttendance(tx: any, row: any, adminId: string) {
    const day = new Date(row.fromDate); day.setHours(0, 0, 0, 0);
    const last = new Date(row.toDate); last.setHours(0, 0, 0, 0);
    while (day <= last) {
      if (row.applicantRole === 'STUDENT') {
        const exists = await tx.attendance.findFirst({ where: { schoolId: row.schoolId, studentId: row.teacherId, date: day, session: 'MORNING' } });
        if (!exists) await tx.attendance.create({ data: { schoolId: row.schoolId, studentId: row.teacherId, date: day, session: 'MORNING', status: 'LEAVE', markedById: adminId, leaveRequestId: row.id, ...(row.studentProfileId ? { classRoomId: (await tx.studentProfile.findUnique({ where: { id: row.studentProfileId }, select: { classRoomId: true } }))?.classRoomId } : {}) } });
      } else if (row.applicantRole === 'TEACHER') {
        const exists = await tx.teacherAttendance.findUnique({ where: { teacherId_date_session: { teacherId: row.teacherId, date: day, session: 'MORNING' } } });
        if (!exists) await tx.teacherAttendance.create({ data: { schoolId: row.schoolId, teacherId: row.teacherId, date: day, session: 'MORNING', status: 'LEAVE', leaveRequestId: row.id } });
      } else if (row.applicantRole === 'STAFF') {
        const exists = await tx.schoolEmployeeAttendance.findUnique({ where: { schoolId_employeeId_date: { schoolId: row.schoolId, employeeId: row.teacherId, date: day } } });
        if (!exists) await tx.schoolEmployeeAttendance.create({ data: { schoolId: row.schoolId, employeeId: row.teacherId, employeeRole: 'STAFF', date: day, status: 'LEAVE', leaveRequestId: row.id } });
      }
      day.setDate(day.getDate() + 1);
    }
  }

  async cancel(user: JwtUser, id: string) {
    const row = await this.prisma.teacherLeave.findFirst({ where: { id, schoolId: user.schoolId } });
    if (!row) throw new NotFoundException('Leave request not found.');
    if (row.applicantRole === 'STUDENT' && user.role === 'PARENT') {
      await this.studentFor(user, row.studentProfileId ?? undefined);
    } else if (row.teacherId !== user.id) throw new ForbiddenException('You cannot cancel another user’s leave request.');
    if (!['PENDING', 'APPROVED'].includes(row.status)) throw new BadRequestException('Only pending or approved leave requests can be cancelled.');
    const updated = await this.prisma.$transaction(async tx => {
      const saved = await tx.teacherLeave.update({ where: { id }, data: { status: 'CANCELLED', cancelledAt: new Date() } });
      await tx.schoolLeaveAudit.create({ data: { schoolId: row.schoolId, leaveRequestId: id, actorId: user.id, action: 'CANCELLED' } });
      await tx.attendance.deleteMany({ where: { leaveRequestId: id } });
      await tx.teacherAttendance.deleteMany({ where: { leaveRequestId: id } });
      await tx.schoolEmployeeAttendance.deleteMany({ where: { leaveRequestId: id } });
      return saved;
    });
    const admins = await this.prisma.user.findMany({ where: { schoolId: user.schoolId, role: 'ADMIN', status: 'ACTIVE' }, select: { id: true } });
    await this.notifications.createNotifications(admins.map(admin => admin.id), { actorId: user.id, type: 'SCHOOL_LEAVE', title: 'Leave request cancelled', message: `${row.leaveType} from ${row.fromDate.toLocaleDateString()} to ${row.toDate.toLocaleDateString()} was cancelled.`, entityId: id, entityType: 'SchoolLeave' });
    return updated;
  }

  async dashboard(user: JwtUser) {
    const ids = await this.applicantUserIds(user);
    const where: any = { schoolId: user.schoolId, ...(ids ? { teacherId: { in: ids } } : {}) };
    if (user.role === 'PARENT') where.applicantRole = 'STUDENT';
    const [total, pending, approved, rejected, policies, approvedRows] = await Promise.all([
      this.prisma.teacherLeave.count({ where }),
      this.prisma.teacherLeave.count({ where: { ...where, status: 'PENDING' } }),
      this.prisma.teacherLeave.count({ where: { ...where, status: 'APPROVED' } }),
      this.prisma.teacherLeave.count({ where: { ...where, status: 'REJECTED' } }),
      this.balance(user),
      this.prisma.teacherLeave.findMany({ where: { ...where, status: 'APPROVED', fromDate: { lte: new Date() }, toDate: { gte: new Date(new Date().setHours(0, 0, 0, 0)) } }, select: { applicantRole: true } }),
    ]);
    return { total, pending, approved, rejected, studentsOnLeaveToday: approvedRows.filter(row => row.applicantRole === 'STUDENT').length, employeesOnLeaveToday: approvedRows.filter(row => row.applicantRole !== 'STUDENT').length, balances: policies };
  }

  async balance(user: JwtUser) {
    if (user.role === 'ADMIN' || user.role === 'PARENT') return [];
    const role = user.role;
    const policies = await this.prisma.leavePolicy.findMany({ where: { schoolId: user.schoolId, applicableRole: role, isActive: true, maximumDays: { not: null } } });
    const year = new Date(); year.setMonth(0, 1); year.setHours(0, 0, 0, 0);
    return Promise.all(policies.map(async policy => {
      const rows = await this.prisma.teacherLeave.findMany({ where: { schoolId: user.schoolId, teacherId: user.id, leaveType: policy.leaveType, status: 'APPROVED', fromDate: { gte: year } }, select: { totalDays: true } });
      const used = rows.reduce((sum, row) => sum + row.totalDays, 0);
      return { leaveType: policy.leaveType, entitlement: policy.maximumDays, used, remaining: Math.max(0, (policy.maximumDays ?? 0) - used) };
    }));
  }

  async calendar(user: JwtUser, query: any) {
    const from = query.from ? new Date(query.from) : new Date(new Date().getFullYear(), new Date().getMonth(), 1);
    const to = query.to ? new Date(query.to) : new Date(new Date().getFullYear(), new Date().getMonth() + 1, 0, 23, 59, 59);
    if (Number.isNaN(from.getTime()) || Number.isNaN(to.getTime()) || to < from) throw new BadRequestException('Choose a valid calendar date range.');
    const rows = await this.requests(user, { from: from.toISOString(), to: to.toISOString(), overlap: 'true', ...(user.role === 'ADMIN' ? {} : { status: 'APPROVED' }) });
    return rows.filter(row => row.fromDate <= to && row.toDate >= from);
  }
}
