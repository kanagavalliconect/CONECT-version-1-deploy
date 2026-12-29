import {
  BadRequestException,
  ConflictException,
  ForbiddenException,
  Injectable,
  NotFoundException,
  ServiceUnavailableException,
} from '@nestjs/common';
import { sign } from 'jsonwebtoken';
import { Prisma } from '@prisma/client';
import { randomUUID } from 'crypto';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { NotificationsService } from '../notifications/notifications.service';
import {
  AnswerVirtualClassroomPollDto,
  CreateVirtualClassroomDto,
  CreateVirtualClassroomMessageDto,
  CreateVirtualClassroomPollDto,
  CreateVirtualClassroomResourceDto,
  RescheduleVirtualClassroomDto,
} from './dto/virtual-classroom.dto';

const MANAGERS = new Set(['ADMIN', 'SUPER_ADMIN']);
const PARTICIPANT_ROLES = new Set(['TEACHER', 'STUDENT']);

@Injectable()
export class VirtualClassroomService {
  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
  ) {}

  private isManager(user: JwtUser) {
    return MANAGERS.has(user.role);
  }

  private async classroomOrThrow(user: JwtUser, id: string) {
    const classroom = await this.prisma.virtualClassroom.findFirst({
      where: { id, schoolId: user.schoolId },
      include: {
        classRoom: { select: { id: true, name: true, section: true } },
        subject: { select: { id: true, name: true } },
        teacher: { select: { id: true, name: true, avatarUrl: true } },
        attendance: {
          select: { id: true, userId: true, role: true, status: true, joinedAt: true, totalSeconds: true },
        },
        _count: { select: { attendance: true, messages: true, resources: true } },
      },
    });
    if (!classroom) throw new NotFoundException('Virtual class not found.');
    return classroom;
  }

  private async studentClassRoomId(user: JwtUser) {
    const profile = await this.prisma.studentProfile.findFirst({
      where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' },
      select: { classRoomId: true },
    });
    if (!profile?.classRoomId) {
      throw new ForbiddenException('An active school class is not linked to this student account.');
    }
    return profile.classRoomId;
  }

  private async parentClassRoomIds(user: JwtUser) {
    const links = await this.prisma.parentChild.findMany({
      where: { parentId: user.id, child: { schoolId: user.schoolId, role: 'STUDENT' } },
      select: { childId: true },
    });
    const profiles = await this.prisma.studentProfile.findMany({
      where: { schoolId: user.schoolId, userId: { in: links.map((link) => link.childId) }, status: 'ACTIVE' },
      select: { classRoomId: true },
    });
    return [...new Set(profiles.map((profile) => profile.classRoomId).filter((id): id is string => Boolean(id)))];
  }

  private async teacherCanTeach(user: JwtUser, classRoomId: string, subjectId: string) {
    if (this.isManager(user)) return true;
    if (user.role !== 'TEACHER') return false;
    const profile = await this.prisma.teacherProfile.findFirst({
      where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' },
      select: { id: true },
    });
    if (!profile) return false;
    return Boolean(await this.prisma.classSubject.findFirst({
      where: { classRoomId, subjectId, teacherProfileId: profile.id, isActive: true },
      select: { id: true },
    }));
  }

  private async assertCanView(user: JwtUser, classroom: { id: string; classRoomId: string; teacherId: string }) {
    if (this.isManager(user)) return;
    if (user.role === 'TEACHER') {
      if (classroom.teacherId === user.id) return;
      throw new ForbiddenException('This virtual class is not assigned to you.');
    }
    if (user.role === 'STUDENT') {
      if ((await this.studentClassRoomId(user)) === classroom.classRoomId) return;
      throw new ForbiddenException('This virtual class is not assigned to your class.');
    }
    if (user.role === 'PARENT') {
      if ((await this.parentClassRoomIds(user)).includes(classroom.classRoomId)) return;
      throw new ForbiddenException('This virtual class is not linked to your child.');
    }
    throw new ForbiddenException('You cannot access this virtual class.');
  }

  private async assertCanManage(user: JwtUser, classroom: { id: string; classRoomId: string; subjectId: string; teacherId: string }) {
    if (this.isManager(user)) return;
    if (user.role !== 'TEACHER' || classroom.teacherId !== user.id ||
        !await this.teacherCanTeach(user, classroom.classRoomId, classroom.subjectId)) {
      throw new ForbiddenException('Only the assigned teacher or an administrator can manage this class.');
    }
  }

  async list(user: JwtUser) {
    const where: Prisma.VirtualClassroomWhereInput = { schoolId: user.schoolId };
    if (user.role === 'TEACHER') where.teacherId = user.id;
    if (user.role === 'STUDENT') where.classRoomId = await this.studentClassRoomId(user);
    if (user.role === 'PARENT') where.classRoomId = { in: await this.parentClassRoomIds(user) };
    return this.prisma.virtualClassroom.findMany({
      where,
      include: {
        classRoom: { select: { id: true, name: true, section: true } },
        subject: { select: { id: true, name: true } },
        teacher: { select: { id: true, name: true, avatarUrl: true } },
        _count: { select: { attendance: true } },
      },
      orderBy: [{ startsAt: 'asc' }, { createdAt: 'desc' }],
      take: 100,
    });
  }

  async dashboard(user: JwtUser) {
    const classes = await this.list(user);
    const now = new Date();
    const todayStart = new Date(now);
    todayStart.setHours(0, 0, 0, 0);
    const tomorrow = new Date(todayStart);
    tomorrow.setDate(tomorrow.getDate() + 1);
    const counts = {
      total: classes.length,
      live: classes.filter((row) => row.status === 'LIVE').length,
      scheduled: classes.filter((row) => row.status === 'SCHEDULED').length,
      completed: classes.filter((row) => row.status === 'COMPLETED').length,
      today: classes.filter((row) => row.startsAt >= todayStart && row.startsAt < tomorrow).length,
      recordingConfigured: 0,
    };
    return { counts, classes };
  }

  async catalog(user: JwtUser) {
    if (this.isManager(user)) {
      const [classRooms, subjects, teachers] = await Promise.all([
        this.prisma.classRoom.findMany({ where: { schoolId: user.schoolId }, select: { id: true, name: true, section: true, academicYear: true }, orderBy: [{ name: 'asc' }, { section: 'asc' }] }),
        this.prisma.subject.findMany({ where: { schoolId: user.schoolId, isActive: true }, select: { id: true, name: true }, orderBy: { name: 'asc' } }),
        this.prisma.teacherProfile.findMany({ where: { schoolId: user.schoolId, status: 'ACTIVE' }, select: { userId: true, user: { select: { name: true } } }, orderBy: { user: { name: 'asc' } } }),
      ]);
      const assignments = await this.prisma.classSubject.findMany({
        where: { isActive: true, classRoom: { schoolId: user.schoolId }, subject: { schoolId: user.schoolId, isActive: true }, teacherProfile: { schoolId: user.schoolId, status: 'ACTIVE' } },
        select: {
          classRoomId: true,
          subjectId: true,
          teacherProfile: { select: { userId: true, user: { select: { name: true } } } },
          classRoom: { select: { name: true, section: true } },
          subject: { select: { name: true } },
        },
        orderBy: [{ classRoom: { name: 'asc' } }, { subject: { name: 'asc' } }],
      });
      return {
        classRooms,
        subjects,
        teachers,
        assignments: assignments.flatMap((row) => {
          const teacherProfile = row.teacherProfile;
          if (!teacherProfile) return [];
          return [{
            classRoomId: row.classRoomId,
            className: row.classRoom.name,
            section: row.classRoom.section,
            subjectId: row.subjectId,
            subjectName: row.subject.name,
            teacherId: teacherProfile.userId,
            teacherName: teacherProfile.user.name,
          }];
        }),
      };
    }
    if (user.role !== 'TEACHER') return { classRooms: [], subjects: [], teachers: [] };
    const profile = await this.prisma.teacherProfile.findFirst({ where: { schoolId: user.schoolId, userId: user.id, status: 'ACTIVE' }, select: { id: true, user: { select: { name: true } } } });
    if (!profile) return { classRooms: [], subjects: [], teachers: [] };
    const assignments = await this.prisma.classSubject.findMany({
      where: { teacherProfileId: profile.id, isActive: true, classRoom: { schoolId: user.schoolId }, subject: { schoolId: user.schoolId, isActive: true } },
      select: { classRoom: { select: { id: true, name: true, section: true, academicYear: true } }, subject: { select: { id: true, name: true } } },
    });
    return {
      classRooms: [...new Map(assignments.map((row) => [row.classRoom.id, row.classRoom])).values()],
      subjects: [...new Map(assignments.map((row) => [row.subject.id, row.subject])).values()],
      teachers: [{ userId: user.id, user: profile.user }],
      assignments: assignments.map((row) => ({
        classRoomId: row.classRoom.id,
        className: row.classRoom.name,
        section: row.classRoom.section,
        subjectId: row.subject.id,
        subjectName: row.subject.name,
        teacherId: user.id,
        teacherName: profile.user.name,
      })),
    };
  }

  async create(user: JwtUser, body: CreateVirtualClassroomDto) {
    const title = body.title.trim();
    if (!title) throw new BadRequestException('Meeting title is required.');
    const startsAt = new Date(body.startsAt);
    if (Number.isNaN(startsAt.getTime()) || startsAt <= new Date()) {
      throw new BadRequestException('Choose a future class date and time.');
    }

    const classRoom = await this.prisma.classRoom.findFirst({
      where: { id: body.classRoomId, schoolId: user.schoolId },
      select: { id: true },
    });
    if (!classRoom) throw new NotFoundException('Class and section were not found in this school.');
    const subject = await this.prisma.subject.findFirst({
      where: { id: body.subjectId, schoolId: user.schoolId, isActive: true },
      select: { id: true },
    });
    if (!subject) throw new NotFoundException('Subject was not found in this school.');

    const teacherId = this.isManager(user) ? body.teacherId : user.id;
    if (!teacherId) throw new BadRequestException('Select an assigned teacher.');
    const teacher = await this.prisma.teacherProfile.findFirst({
      where: { schoolId: user.schoolId, userId: teacherId, status: 'ACTIVE' },
      select: { userId: true },
    });
    if (!teacher || !await this.teacherCanTeach({ ...user, role: 'TEACHER', id: teacherId }, body.classRoomId, body.subjectId)) {
      throw new BadRequestException('The selected teacher is not assigned to this class and subject.');
    }

    if (body.recordingEnabled && !this.recordingConfigured()) {
      throw new ServiceUnavailableException('Recording storage is not configured for this school.');
    }

    const classroom = await this.prisma.virtualClassroom.create({
      data: {
        schoolId: user.schoolId,
        classRoomId: body.classRoomId,
        subjectId: body.subjectId,
        teacherId,
        createdById: user.id,
        title,
        description: body.description?.trim() || null,
        roomName: `conect-${randomUUID().replaceAll('-', '')}`,
        startsAt,
        endsAt: new Date(startsAt.getTime() + body.durationMinutes * 60_000),
        durationMinutes: body.durationMinutes,
        waitingRoomEnabled: body.waitingRoomEnabled ?? true,
        recordingEnabled: body.recordingEnabled ?? false,
        recordingStatus: body.recordingEnabled ? 'READY' : 'DISABLED',
      },
      include: {
        classRoom: { select: { name: true, section: true } },
        subject: { select: { name: true } },
        teacher: { select: { name: true } },
      },
    });
    await this.notifyClass(classroom.id, user.id, 'VIRTUAL_CLASS_SCHEDULED', 'New online class scheduled', `${classroom.title} is scheduled for ${classroom.startsAt.toLocaleString()}.`);
    return classroom;
  }

  async reschedule(user: JwtUser, id: string, body: RescheduleVirtualClassroomDto) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanManage(user, classroom);
    if (classroom.status !== 'SCHEDULED') throw new ConflictException('Only a scheduled class can be rescheduled.');
    const startsAt = new Date(body.startsAt);
    if (Number.isNaN(startsAt.getTime()) || startsAt <= new Date()) throw new BadRequestException('Choose a future class date and time.');
    const updated = await this.prisma.virtualClassroom.update({
      where: { id },
      data: { startsAt, endsAt: new Date(startsAt.getTime() + body.durationMinutes * 60_000), durationMinutes: body.durationMinutes },
    });
    await this.notifyClass(id, user.id, 'VIRTUAL_CLASS_RESCHEDULED', 'Online class rescheduled', `${updated.title} now starts at ${updated.startsAt.toLocaleString()}.`);
    return updated;
  }

  async cancel(user: JwtUser, id: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanManage(user, classroom);
    if (classroom.status !== 'SCHEDULED') throw new ConflictException('Only a scheduled class can be cancelled.');
    const updated = await this.prisma.virtualClassroom.update({ where: { id }, data: { status: 'CANCELLED', cancelledAt: new Date() } });
    await this.notifyClass(id, user.id, 'VIRTUAL_CLASS_CANCELLED', 'Online class cancelled', `${updated.title} has been cancelled.`);
    return updated;
  }

  async start(user: JwtUser, id: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanManage(user, classroom);
    if (classroom.status === 'LIVE') return classroom;
    if (classroom.status !== 'SCHEDULED') throw new ConflictException('This class cannot be started.');
    this.liveKitConfig();
    const updated = await this.prisma.virtualClassroom.update({ where: { id }, data: { status: 'LIVE', startedAt: new Date() } });
    await this.notifyClass(id, user.id, 'VIRTUAL_CLASS_STARTED', 'Your teacher started an online class', `${updated.title} is live now.`);
    return updated;
  }

  async end(user: JwtUser, id: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanManage(user, classroom);
    if (classroom.status !== 'LIVE') throw new ConflictException('This class is not live.');
    return this.prisma.virtualClassroom.update({ where: { id }, data: { status: 'COMPLETED', endedAt: new Date() } });
  }

  async join(user: JwtUser, id: string) {
    if (!PARTICIPANT_ROLES.has(user.role) && !this.isManager(user)) {
      throw new ForbiddenException('Parents can view class information but cannot join live classes.');
    }
    let classroom = await this.classroomOrThrow(user, id);
    await this.assertCanView(user, classroom);
    if (user.role === 'TEACHER') await this.assertCanManage(user, classroom);
    if (user.role === 'TEACHER' && classroom.status === 'SCHEDULED') {
      await this.start(user, id);
      classroom = await this.classroomOrThrow(user, id);
    }
    if (classroom.status !== 'LIVE') throw new ConflictException('The teacher has not started this class yet.');

    if (user.role === 'STUDENT' && classroom.waitingRoomEnabled) {
      let attendance = await this.prisma.virtualClassroomAttendance.findUnique({
        where: { classroomId_userId: { classroomId: id, userId: user.id } },
        select: { status: true },
      });
      const notifyTeacher = attendance?.status !== 'WAITING';
      if (!attendance || !['ADMITTED', 'JOINED'].includes(attendance.status)) {
        attendance = await this.prisma.virtualClassroomAttendance.upsert({
          where: { classroomId_userId: { classroomId: id, userId: user.id } },
          create: { classroomId: id, userId: user.id, role: user.role, status: 'WAITING' },
          update: { status: 'WAITING', leftAt: null, admittedAt: null, admittedById: null },
          select: { status: true },
        });
      }
      if (attendance.status !== 'ADMITTED' && attendance.status !== 'JOINED') {
        if (notifyTeacher) {
          await this.notifications.createNotification({
            recipientId: classroom.teacherId,
            actorId: user.id,
            type: 'VIRTUAL_CLASS_ADMISSION_REQUEST',
            title: 'Student waiting to join class',
            message: `${user.name || 'A student'} is waiting to join ${classroom.title}.`,
            entityId: id,
            entityType: 'VirtualClassroom',
          });
        }
        return { waiting: true, status: attendance.status, message: 'Waiting for your teacher to admit you.' };
      }
    }

    const config = this.liveKitConfig();
    const attendee = await this.prisma.user.findFirst({ where: { id: user.id, schoolId: user.schoolId }, select: { name: true } });
    if (!attendee) throw new ForbiddenException('Your school account could not be verified.');
    await this.prisma.virtualClassroomAttendance.upsert({
      where: { classroomId_userId: { classroomId: id, userId: user.id } },
      create: { classroomId: id, userId: user.id, role: user.role, status: 'JOINED', joinedAt: new Date(), joinCount: 1 },
      update: { status: 'JOINED', joinedAt: new Date(), leftAt: null, joinCount: { increment: 1 } },
    });

    const token = sign({
      name: attendee.name,
      metadata: JSON.stringify({ schoolId: user.schoolId, classroomId: id, role: user.role }),
      video: {
        roomJoin: true,
        room: classroom.roomName,
        canPublish: true,
        canSubscribe: true,
        canPublishData: true,
      },
    }, config.secret, { algorithm: 'HS256', issuer: config.key, subject: user.id, expiresIn: '2h' });

    return { waiting: false, url: config.url, token, roomName: classroom.roomName, role: user.role };
  }

  async admission(user: JwtUser, id: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanView(user, classroom);
    if (user.role !== 'STUDENT') throw new ForbiddenException('Only students can check their waiting-room status.');
    const attendance = await this.prisma.virtualClassroomAttendance.findUnique({
      where: { classroomId_userId: { classroomId: id, userId: user.id } },
      select: { status: true, admittedAt: true },
    });
    return attendance ?? { status: 'NOT_REQUESTED', admittedAt: null };
  }

  async waitingRoom(user: JwtUser, id: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanManage(user, classroom);
    return this.prisma.virtualClassroomAttendance.findMany({
      where: { classroomId: id, status: 'WAITING' },
      include: {
        user: {
          select: {
            id: true,
            name: true,
            avatarUrl: true,
            studentProfile: {
              select: { rollNo: true, classRoom: { select: { name: true, section: true } } },
            },
          },
        },
      },
      orderBy: { createdAt: 'asc' },
    });
  }

  async admit(user: JwtUser, id: string, participantId: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanManage(user, classroom);
    if (classroom.status !== 'LIVE') throw new ConflictException('Start the class before admitting students.');
    const profile = await this.prisma.studentProfile.findFirst({
      where: { schoolId: user.schoolId, userId: participantId, classRoomId: classroom.classRoomId, status: 'ACTIVE' },
      select: { userId: true },
    });
    if (!profile) throw new NotFoundException('Student was not found in this class.');
    const participant = await this.prisma.virtualClassroomAttendance.upsert({
      where: { classroomId_userId: { classroomId: id, userId: participantId } },
      create: { classroomId: id, userId: participantId, role: 'STUDENT', status: 'ADMITTED', admittedAt: new Date(), admittedById: user.id },
      update: { status: 'ADMITTED', admittedAt: new Date(), admittedById: user.id },
    });
    await this.notifications.createNotification({
      recipientId: participantId,
      actorId: user.id,
      type: 'VIRTUAL_CLASS_ADMITTED',
      title: 'You can join your class',
      message: `${classroom.title} is ready for you to join.`,
      entityId: id,
      entityType: 'VirtualClassroom',
    });
    return participant;
  }

  async leave(user: JwtUser, id: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanView(user, classroom);
    const attendance = await this.prisma.virtualClassroomAttendance.findUnique({ where: { classroomId_userId: { classroomId: id, userId: user.id } } });
    if (!attendance) return { success: true, status: 'NOT_JOINED' };
    const now = new Date();
    if (attendance.status === 'WAITING' || attendance.status === 'ADMITTED') {
      const updated = await this.prisma.virtualClassroomAttendance.update({
        where: { id: attendance.id },
        data: { status: 'LEFT', leftAt: now },
      });
      return { success: true, status: updated.status, totalSeconds: updated.totalSeconds };
    }
    if (attendance.status !== 'JOINED' || !attendance.joinedAt) return { success: true, status: attendance.status };
    const seconds = Math.max(0, Math.floor((now.getTime() - attendance.joinedAt.getTime()) / 1000));
    const updated = await this.prisma.virtualClassroomAttendance.update({
      where: { id: attendance.id },
      data: { status: 'LEFT', leftAt: now, totalSeconds: { increment: seconds } },
    });
    return { success: true, status: updated.status, totalSeconds: updated.totalSeconds };
  }

  async attendance(user: JwtUser, id: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanManage(user, classroom);
    return this.prisma.virtualClassroomAttendance.findMany({
      where: { classroomId: id },
      include: {
        user: {
          select: {
            id: true,
            name: true,
            role: true,
            studentProfile: {
              select: { rollNo: true, classRoom: { select: { name: true, section: true } } },
            },
          },
        },
      },
      orderBy: [{ status: 'asc' }, { joinedAt: 'asc' }],
    });
  }

  async messages(user: JwtUser, id: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanView(user, classroom);
    if (!PARTICIPANT_ROLES.has(user.role)) throw new ForbiddenException('Parents cannot access live class chat.');
    return this.prisma.virtualClassroomMessage.findMany({
      where: { classroomId: id },
      include: { user: { select: { id: true, name: true, role: true, avatarUrl: true } } },
      orderBy: { createdAt: 'desc' },
      take: 100,
    }).then((rows) => rows.reverse());
  }

  async sendMessage(user: JwtUser, id: string, body: CreateVirtualClassroomMessageDto) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanView(user, classroom);
    if (!PARTICIPANT_ROLES.has(user.role)) throw new ForbiddenException('Parents cannot send live class messages.');
    const content = body.content.trim();
    if (!content) throw new BadRequestException('Message cannot be empty.');
    const attendance = await this.prisma.virtualClassroomAttendance.findUnique({ where: { classroomId_userId: { classroomId: id, userId: user.id } }, select: { status: true } });
    if (!attendance || !['JOINED', 'ADMITTED'].includes(attendance.status)) throw new ForbiddenException('Join the class before sending a message.');
    return this.prisma.virtualClassroomMessage.create({
      data: { classroomId: id, userId: user.id, content },
      include: { user: { select: { id: true, name: true, role: true, avatarUrl: true } } },
    });
  }

  async resources(user: JwtUser, id: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanView(user, classroom);
    return this.prisma.virtualClassroomResource.findMany({ where: { classroomId: id }, orderBy: { createdAt: 'desc' } });
  }

  async addResource(user: JwtUser, id: string, body: CreateVirtualClassroomResourceDto) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanManage(user, classroom);
    let url: URL;
    try { url = new URL(body.fileUrl); } catch { throw new BadRequestException('A valid https resource URL is required.'); }
    if (url.protocol !== 'https:') throw new BadRequestException('Only secure https resource URLs are allowed.');
    return this.prisma.virtualClassroomResource.create({
      data: { classroomId: id, uploadedById: user.id, title: body.title.trim(), fileName: body.fileName.trim(), fileUrl: url.toString(), mimeType: body.mimeType?.trim() || null },
    });
  }

  async polls(user: JwtUser, id: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanView(user, classroom);
    return this.prisma.virtualClassroomPoll.findMany({
      where: { classroomId: id },
      include: { responses: user.role === 'PARENT' ? false : { where: { userId: user.id }, select: { answer: true } } },
      orderBy: { createdAt: 'desc' },
    });
  }

  async createPoll(user: JwtUser, id: string, body: CreateVirtualClassroomPollDto) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanManage(user, classroom);
    const options = [...new Set(body.options.map((option) => option.trim()).filter(Boolean))];
    if (options.length < 2 || options.length > 8) throw new BadRequestException('A poll needs between 2 and 8 unique options.');
    return this.prisma.virtualClassroomPoll.create({
      data: { classroomId: id, createdById: user.id, question: body.question.trim(), options: options as Prisma.InputJsonValue },
    });
  }

  async answerPoll(user: JwtUser, id: string, pollId: string, body: AnswerVirtualClassroomPollDto) {
    if (user.role !== 'STUDENT') throw new ForbiddenException('Only students can answer a class poll.');
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanView(user, classroom);
    const poll = await this.prisma.virtualClassroomPoll.findFirst({ where: { id: pollId, classroomId: id, isActive: true } });
    if (!poll) throw new NotFoundException('Open poll not found.');
    const options = Array.isArray(poll.options) ? poll.options.map(String) : [];
    const answer = body.answer.trim();
    if (!options.includes(answer)) throw new BadRequestException('Select one of the available poll options.');
    return this.prisma.virtualClassroomPollResponse.upsert({
      where: { pollId_userId: { pollId, userId: user.id } },
      create: { pollId, userId: user.id, answer },
      update: { answer, createdAt: new Date() },
    });
  }

  async closePoll(user: JwtUser, id: string, pollId: string) {
    const classroom = await this.classroomOrThrow(user, id);
    await this.assertCanManage(user, classroom);
    const poll = await this.prisma.virtualClassroomPoll.findFirst({ where: { id: pollId, classroomId: id } });
    if (!poll) throw new NotFoundException('Poll not found.');
    return this.prisma.virtualClassroomPoll.update({ where: { id: pollId }, data: { isActive: false, closedAt: new Date() } });
  }

  private recordingConfigured() {
    // R2 credentials alone cannot record a room; an Egress worker and its
    // lifecycle endpoints must also be configured before this can be enabled.
    return false;
  }

  private liveKitConfig() {
    const key = process.env.LIVEKIT_API_KEY;
    const secret = process.env.LIVEKIT_API_SECRET;
    const rawUrl = process.env.LIVEKIT_URL;
    if (!key || !secret || !rawUrl) {
      throw new ServiceUnavailableException('Live classroom video is not configured for this school yet.');
    }
    let url: URL;
    try { url = new URL(rawUrl); } catch { throw new ServiceUnavailableException('The LiveKit server URL is invalid.'); }
    if (!['ws:', 'wss:', 'http:', 'https:'].includes(url.protocol)) {
      throw new ServiceUnavailableException('The LiveKit server URL must use ws, wss, http, or https.');
    }
    return {
      key,
      secret,
      url: `${url.protocol === 'http:' ? 'ws:' : url.protocol === 'https:' ? 'wss:' : url.protocol}//${url.host}`,
    };
  }

  private async notifyClass(id: string, actorId: string, type: string, title: string, message: string) {
    const classroom = await this.prisma.virtualClassroom.findUnique({ where: { id }, select: { schoolId: true, classRoomId: true, teacherId: true } });
    if (!classroom) return;
    const students = await this.prisma.studentProfile.findMany({
      where: { schoolId: classroom.schoolId, classRoomId: classroom.classRoomId, status: 'ACTIVE' },
      select: { userId: true },
    });
    const studentIds = students.map((student) => student.userId);
    const parents = studentIds.length
      ? await this.prisma.parentChild.findMany({
          where: { childId: { in: studentIds }, parent: { schoolId: classroom.schoolId, role: 'PARENT' } },
          select: { parentId: true },
        })
      : [];
    await this.notifications.createNotifications(
      [classroom.teacherId, ...studentIds, ...parents.map((parent) => parent.parentId)],
      { actorId, type, title, message, entityId: id, entityType: 'VirtualClassroom' },
    );
  }
}
