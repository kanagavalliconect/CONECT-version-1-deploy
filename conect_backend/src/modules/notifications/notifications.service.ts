import { Injectable, Logger, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { getFirebaseAdminApp } from '../../common/firebase-admin-app';
import { getMessaging } from 'firebase-admin/messaging';

type NotificationPayload = {
  actorId?: string;
  type: string;
  title: string;
  message: string;
  entityId?: string;
  entityType?: string;
};

function firebaseMessaging() {
  return getMessaging(getFirebaseAdminApp());
}

@Injectable()
export class NotificationsService {
  private readonly logger = new Logger(NotificationsService.name);
  constructor(private readonly prisma: PrismaService) {}

  async sendPushNotification(userIds: string[], payload: NotificationPayload) {
    await this.sendPush([...new Set(userIds)], payload);
  }

  async registerDeviceToken(userId: string, token: string, platform?: string) {
    return this.prisma.devicePushToken.upsert({
      where: { token },
      create: { userId, token, platform: platform ?? null },
      update: { userId, platform: platform ?? null },
    });
  }

  async removeDeviceToken(userId: string, token: string) {
    const result = await this.prisma.devicePushToken.deleteMany({ where: { userId, token } });
    return { success: true, removed: result.count };
  }

  async createNotification(data: { recipientId: string } & NotificationPayload) {
    if (data.recipientId === data.actorId) return null;
    try {
      const notification = await this.prisma.notification.create({
        data: {
          recipientId: data.recipientId,
          actorId: data.actorId ?? null,
          type: data.type,
          title: data.title,
          message: data.message,
          entityId: data.entityId ?? null,
          entityType: data.entityType ?? null,
        },
      });
      await this.sendPush([data.recipientId], data);
      return notification;
    } catch (error) {
      this.logger.error('Could not create ' + data.type + ' notification: ' + String(error));
      return null;
    }
  }

  async createNotifications(recipientIds: string[], data: NotificationPayload) {
    const recipients = [...new Set(recipientIds)].filter((id) => id && id !== data.actorId);
    if (!recipients.length) return { created: 0 };
    try {
      const result = await this.prisma.notification.createMany({
        data: recipients.map((recipientId) => ({
          recipientId,
          actorId: data.actorId ?? null,
          type: data.type,
          title: data.title,
          message: data.message,
          entityId: data.entityId ?? null,
          entityType: data.entityType ?? null,
        })),
      });
      await this.sendPush(recipients, data);
      return { created: result.count };
    } catch (error) {
      this.logger.error('Could not create ' + data.type + ' notifications: ' + String(error));
      return { created: 0 };
    }
  }

  private async sendPush(userIds: string[], payload: NotificationPayload) {
    try {
      const rows = await this.prisma.devicePushToken.findMany({
        where: { userId: { in: userIds } },
        select: { token: true },
      });
      const tokens = [...new Set(rows.map((row) => row.token))];
      if (!tokens.length) return;

      // Push payload is generic: private message and announcement contents stay in Conect.
      const type = payload.type.toUpperCase();
      const announcement = type.includes('ANNOUNCEMENT');
      const message = type.includes('MESSAGE');
      const messaging = firebaseMessaging();
      for (let offset = 0; offset < tokens.length; offset += 500) {
        const batch = tokens.slice(offset, offset + 500);
        const result = await messaging.sendEachForMulticast({
          tokens: batch,
          notification: {
            title: announcement
              ? 'New announcement'
              : message
                ? 'New message'
                : payload.title || 'New notification',
            body: announcement
              ? 'Open Conect to view the announcement.'
              : message
                ? 'Open Conect to view your message.'
                : 'Open Conect to view the details.',
          },
          data: {
            kind: type,
            title: payload.title,
            ...(payload.entityId ? { entityId: payload.entityId } : {}),
            ...(payload.entityType ? { entityType: payload.entityType } : {}),
          },
          android: { priority: 'high', notification: { sound: 'default' } },
          apns: { payload: { aps: { sound: 'default' } } },
          webpush: { headers: { Urgency: 'high' } },
        });
        const invalidTokens = result.responses.flatMap((response, index) => {
          const code = response.error?.code;
          return !response.success && (code === 'messaging/registration-token-not-registered' || code === 'messaging/invalid-registration-token')
            ? [batch[index]] : [];
        });
        if (invalidTokens.length) {
          await this.prisma.devicePushToken.deleteMany({ where: { token: { in: invalidTokens } } });
        }
      }
    } catch (error) {
      this.logger.warn('Push delivery failed: ' + String(error));
    }
  }

  async getNotifications(user: JwtUser) {
    return this.prisma.notification.findMany({
      where: { recipientId: user.id },
      include: { actor: { select: { id: true, name: true, username: true, avatarUrl: true } } },
      orderBy: { createdAt: 'desc' },
      take: 50,
    });
  }

  async getUnreadCount(user: JwtUser) {
    const count = await this.prisma.notification.count({ where: { recipientId: user.id, isRead: false } });
    return { count };
  }

  async markAsRead(user: JwtUser, notificationId: string) {
    const notification = await this.prisma.notification.findFirst({ where: { id: notificationId, recipientId: user.id } });
    if (!notification) throw new NotFoundException('Notification not found');
    return this.prisma.notification.update({ where: { id: notificationId }, data: { isRead: true } });
  }

  async markAllAsRead(user: JwtUser) {
    const result = await this.prisma.notification.updateMany({
      // Make the endpoint idempotent and repair any stale read state for this user.
      where: { recipientId: user.id },
      data: { isRead: true },
    });
    return { success: true, updatedCount: result.count };
  }
}
