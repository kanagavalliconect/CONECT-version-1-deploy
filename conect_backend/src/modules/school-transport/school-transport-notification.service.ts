import { Injectable, NotFoundException } from '@nestjs/common';
import { SchoolTransportNotificationKind } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';
import { NotificationsService } from '../notifications/notifications.service';

const messages: Record<SchoolTransportNotificationKind, { title: string; message: string }> = {
  TRIP_STARTED: { title: 'Bus trip started', message: 'The school bus trip has started.' },
  RETURN_STARTED: { title: 'Return trip started', message: 'The return bus trip has started.' },
  APPROACHING_STOP: { title: 'Bus approaching', message: 'The bus is near the assigned stop.' },
  BOARDED: { title: 'Boarding confirmed', message: 'Student boarding has been confirmed.' },
  REACHED_SCHOOL: { title: 'School arrival confirmed', message: 'Student arrival at school has been confirmed.' },
  DROPPED_OFF: { title: 'Drop-off confirmed', message: 'Student drop-off has been confirmed.' },
  TRIP_COMPLETED: { title: 'Bus trip completed', message: 'The school bus trip has completed.' },
};

@Injectable()
export class SchoolTransportNotificationService {
  constructor(private readonly db: PrismaService, private readonly notifications: NotificationsService) {}

  /** Delivers to recipients supplied by the calling integration. */
  async deliver(eventId: string, recipientIds: string[]) {
    const recipients = [...new Set(recipientIds.filter(Boolean))];
    if (!recipients.length) return { created: 0 };
    const result = await this.db.$transaction(async tx => {
      const event = await tx.schoolTransportNotificationEvent.findUnique({ where: { id: eventId } });
      if (!event) throw new NotFoundException('Transport notification event not found.');
      const deliveries = await tx.schoolTransportNotificationDelivery.createManyAndReturn({
        data: recipients.map(recipientId => ({ eventId, recipientId })), skipDuplicates: true,
      });
      const message = messages[event.kind];
      if (deliveries.length) {
        await tx.notification.createMany({ data: deliveries.map(d => ({
          recipientId: d.recipientId, type: `TRANSPORT_${event.kind}`,
          title: message.title, message: message.message, entityId: event.tripId, entityType: 'SCHOOL_TRANSPORT_TRIP',
        })) });
      }
      return { recipientIds: deliveries.map(d => d.recipientId), kind: event.kind, tripId: event.tripId, title: message.title };
    });
    if (result.recipientIds.length) {
      await this.notifications.sendPushNotification(result.recipientIds, {
        type: `TRANSPORT_${result.kind}`, title: result.title, message: result.title,
        entityId: result.tripId, entityType: 'SCHOOL_TRANSPORT_TRIP',
      });
    }
    return { created: result.recipientIds.length };
  }
}
