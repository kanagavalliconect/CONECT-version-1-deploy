
import {
  Injectable,
  Logger,
  BadRequestException,
} from '@nestjs/common';

import { PrismaService } from '../database/prisma.service';
import { NotificationsService } from '../modules/notifications/notifications.service';

type InstitutionAudience = 'STUDENTS' | 'TEACHERS' | 'BOTH';

@Injectable()
export class AnnouncementsService {
  private readonly logger = new Logger(AnnouncementsService.name);

  constructor(
    private readonly prisma: PrismaService,
    private readonly notifications: NotificationsService,
  ) {}

  // CREATE ANNOUNCEMENT
  async createInstitutionAnnouncement(data: {
    title: string;
    message: string;
    audience: InstitutionAudience;
    institutionId: string;
    actorId?: string;
    targetClassIds?: string[];
  }) {
    const institution = await this.prisma.school.findUnique({
      where: { id: data.institutionId },
      select: { id: true },
    });

    if (!institution) {
      throw new BadRequestException('Institution not found');
    }

    const targetClassIds = [
      ...new Set(data.targetClassIds ?? []),
    ];

    // Validate that selected classes belong to this institution.
    if (targetClassIds.length > 0) {
      const validClassCount = await this.prisma.classRoom.count({
        where: {
          id: { in: targetClassIds },
          schoolId: data.institutionId,
        },
      });

      if (validClassCount !== targetClassIds.length) {
        throw new BadRequestException(
          'One or more selected classes do not belong to this institution',
        );
      }
    }

    const announcement =
      await this.prisma.institutionAnnouncement.create({
        data: {
          title: data.title,
          message: data.message,
          audience: data.audience,
          institutionId: data.institutionId,
          targetClassIds,
        },
      });

    this.logger.log(
      `Institution announcement created: ${announcement.id}` ,
    );

    try {
      const recipientIds = await this.getAnnouncementRecipientIds({
        institutionId: data.institutionId,
        audience: data.audience,
        targetClassIds,
      });
      await this.notifications.createNotifications(recipientIds, {
        actorId: data.actorId,
        type: 'ANNOUNCEMENT',
        title: 'New announcement: ' + announcement.title,
        message: announcement.message.slice(0, 240),
        entityId: announcement.id,
        entityType: 'ANNOUNCEMENT',
      });
    } catch (error) {
      this.logger.error('Announcement notification failed: ' + String(error));
    }

    return announcement;
  }

  private async getAnnouncementRecipientIds(data: {
    institutionId: string;
    audience: InstitutionAudience;
    targetClassIds: string[];
  }): Promise<string[]> {
    const recipientIds: string[] = [];
    const classRoomIds = data.targetClassIds;

    if (data.audience === 'STUDENTS' || data.audience === 'BOTH') {
      const studentWhere: any = {
        schoolId: data.institutionId,
        role: { in: ['STUDENT', 'COLLEGE_STUDENT'] },
        status: 'ACTIVE',
      };
      if (classRoomIds.length > 0) {
        studentWhere.studentProfile = { is: { classRoomId: { in: classRoomIds } } };
      }
      const students = await this.prisma.user.findMany({ where: studentWhere, select: { id: true } });
      recipientIds.push(...students.map((user) => user.id));

      const parentChildWhere: any = { schoolId: data.institutionId };
      if (classRoomIds.length > 0) {
        parentChildWhere.studentProfile = { is: { classRoomId: { in: classRoomIds } } };
      }
      const parentLinks = await this.prisma.parentChild.findMany({
        where: {
          child: { is: parentChildWhere },
          parent: { is: { role: 'PARENT', status: 'ACTIVE' } },
        },
        select: { parentId: true },
      });
      recipientIds.push(...parentLinks.map((link) => link.parentId));
    }

    if (data.audience === 'TEACHERS' || data.audience === 'BOTH') {
      const teachers = await this.prisma.user.findMany({
        where: {
          schoolId: data.institutionId,
          role: { in: ['TEACHER', 'COLLEGE_FACULTY'] },
          status: 'ACTIVE',
        },
        select: { id: true },
      });
      recipientIds.push(...teachers.map((user) => user.id));
    }

    return [...new Set(recipientIds)];
  }

  // ADMIN: GET ALL ANNOUNCEMENTS
  async getInstitutionAnnouncements(institutionId: string) {
    return this.prisma.institutionAnnouncement.findMany({
      where: { institutionId },
      orderBy: { createdAt: 'desc' },
    });
  }

  // STUDENT / TEACHER / PARENT: GET VISIBLE ANNOUNCEMENTS
  async getAnnouncementsForUser(data: {
    institutionId?: string;
    role: string;
    userId: string;
  }) {
    const { institutionId, role, userId } = data;

    // STUDENT
    if (['STUDENT', 'COLLEGE_STUDENT'].includes(role)) {
      if (!institutionId) {
        throw new BadRequestException('Institution not found');
      }

      const profile = await this.prisma.studentProfile.findUnique({
        where: { userId },
        select: {
          classRoomId: true,
        },
      });

      const classRoomId = profile?.classRoomId;

      return this.prisma.institutionAnnouncement.findMany({
        where: {
          institutionId,
          audience: {
            in: ['STUDENTS', 'BOTH'],
          },
          OR: [
            { targetClassIds: { isEmpty: true } },
            ...(classRoomId
              ? [{ targetClassIds: { has: classRoomId } }]
              : []),
          ],
        },
        orderBy: { createdAt: 'desc' },
      });
    }

    // TEACHER / COLLEGE FACULTY
    if (['TEACHER', 'COLLEGE_FACULTY'].includes(role)) {
      if (!institutionId) {
        throw new BadRequestException('Institution not found');
      }

      return this.prisma.institutionAnnouncement.findMany({
        where: {
          institutionId,
          audience: {
            in: ['TEACHERS', 'BOTH'],
          },
        },
        orderBy: { createdAt: 'desc' },
      });
    }

    // PARENT: GET ANNOUNCEMENTS FOR ALL LINKED CHILDREN
    if (role === 'PARENT') {
      const links = await this.prisma.parentChild.findMany({
        where: {
          parentId: userId,
        },
        include: {
          child: {
            select: {
              schoolId: true,
              studentProfile: {
                select: {
                  classRoomId: true,
                },
              },
            },
          },
        },
      });

      if (links.length === 0) {
        return [];
      }

      const institutionIds = [
        ...new Set(
          links
            .map((link) => link.child.schoolId)
            .filter((id): id is string => Boolean(id)),
        ),
      ];

      const classRoomIds = [
        ...new Set(
          links
            .map((link) => link.child.studentProfile?.classRoomId)
            .filter((id): id is string => Boolean(id)),
        ),
      ];

      if (institutionIds.length === 0) {
        return [];
      }

      const targetConditions: any[] = [
        { targetClassIds: { isEmpty: true } },
      ];

      if (classRoomIds.length > 0) {
        targetConditions.push({
          targetClassIds: {
            hasSome: classRoomIds,
          },
        });
      }

      return this.prisma.institutionAnnouncement.findMany({
        where: {
          institutionId: {
            in: institutionIds,
          },
          audience: {
            in: ['STUDENTS', 'BOTH'],
          },
          OR: targetConditions,
        },
        orderBy: {
          createdAt: 'desc',
        },
      });
    }

    throw new BadRequestException('Invalid user role');
  }
}
