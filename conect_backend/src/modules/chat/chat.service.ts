
import {
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { Role } from '@prisma/client';

@Injectable()
export class ChatService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  private async getTeacherClassIds(userId: string): Promise<string[]> {
    const [profile, classTeacherRooms, timetableRows] = await Promise.all([
      this.prisma.teacherProfile.findUnique({
        where: { userId },
        select: { classRoomIds: true },
      }),
      this.prisma.classRoom.findMany({
        where: { classTeacherId: userId },
        select: { id: true },
      }),
      this.prisma.timetable.findMany({
        where: { teacherId: userId },
        select: { classRoomId: true },
        distinct: ['classRoomId'],
      }),
    ]);

    return [
      ...new Set([
        ...(profile?.classRoomIds ?? []),
        ...classTeacherRooms.map((item) => item.id),
        ...timetableRows.map((item) => item.classRoomId),
      ]),
    ];
  }

  private async getStudentClassIds(userId: string): Promise<string[]> {
    const profile = await this.prisma.studentProfile.findUnique({
      where: { userId },
      select: { classRoomId: true },
    });

    return profile?.classRoomId ? [profile.classRoomId] : [];
  }

  private async getParentClassIds(userId: string): Promise<string[]> {
    const parent = await this.prisma.user.findUnique({
      where: { id: userId },
      select: { parentOf: true, schoolId: true, email: true },
    });

    if (!parent?.schoolId) return [];

    const [links, guardianProfiles, legacyChild] = await Promise.all([
      this.prisma.parentChild.findMany({
        where: {
          parentId: userId,
          child: {
            schoolId: parent.schoolId,
            role: { in: [Role.STUDENT, Role.COLLEGE_STUDENT] },
            status: 'ACTIVE',
          },
        },
        select: { childId: true },
      }),
      parent.email
        ? this.prisma.studentProfile.findMany({
            where: {
              schoolId: parent.schoolId,
              guardianEmail: { equals: parent.email, mode: 'insensitive' },
              user: {
                role: { in: [Role.STUDENT, Role.COLLEGE_STUDENT] },
                status: 'ACTIVE',
              },
            },
            select: { userId: true },
          })
        : Promise.resolve([]),
      parent.parentOf
        ? this.prisma.user.findFirst({
            where: {
              id: parent.parentOf,
              schoolId: parent.schoolId,
              role: { in: [Role.STUDENT, Role.COLLEGE_STUDENT] },
              status: 'ACTIVE',
            },
            select: { id: true },
          })
        : Promise.resolve(null),
    ]);

    const studentIds = [
      ...new Set([
        ...links.map((link) => link.childId),
        ...guardianProfiles.map((profile) => profile.userId),
        ...(legacyChild ? [legacyChild.id] : []),
      ]),
    ];
    if (!studentIds.length) return [];

    const profiles = await this.prisma.studentProfile.findMany({
      where: {
        schoolId: parent.schoolId,
        userId: { in: studentIds },
      },
      select: { classRoomId: true },
    });
    return [
      ...new Set(
        profiles
          .map((profile) => profile.classRoomId)
          .filter((classRoomId): classRoomId is string => Boolean(classRoomId)),
      ),
    ];
  }

  private async getAllowedContactIds(user: JwtUser): Promise<string[]> {
    const { schoolId } = this.schoolScope.scope(user);

    if (user.role === Role.ADMIN) {
      const users = await this.prisma.user.findMany({
        where: {
          schoolId,
          status: 'ACTIVE',
          role: {
            in: [Role.TEACHER, Role.STUDENT, Role.PARENT],
          },
        },
        select: { id: true },
      });

      return users.map((item) => item.id);
    }

    if (user.role === Role.TEACHER) {
      const classIds = await this.getTeacherClassIds(user.id);
      if (!classIds.length) return [];

      const students = await this.prisma.studentProfile.findMany({
        where: {
          schoolId,
          classRoomId: { in: classIds },
          user: { status: 'ACTIVE' },
        },
        select: { userId: true },
      });

      const studentIds = students.map((item) => item.userId);

      const parents = studentIds.length
        ? await this.prisma.user.findMany({
            where: {
              schoolId,
              role: Role.PARENT,
              status: 'ACTIVE',
              parentOf: { in: studentIds },
            },
            select: { id: true },
          })
        : [];

      return [...new Set([
        ...studentIds,
        ...parents.map((item) => item.id),
      ])];
    }

    if (user.role === Role.STUDENT || user.role === Role.PARENT) {
      const classIds =
        user.role === Role.STUDENT
          ? await this.getStudentClassIds(user.id)
          : await this.getParentClassIds(user.id);

      if (!classIds.length) return [];

      const teachers = await this.prisma.user.findMany({
        where: {
          schoolId,
          role: Role.TEACHER,
          status: 'ACTIVE',
          OR: [
            { teacherProfile: { is: { classRoomIds: { hasSome: classIds } } } },
            { classTeacherOf: { some: { id: { in: classIds } } } },
            { teacherAttendance: { some: { schoolId } } },
          ],
        },
        select: { id: true },
      });

      const timetableTeachers = await this.prisma.timetable.findMany({
  where: {
    schoolId,
    classRoomId: { in: classIds },
    teacherId: { not: null },
  },
  select: { teacherId: true },
  distinct: ['teacherId'],
});

      

      return [...new Set([
        ...teachers.map((item) => item.id),
        ...timetableTeachers
          .map((item) => item.teacherId)
          .filter((id): id is string => Boolean(id)),
      ])];
    }

    return [];
  }

  async canCommunicate(
    sender: JwtUser,
    receiverId: string,
  ): Promise<boolean> {
    if (sender.id === receiverId) return false;

    const receiver = await this.prisma.user.findUnique({
      where: { id: receiverId },
      select: {
        id: true,
        role: true,
        schoolId: true,
        status: true,
      },
    });

    if (!receiver || receiver.status !== 'ACTIVE') return false;
    if (receiver.schoolId !== sender.schoolId) return false;

    const senderRole = sender.role;
    const receiverRole = receiver.role;

    const chatRoles: Role[] = [
  Role.ADMIN,
  Role.TEACHER,
  Role.STUDENT,
  Role.PARENT,
];

if (
  !chatRoles.includes(senderRole as Role) ||
  !chatRoles.includes(receiverRole as Role)
) {
  return false;
}

   

    // Admin can communicate with teachers, students and parents.
    if (senderRole === Role.ADMIN || receiverRole === Role.ADMIN) {
      return senderRole !== Role.ADMIN || receiverRole !== Role.ADMIN;
    }

    // Teacher <-> student or parent, only within assigned classes.
    if (senderRole === Role.TEACHER) {
      if (
        receiverRole !== Role.STUDENT &&
        receiverRole !== Role.PARENT
      ) {
        return false;
      }

      const teacherClasses = await this.getTeacherClassIds(sender.id);

      const otherClasses =
        receiverRole === Role.STUDENT
          ? await this.getStudentClassIds(receiverId)
          : await this.getParentClassIds(receiverId);

      return otherClasses.some((id) => teacherClasses.includes(id));
    }

    // Student/parent -> teacher, only within their child's/their class.
    if (
      senderRole === Role.STUDENT ||
      senderRole === Role.PARENT
    ) {
      if (receiverRole !== Role.TEACHER) return false;

      const allowedClasses =
        senderRole === Role.STUDENT
          ? await this.getStudentClassIds(sender.id)
          : await this.getParentClassIds(sender.id);

      const teacherClasses = await this.getTeacherClassIds(receiverId);

      return allowedClasses.some((id) => teacherClasses.includes(id));
    }

    return false;
  }

  private async assertCanCommunicate(
    user: JwtUser,
    partnerId: string,
  ) {
    const { schoolId } = this.schoolScope.scope(user);
    const allowed = await this.canCommunicate(user, partnerId);

    if (!allowed) {
      throw new ForbiddenException(
        'You are not allowed to communicate with this user.',
      );
    }

    return schoolId;
  }

  // Contacts include eligible users even if no conversation exists yet.
  async getContacts(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);
    const ids = await this.getAllowedContactIds(user);

    if (!ids.length) return [];

    const contacts = await this.prisma.user.findMany({
      where: {
        id: { in: ids },
        schoolId,
        status: 'ACTIVE',
      },
      select: {
        id: true,
        name: true,
        role: true,
        avatarUrl: true,
      },
      orderBy: { name: 'asc' },
    });

    return contacts;
  }

  async getThreads(user: JwtUser) {
    const { schoolId } = this.schoolScope.scope(user);

    const messages = await this.prisma.message.findMany({
      where: {
        OR: [
          { senderId: user.id },
          { receiverId: user.id },
        ],
        sender: { schoolId },
        receiver: { schoolId },
      },
      orderBy: { createdAt: 'desc' },
      include: {
        sender: {
          select: { id: true, name: true, role: true },
        },
        receiver: {
          select: { id: true, name: true, role: true },
        },
      },
    });

    const threads = new Map<string, any>();

    for (const message of messages) {
      const partner =
        message.senderId === user.id
          ? message.receiver
          : message.sender;

      if (!threads.has(partner.id)) {
        threads.set(partner.id, {
          partnerId: partner.id,
          name: partner.name,
          role: partner.role,
          lastMessage: message.content,
          lastMessageAt: message.createdAt.toISOString(),
          unread: 0,
        });
      }

      if (
        message.receiverId === user.id &&
        message.readAt === null
      ) {
        threads.get(partner.id).unread++;
      }
    }

    const allowedIds = new Set(await this.getAllowedContactIds(user));

    return [...threads.entries()]
      .filter(([partnerId]) => allowedIds.has(partnerId))
      .map(([, thread]) => thread);
  }

  async getMessages(user: JwtUser, partnerId: string) {
    await this.assertCanCommunicate(user, partnerId);

    const now = new Date();

    await this.prisma.message.updateMany({
      where: {
        senderId: partnerId,
        receiverId: user.id,
        readAt: null,
      },
      data: { readAt: now },
    });

    const messages = await this.prisma.message.findMany({
      where: {
        OR: [
          { senderId: user.id, receiverId: partnerId },
          { senderId: partnerId, receiverId: user.id },
        ],
      },
      orderBy: { createdAt: 'asc' },
      take: 200,
    });

    return messages.map((message) => ({
      id: message.id,
      senderId: message.senderId,
      receiverId: message.receiverId,
      content: message.content,
      createdAt: message.createdAt.toISOString(),
      readAt:
        message.senderId === partnerId && message.receiverId === user.id
          ? now.toISOString()
          : message.readAt?.toISOString() ?? null,
    }));
  }

  async markRead(user: JwtUser, partnerId: string) {
    await this.assertCanCommunicate(user, partnerId);

    const now = new Date();

    const result = await this.prisma.message.updateMany({
      where: {
        senderId: partnerId,
        receiverId: user.id,
        readAt: null,
      },
      data: { readAt: now },
    });

    return {
      success: true,
      updatedCount: result.count,
      readAt: now.toISOString(),
    };
  }

  async unreadCount(user: JwtUser) {
    const allowedIds = await this.getAllowedContactIds(user);

    if (!allowedIds.length) return { count: 0 };

    const count = await this.prisma.message.count({
      where: {
        receiverId: user.id,
        senderId: { in: allowedIds },
        readAt: null,
      },
    });

    return { count };
  }

  async sendMessage(
    user: JwtUser,
    partnerId: string,
    content: string,
  ) {
    await this.assertCanCommunicate(user, partnerId);

    const trimmed = content.trim();

    if (!trimmed || trimmed.length > 2000) {
      throw new ForbiddenException('Invalid message content');
    }

    const message = await this.prisma.message.create({
      data: {
        senderId: user.id,
        receiverId: partnerId,
        content: trimmed,
      },
    });

    return {
      id: message.id,
      senderId: message.senderId,
      receiverId: message.receiverId,
      content: message.content,
      createdAt: message.createdAt.toISOString(),
      readAt: null,
    };
  }
}
