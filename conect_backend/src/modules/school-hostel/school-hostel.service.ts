import { BadRequestException, ForbiddenException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { NotificationsService } from '../notifications/notifications.service';

const ADMIN = 'ADMIN';
@Injectable()
export class SchoolHostelService {
  constructor(private readonly prisma: PrismaService, private readonly notifications: NotificationsService) {}
  private admin(u: JwtUser) { if (u.role !== ADMIN) throw new ForbiddenException('Only school administrators can manage hostel setup.'); }
  private async ownedStudent(u: JwtUser, studentId?: string) {
    if (u.role === 'STUDENT') {
      const p = await this.prisma.studentProfile.findFirst({ where: { schoolId: u.schoolId, userId: u.id, status: 'ACTIVE' }, select: { id: true } });
      if (!p || (studentId && studentId !== p.id)) throw new ForbiddenException('Student record not found in this school.');
      return p.id;
    }
    if (u.role === 'PARENT') {
      if (!studentId) throw new BadRequestException('Select a linked child.');
      const link = await this.prisma.parentChild.findFirst({ where: { parentId: u.id, child: { schoolId: u.schoolId, studentProfile: { is: { id: studentId, schoolId: u.schoolId, status: 'ACTIVE' } } } }, select: { id: true } });
      if (!link) throw new ForbiddenException('This student is not linked to your parent account.');
      return studentId;
    }
    if (!studentId) throw new BadRequestException('Student is required.');
    const p = await this.prisma.studentProfile.findFirst({ where: { id: studentId, schoolId: u.schoolId, status: 'ACTIVE' }, select: { id: true } });
    if (!p) throw new NotFoundException('Student was not found in this school.');
    return p.id;
  }
  async hostels(u: JwtUser) {
    return this.prisma.schoolHostel.findMany({ where: { schoolId: u.schoolId, active: true }, include: { blocks: { include: { rooms: { include: { beds: true } } } } }, orderBy: { name: 'asc' } });
  }
  async dashboard(u: JwtUser) {
    let studentId: string | undefined;
    if (u.role === 'STUDENT') studentId = await this.ownedStudent(u);
    const where: any = { schoolId: u.schoolId, ...(studentId ? { studentId } : {}) };
    if (u.role === 'PARENT') { const links = await this.prisma.parentChild.findMany({ where: { parentId: u.id, child: { schoolId: u.schoolId } }, select: { childId: true } }); const ps = await this.prisma.studentProfile.findMany({ where: { schoolId: u.schoolId, userId: { in: links.map(x => x.childId) } }, select: { id: true } }); where.studentId = { in: ps.map(x => x.id) }; }
    if (u.role === 'TEACHER') { const rows = await this.prisma.hostelAllocation.findMany({ where: { schoolId: u.schoolId, status: 'ACTIVE', bed: { room: { block: { hostel: { wardenId: u.id } } } } }, select: { studentId: true } }); where.studentId = { in: rows.map(x => x.studentId) }; }
    const [hostels, applications, requests, attendance, notices, allocation] = await Promise.all([
      this.prisma.schoolHostel.count({ where: { schoolId: u.schoolId, active: true } }),
      this.prisma.hostelApplication.count({ where: { ...where, status: 'PENDING' } }),
      this.prisma.hostelRequest.count({ where: { ...where, status: { in: ['PENDING', 'PENDING_WARDEN', 'PENDING_TEACHER', 'PENDING_ADMIN'] } } }),
      this.prisma.hostelAttendance.count({ where: { ...where, date: { gte: new Date(new Date().setHours(0,0,0,0)) } } }),
      this.prisma.hostelNotice.findMany({ where: { schoolId: u.schoolId, audience: { in: ['ALL', u.role] } }, orderBy: { createdAt: 'desc' }, take: 5 }),
      studentId ? this.prisma.hostelAllocation.findFirst({ where: { schoolId: u.schoolId, studentId, status: 'ACTIVE' }, include: { bed: { include: { room: { include: { block: { include: { hostel: true } } } } } } } }) : Promise.resolve(null),
    ]);
    return { hostels, pendingApplications: applications, pendingRequests: requests, todayAttendance: attendance, notices, allocation };
  }
  async createHostel(u: JwtUser, b: any) {
    this.admin(u);
    if (!String(b.name ?? '').trim()) throw new BadRequestException('Hostel name is required.');
    return this.prisma.schoolHostel.create({ data: { schoolId: u.schoolId, name: String(b.name).trim(), campus: b.campus || null, genderPolicy: b.genderPolicy || 'MIXED', wardenId: b.wardenId || null } });
  }
  async wardens(u: JwtUser) {
    this.admin(u);
    return this.prisma.teacherProfile.findMany({ where: { schoolId: u.schoolId, status: 'ACTIVE' }, select: { userId: true, user: { select: { name: true } } }, orderBy: { user: { name: 'asc' } } });
  }
  async setWarden(u: JwtUser, hostelId: string, wardenId?: string) {
    this.admin(u);
    const hostel = await this.prisma.schoolHostel.findFirst({ where: { id: hostelId, schoolId: u.schoolId } });
    if (!hostel) throw new NotFoundException('Hostel not found.');
    if (wardenId && !await this.prisma.teacherProfile.findFirst({ where: { userId: wardenId, schoolId: u.schoolId, status: 'ACTIVE' } })) throw new BadRequestException('Warden must be an active teacher in this school.');
    return this.prisma.schoolHostel.update({ where: { id: hostelId }, data: { wardenId: wardenId || null } });
  }
  async createBlock(u: JwtUser, hostelId: string, b: any) {
    this.admin(u);
    const hostel = await this.prisma.schoolHostel.findFirst({ where: { id: hostelId, schoolId: u.schoolId } });
    if (!hostel) throw new NotFoundException('Hostel not found.');
    if (!String(b.name ?? '').trim()) throw new BadRequestException('Block name is required.');
    return this.prisma.schoolHostelBlock.create({ data: { hostelId, name: String(b.name).trim() } });
  }
  async createRoom(u: JwtUser, blockId: string, b: any) {
    this.admin(u);
    const block = await this.prisma.schoolHostelBlock.findFirst({ where: { id: blockId, hostel: { schoolId: u.schoolId } } });
    if (!block) throw new NotFoundException('Hostel block not found.');
    const capacity = Math.max(1, Math.min(20, Number(b.capacity) || 1));
    if (!String(b.number ?? '').trim()) throw new BadRequestException('Room number is required.');
    return this.prisma.$transaction(async (tx) => {
      const room = await tx.schoolHostelRoom.create({ data: { blockId, number: String(b.number).trim(), floor: Number(b.floor) || 0, capacity } });
      await tx.schoolHostelBed.createMany({ data: Array.from({ length: capacity }, (_, i) => ({ roomId: room.id, label: String(i + 1) })) });
      return { ...room, beds: await tx.schoolHostelBed.findMany({ where: { roomId: room.id } }) };
    });
  }
  async applications(u: JwtUser) {
    if (u.role === 'TEACHER') return [];
    if (u.role === 'ADMIN') return this.prisma.hostelApplication.findMany({ where: { schoolId: u.schoolId }, orderBy: { createdAt: 'desc' }, take: 200 });
    if (u.role === 'STUDENT') return this.prisma.hostelApplication.findMany({ where: { schoolId: u.schoolId, studentId: await this.ownedStudent(u) }, orderBy: { createdAt: 'desc' } });
    if (u.role === 'PARENT') { const links = await this.prisma.parentChild.findMany({ where: { parentId: u.id, child: { schoolId: u.schoolId } }, select: { childId: true } }); const ps = await this.prisma.studentProfile.findMany({ where: { schoolId: u.schoolId, userId: { in: links.map(x => x.childId) } }, select: { id: true } }); return this.prisma.hostelApplication.findMany({ where: { schoolId: u.schoolId, studentId: { in: ps.map(x => x.id) } }, orderBy: { createdAt: 'desc' } }); }
    throw new ForbiddenException('Applications are unavailable for this role.');
  }
  async updateApplication(u: JwtUser, id: string, b: any) {
    this.admin(u);
    if (!['APPROVED','REJECTED','PENDING'].includes(b.status)) throw new BadRequestException('Invalid application status.');
    const row = await this.prisma.hostelApplication.findFirst({ where: { id, schoolId: u.schoolId } });
    if (!row) throw new NotFoundException('Application not found.');
    return this.prisma.hostelApplication.update({ where: { id }, data: { status: b.status } });
  }
  async allocations(u: JwtUser) {
    const where: any = { schoolId: u.schoolId, status: 'ACTIVE' };
    if (u.role === 'STUDENT') where.studentId = await this.ownedStudent(u);
    if (u.role === 'PARENT') { const links = await this.prisma.parentChild.findMany({ where: { parentId: u.id, child: { schoolId: u.schoolId } }, select: { childId: true } }); const ps = await this.prisma.studentProfile.findMany({ where: { schoolId: u.schoolId, userId: { in: links.map(x => x.childId) } }, select: { id: true } }); where.studentId = { in: ps.map(x => x.id) }; }
    if (u.role === 'TEACHER') where.bed = { room: { block: { hostel: { wardenId: u.id } } } };
    if (!['ADMIN','TEACHER','STUDENT','PARENT'].includes(u.role)) throw new ForbiddenException();
    return this.prisma.hostelAllocation.findMany({
      where,
      include: {
        bed: { include: { room: { include: { block: { include: { hostel: true } } } } } },
      },
    });
  }
  async students(u: JwtUser) {
    if (u.role === 'ADMIN') return this.prisma.studentProfile.findMany({ where: { schoolId: u.schoolId, status: 'ACTIVE' }, select: { id: true, admissionNo: true, user: { select: { name: true } } }, orderBy: { user: { name: 'asc' } }, take: 2000 });
    if (u.role === 'TEACHER') { const rows = await this.prisma.hostelAllocation.findMany({ where: { schoolId: u.schoolId, status: 'ACTIVE', bed: { room: { block: { hostel: { wardenId: u.id } } } } }, select: { studentId: true } }); return this.prisma.studentProfile.findMany({ where: { schoolId: u.schoolId, status: 'ACTIVE', id: { in: rows.map(x => x.studentId) } }, select: { id: true, admissionNo: true, user: { select: { name: true } } }, orderBy: { user: { name: 'asc' } } }); }
    throw new ForbiddenException('Only administrators and hostel wardens may list hostel residents.');
  }
  async residents(u: JwtUser) {
    if (!['ADMIN', 'TEACHER'].includes(u.role)) throw new ForbiddenException('Only administrators and wardens can view the resident roster.');
    const where: any = { schoolId: u.schoolId, status: 'ACTIVE' };
    if (u.role === 'TEACHER') where.bed = { room: { block: { hostel: { wardenId: u.id } } } };
    const allocations = await this.prisma.hostelAllocation.findMany({ where, include: { bed: { include: { room: { include: { block: { include: { hostel: true } } } } } } }, orderBy: { startDate: 'desc' } });
    const start = new Date(); start.setHours(0, 0, 0, 0);
    const ids = allocations.map(a => a.studentId);
    const [profiles, attendance] = await Promise.all([
      this.prisma.studentProfile.findMany({ where: { schoolId: u.schoolId, id: { in: ids } }, include: { user: { select: { id: true, name: true } }, classRoom: { select: { name: true, section: true } } } }),
      this.prisma.hostelAttendance.findMany({ where: { schoolId: u.schoolId, date: start, studentId: { in: ids } } }),
    ]);
    const profileById = new Map(profiles.map(p => [p.id, p]));
    const attendanceById = new Map(attendance.map(a => [a.studentId, a]));
    return allocations.map(a => ({ ...a, student: profileById.get(a.studentId), todayAttendance: attendanceById.get(a.studentId) ?? null }));
  }
  async availableBeds(u: JwtUser) {
    this.admin(u);
    return this.prisma.schoolHostelBed.findMany({ where: { status: 'AVAILABLE', room: { block: { hostel: { schoolId: u.schoolId, active: true } } } }, include: { room: { include: { block: { include: { hostel: true } } } } }, orderBy: [{ room: { block: { hostel: { name: 'asc' } } } }, { room: { number: 'asc' } }, { label: 'asc' }], take: 2000 });
  }
  async allocate(u: JwtUser, b: any) {
    this.admin(u);
    const studentId = await this.ownedStudent(u, b.studentId);
    if (!b.bedId) throw new BadRequestException('Choose a bed.');
    return this.prisma.$transaction(async tx => {
      const bed = await tx.schoolHostelBed.findFirst({ where: { id: b.bedId, room: { block: { hostel: { schoolId: u.schoolId, active: true } } } } });
      if (!bed) throw new NotFoundException('Bed not found in this school.');
      const reserved = await tx.schoolHostelBed.updateMany({ where: { id: bed.id, status: 'AVAILABLE' }, data: { status: 'OCCUPIED' } });
      if (reserved.count !== 1) throw new BadRequestException('This bed is no longer available. Refresh and choose another bed.');
      try { return await tx.hostelAllocation.create({ data: { schoolId: u.schoolId, studentId, bedId: bed.id } }); }
      catch (e) { await tx.schoolHostelBed.update({ where: { id: bed.id }, data: { status: 'AVAILABLE' } }); throw e; }
    });
  }
  async vacate(u: JwtUser, id: string) {
    this.admin(u);
    return this.prisma.$transaction(async tx => {
      const allocation = await tx.hostelAllocation.findFirst({ where: { id, schoolId: u.schoolId, status: 'ACTIVE' } });
      if (!allocation) throw new NotFoundException('Active allocation not found.');
      await tx.hostelAllocation.update({ where: { id }, data: { status: 'VACATED', endDate: new Date() } });
      await tx.schoolHostelBed.update({ where: { id: allocation.bedId }, data: { status: 'AVAILABLE' } });
      return { ok: true };
    });
  }
  async apply(u: JwtUser, b: any) {
    if (!['STUDENT','PARENT'].includes(u.role)) throw new ForbiddenException('Only students and parents may apply.');
    const studentId = await this.ownedStudent(u, b.studentId);
    if (b.hostelId && !await this.prisma.schoolHostel.findFirst({ where: { id: b.hostelId, schoolId: u.schoolId, active: true } })) throw new NotFoundException('Hostel not found.');
    const existing = await this.prisma.hostelApplication.findFirst({ where: { schoolId: u.schoolId, studentId, status: { in: ['PENDING','APPROVED'] } } });
    if (existing) throw new BadRequestException('An active hostel application already exists.');
    return this.prisma.hostelApplication.create({ data: { schoolId: u.schoolId, studentId, guardianId: u.role === 'PARENT' ? u.id : null, hostelId: b.hostelId || null, reason: b.reason || null } });
  }
  async requests(u: JwtUser, type?: string) {
    const where: any = { schoolId: u.schoolId, ...(type ? { type } : {}) };
    if (u.role === 'STUDENT') where.studentId = await this.ownedStudent(u);
    if (u.role === 'PARENT') { const ids = await this.prisma.parentChild.findMany({ where: { parentId: u.id, child: { schoolId: u.schoolId } }, select: { childId: true } }); const ps = await this.prisma.studentProfile.findMany({ where: { schoolId: u.schoolId, userId: { in: ids.map(x=>x.childId) } }, select: { id: true } }); where.studentId = { in: ps.map(x=>x.id) }; }
    if (u.role === 'TEACHER') {
      const [wardenRows, classRows] = await Promise.all([
        this.prisma.hostelAllocation.findMany({ where: { schoolId: u.schoolId, status: 'ACTIVE', bed: { room: { block: { hostel: { wardenId: u.id } } } } }, select: { studentId: true } }),
        this.prisma.classRoom.findMany({ where: { schoolId: u.schoolId, classTeacherId: u.id }, select: { students: { select: { id: true } } } }),
      ]);
      where.OR = [
        { status: 'PENDING_WARDEN', studentId: { in: wardenRows.map(x => x.studentId) } },
        { status: 'PENDING_TEACHER', studentId: { in: classRows.flatMap(c => c.students.map(p => p.id)) } },
      ];
    }
    const rows = await this.prisma.hostelRequest.findMany({ where, orderBy: { createdAt: 'desc' }, take: 100 });
    const profiles = await this.prisma.studentProfile.findMany({
      where: { schoolId: u.schoolId, id: { in: rows.map(r => r.studentId) } },
      select: {
        id: true,
        admissionNo: true,
        rollNo: true,
        user: { select: { name: true } },
        classRoom: { select: { name: true, section: true } },
      },
    });
    const profileById = new Map(profiles.map(p => [p.id, p]));
    return rows.map(r => {
      const profile = profileById.get(r.studentId);
      return {
        ...r,
        studentName: profile?.user.name ?? 'Student',
        admissionNo: profile?.admissionNo ?? null,
        rollNo: profile?.rollNo ?? null,
        className: profile?.classRoom?.name ?? null,
        section: profile?.classRoom?.section ?? null,
      };
    });
  }
  async request(u: JwtUser, b: any) {
    if (!['STUDENT','PARENT'].includes(u.role)) throw new ForbiddenException('Only students and parents can submit hostel requests.');
    if (!['LEAVE','OUTPASS','COMPLAINT','FOOD_FEEDBACK','VISITOR'].includes(b.type)) throw new BadRequestException('Unsupported request type.');
    const details = String(b.details ?? '').trim();
    if (!details) throw new BadRequestException('Details are required.');
    if (details.length > 4000) throw new BadRequestException('Request details must be 4000 characters or fewer.');
    const studentId = await this.ownedStudent(u, b.studentId);
    if (['LEAVE', 'OUTPASS'].includes(b.type)) {
      const allocation = await this.prisma.hostelAllocation.findFirst({ where: { schoolId: u.schoolId, studentId, status: 'ACTIVE', bed: { room: { block: { hostel: { wardenId: { not: null } } } } } }, include: { bed: { include: { room: { include: { block: { include: { hostel: true } } } } } } } });
      if (!allocation) throw new BadRequestException('This student has no active hostel allocation with an assigned warden.');
      const existing = await this.prisma.hostelRequest.findFirst({
        where: { schoolId: u.schoolId, studentId, type: b.type, status: { in: ['PENDING_WARDEN', 'PENDING_TEACHER', 'PENDING_ADMIN'] } },
        select: { id: true },
      });
      if (existing) throw new BadRequestException('A leave or outpass request is already awaiting approval for this student.');
      const wardenId = allocation.bed.room.block.hostel.wardenId!;
      const request = await this.prisma.hostelRequest.create({ data: { schoolId: u.schoolId, studentId, submittedById: u.id, type: b.type, details, status: 'PENDING_WARDEN' } });
      await this.notifications.createNotification({ recipientId: wardenId, actorId: u.id, type: 'HOSTEL_PERMISSION', title: 'Hostel permission request', message: 'A student has requested permission to leave campus.', entityId: request.id, entityType: 'HostelRequest' });
      return request;
    }
    return this.prisma.hostelRequest.create({ data: { schoolId: u.schoolId, studentId, submittedById: u.id, type: b.type, details } });
  }
  async decideRequest(u: JwtUser, id: string, b: any) {
    if (!['APPROVE', 'REJECT'].includes(b.decision)) throw new BadRequestException('Choose approve or reject.');
    const row = await this.prisma.hostelRequest.findFirst({ where: { id, schoolId: u.schoolId } });
    if (!row || !['LEAVE', 'OUTPASS'].includes(row.type)) throw new NotFoundException('Permission request not found.');
    const approved = b.decision === 'APPROVE';
    let data: any; let nextRecipient: string | undefined;
    if (u.role === 'TEACHER' && row.status === 'PENDING_WARDEN') {
      const allocation = await this.prisma.hostelAllocation.findFirst({ where: { schoolId: u.schoolId, studentId: row.studentId, status: 'ACTIVE', bed: { room: { block: { hostel: { wardenId: u.id } } } } }, select: { id: true } });
      if (!allocation) throw new ForbiddenException('Only the assigned warden can review this step.');
      data = { wardenDecision: b.decision, wardenDecisionById: u.id, wardenDecisionAt: new Date(), status: approved ? 'PENDING_TEACHER' : 'REJECTED' };
      if (approved) {
        nextRecipient = (await this.prisma.studentProfile.findFirst({ where: { id: row.studentId, schoolId: u.schoolId }, include: { classRoom: { select: { classTeacherId: true } } } }))?.classRoom?.classTeacherId ?? undefined;
        if (!nextRecipient) throw new BadRequestException('Assign a class teacher before approving this leave or outpass.');
      }
    } else if (u.role === 'TEACHER' && row.status === 'PENDING_TEACHER') {
      const profile = await this.prisma.studentProfile.findFirst({ where: { id: row.studentId, schoolId: u.schoolId }, include: { classRoom: { select: { classTeacherId: true } } } });
      if (profile?.classRoom?.classTeacherId !== u.id) throw new ForbiddenException('Only the student’s class teacher can review this step.');
      data = { teacherDecision: b.decision, teacherDecisionById: u.id, teacherDecisionAt: new Date(), status: approved ? 'PENDING_ADMIN' : 'REJECTED' };
      if (approved) {
        nextRecipient = (await this.prisma.user.findFirst({ where: { schoolId: u.schoolId, role: 'ADMIN', status: 'ACTIVE' }, select: { id: true } }))?.id;
        if (!nextRecipient) throw new BadRequestException('No active school administrator is available for final approval.');
      }
    } else if (u.role === 'ADMIN' && row.status === 'PENDING_ADMIN') {
      data = { adminDecision: b.decision, adminDecisionById: u.id, adminDecisionAt: new Date(), status: approved ? 'APPROVED' : 'REJECTED', response: b.note || null };
    } else throw new ForbiddenException('This request is not awaiting your approval stage.');
    const updated = await this.prisma.hostelRequest.update({ where: { id }, data });
    if (nextRecipient) await this.notifications.createNotification({ recipientId: nextRecipient, actorId: u.id, type: 'HOSTEL_PERMISSION', title: 'Hostel permission awaiting review', message: 'A hostel permission request has advanced to your approval step.', entityId: id, entityType: 'HostelRequest' });
    if (!approved || u.role === 'ADMIN') {
      const student = await this.prisma.studentProfile.findFirst({ where: { id: row.studentId, schoolId: u.schoolId }, select: { userId: true } });
      const parents = await this.prisma.parentChild.findMany({ where: { childId: student?.userId ?? '', parent: { schoolId: u.schoolId } }, select: { parentId: true } });
      await this.notifications.createNotifications([student?.userId ?? '', ...parents.map(p => p.parentId)], { actorId: u.id, type: 'HOSTEL_PERMISSION', title: approved ? 'Hostel permission approved' : 'Hostel permission declined', message: b.note || `Your ${row.type.toLowerCase()} request was ${approved ? 'approved' : 'declined'}.`, entityId: id, entityType: 'HostelRequest' });
    }
    return updated;
  }
  async updateRequest(u: JwtUser, id: string, b: any) {
    this.admin(u);
    const record = await this.prisma.hostelRequest.findFirst({ where: { id, schoolId: u.schoolId } });
    if (!record) throw new NotFoundException('Hostel request not found.');
    if (['LEAVE', 'OUTPASS'].includes(record.type)) throw new BadRequestException('Leave and outpass requests must use the staged approval workflow.');
    if (b.status && !['PENDING','APPROVED','REJECTED','RESOLVED'].includes(b.status)) throw new BadRequestException('Invalid request status.');
    return this.prisma.hostelRequest.update({ where: { id }, data: { ...(b.status ? { status: b.status } : {}), ...(b.response !== undefined ? { response: b.response } : {}) } });
  }
  async attendance(u: JwtUser, date?: string) {
    const d = date ? new Date(date) : new Date(); if (Number.isNaN(d.getTime())) throw new BadRequestException('Invalid attendance date.');
    const start = new Date(d); start.setHours(0,0,0,0); const end = new Date(start); end.setDate(end.getDate()+1);
    const where: any = { schoolId: u.schoolId, date: { gte: start, lt: end } };
    if (u.role === 'STUDENT') where.studentId = await this.ownedStudent(u);
    if (u.role === 'PARENT') { const links = await this.prisma.parentChild.findMany({ where: { parentId: u.id, child: { schoolId: u.schoolId } }, select: { childId: true } }); const ps = await this.prisma.studentProfile.findMany({ where: { schoolId: u.schoolId, userId: { in: links.map(x => x.childId) } }, select: { id: true } }); where.studentId = { in: ps.map(x => x.id) }; }
    if (u.role === 'TEACHER') { const rows = await this.prisma.hostelAllocation.findMany({ where: { schoolId: u.schoolId, status: 'ACTIVE', bed: { room: { block: { hostel: { wardenId: u.id } } } } }, select: { studentId: true } }); where.studentId = { in: rows.map(x => x.studentId) }; }
    const rows = await this.prisma.hostelAttendance.findMany({ where, orderBy: { date: 'desc' }, take: 200 });
    const profiles = await this.prisma.studentProfile.findMany({
      where: { schoolId: u.schoolId, id: { in: rows.map(row => row.studentId) } },
      select: { id: true, user: { select: { name: true } } },
    });
    const names = new Map(profiles.map(profile => [profile.id, profile.user.name]));
    return rows.map(row => ({ ...row, studentName: names.get(row.studentId) ?? 'Student' }));
  }
  async markAttendance(u: JwtUser, b: any) {
    if (u.role !== 'TEACHER') throw new ForbiddenException('Only the assigned hostel warden can mark resident attendance.');
    const studentId = await this.ownedStudent(u, b.studentId); const date = b.date ? new Date(b.date) : new Date();
    if (Number.isNaN(date.getTime())) throw new BadRequestException('Invalid attendance date.');
    const assigned = await this.prisma.hostelAllocation.findFirst({ where: { schoolId: u.schoolId, studentId, status: 'ACTIVE', bed: { room: { block: { hostel: { wardenId: u.id } } } } }, select: { id: true } });
    if (!assigned) throw new ForbiddenException('Wardens can mark attendance only for their assigned hostel residents.');
    if (['CHECK_IN', 'CHECK_OUT'].includes(b.action)) {
      const existing = await this.prisma.hostelAttendance.findUnique({ where: { schoolId_studentId_date: { schoolId: u.schoolId, studentId, date: new Date(date.getFullYear(), date.getMonth(), date.getDate()) } } });
      if (b.action === 'CHECK_OUT' && !existing?.checkInAt) throw new BadRequestException('Check the student in before recording check-out.');
      if (b.action === 'CHECK_IN' && existing?.checkInAt) throw new BadRequestException('This student is already checked in today.');
      const now = new Date();
      return this.prisma.hostelAttendance.upsert({
        where: { schoolId_studentId_date: { schoolId: u.schoolId, studentId, date: new Date(date.getFullYear(), date.getMonth(), date.getDate()) } },
        create: { schoolId: u.schoolId, studentId, date: new Date(date.getFullYear(), date.getMonth(), date.getDate()), status: 'PRESENT', markedById: u.id, ...(b.action === 'CHECK_IN' ? { checkInAt: now, checkInById: u.id } : { checkOutAt: now, checkOutById: u.id }) },
        update: { markedById: u.id, ...(b.action === 'CHECK_IN' ? { checkInAt: now, checkInById: u.id } : { checkOutAt: now, checkOutById: u.id }) },
      });
    }
    if (!['PRESENT','ABSENT','ON_LEAVE'].includes(b.status)) throw new BadRequestException('Invalid attendance status.');
    const day = new Date(date); day.setHours(0,0,0,0);
    return this.prisma.hostelAttendance.upsert({ where: { schoolId_studentId_date: { schoolId: u.schoolId, studentId, date: day } }, create: { schoolId: u.schoolId, studentId, date: day, status: b.status, markedById: u.id, note: b.note || null }, update: { status: b.status, markedById: u.id, note: b.note || null } });
  }
  notices(u: JwtUser) { return this.prisma.hostelNotice.findMany({ where: { schoolId: u.schoolId, audience: { in: ['ALL', u.role] } }, orderBy: { createdAt: 'desc' }, take: 50 }); }
  async createNotice(u: JwtUser, b: any) { this.admin(u); if (!b.title || !b.body) throw new BadRequestException('Title and message are required.'); return this.prisma.hostelNotice.create({ data: { schoolId: u.schoolId, title: b.title, body: b.body, audience: b.audience || 'ALL', createdById: u.id } }); }
}
