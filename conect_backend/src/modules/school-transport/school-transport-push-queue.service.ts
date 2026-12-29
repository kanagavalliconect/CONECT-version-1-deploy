import { Injectable, Logger, NotFoundException, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolTransportNotificationService } from './school-transport-notification.service';

@Injectable()
export class SchoolTransportPushQueueService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(SchoolTransportPushQueueService.name);
  private timer?: ReturnType<typeof setInterval>;
  private running = false;

  constructor(private readonly db: PrismaService, private readonly delivery: SchoolTransportNotificationService) {}

  /** Queue the complete recipient list supplied by the calling integration. */
  async enqueue(eventId: string, recipientIds: string[]) {
    const recipients = [...new Set(recipientIds.filter(Boolean))];
    if (!recipients.length) return { queued: 0 };
    return this.db.$transaction(async tx => {
      const event = await tx.schoolTransportNotificationEvent.findUnique({ where: { id: eventId }, select: { id: true } });
      if (!event) throw new NotFoundException('Transport notification event not found.');
      const result = await tx.schoolTransportPushJob.createMany({
        data: recipients.map(recipientId => ({ eventId, recipientId })), skipDuplicates: true,
      });
      if (result.count) await tx.schoolTransportNotificationEvent.update({ where: { id: eventId }, data: { deliveredAt: null } });
      return { queued: result.count };
    });
  }

  onModuleInit() {
    this.timer = setInterval(() => { void this.processPending(); }, 15000);
    this.timer.unref();
    void this.processPending();
  }

  onModuleDestroy() {
    if (this.timer) clearInterval(this.timer);
  }

  /** Builds notification audiences from the trip's transport roster. */
  private async queueRosterEvents(now: Date) {
    const events = await this.db.schoolTransportNotificationEvent.findMany({
      where: { recipientsQueuedAt: null, nextResolutionAt: { lte: now } },
      select: { id: true, assignmentId: true, trip: { select: { routeId: true, route: { select: { schoolId: true } } } } },
      orderBy: { createdAt: 'asc' }, take: 50,
    });
    for (const event of events) {
      try {
        const schoolId = event.trip.route.schoolId;
        const assignments = await this.db.schoolTransportAssignment.findMany({
          where: { routeId: event.trip.routeId, ...(event.assignmentId ? { id: event.assignmentId } : {}), student: { schoolId } },
          select: { student: { select: { userId: true } } },
        });
        const students = [...new Set(assignments.map(a => a.student.userId))];
        if (students.length) {
          const parents = await this.db.parentChild.findMany({
            where: { childId: { in: students }, parent: { schoolId, role: 'PARENT' } },
            select: { parentId: true },
          });
          await this.enqueue(event.id, [...students, ...parents.map(p => p.parentId)]);
          await this.db.schoolTransportNotificationEvent.update({ where: { id: event.id }, data: { recipientsQueuedAt: now } });
          continue;
        }
      } catch {
        this.logger.warn('Could not queue a school transport notification audience.');
      }
      await this.db.schoolTransportNotificationEvent.update({
        where: { id: event.id }, data: { nextResolutionAt: new Date(now.getTime() + 300000) },
      });
    }
  }

  async processPending() {
    if (this.running) return;
    this.running = true;
    try {
      const now = new Date();
      await this.queueRosterEvents(now);
      const due = { OR: [
        { state: 'PENDING' as const, availableAt: { lte: now } },
        { state: 'PROCESSING' as const, leaseUntil: { lte: now } },
      ] };
      await this.db.schoolTransportPushJob.updateMany({
        where: { ...due, attempts: { gte: 5 } }, data: { state: 'FAILED', leaseUntil: null },
      });
      const jobs = await this.db.schoolTransportPushJob.findMany({
        where: { ...due, attempts: { lt: 5 } }, orderBy: [{ availableAt: 'asc' }, { id: 'asc' }], take: 50,
      });
      for (const job of jobs) {
        const claim = await this.db.schoolTransportPushJob.updateMany({
          where: { id: job.id, ...due, attempts: job.attempts },
          data: { state: 'PROCESSING', attempts: { increment: 1 }, leaseUntil: new Date(Date.now() + 120000) },
        });
        if (!claim.count) continue;
        try {
          await this.delivery.deliver(job.eventId, [job.recipientId]);
        } catch {
          const attempts = job.attempts + 1;
          await this.db.schoolTransportPushJob.updateMany({ where: { id: job.id, state: 'PROCESSING', attempts }, data: {
            state: attempts >= 5 ? 'FAILED' : 'PENDING', leaseUntil: null,
            availableAt: new Date(Date.now() + Math.min(300000, 15000 * 2 ** (attempts - 1))),
          } });
          continue;
        }
        const completed = await this.db.schoolTransportPushJob.updateMany({
          where: { id: job.id, state: 'PROCESSING', attempts: job.attempts + 1 }, data: { state: 'COMPLETED', leaseUntil: null },
        });
        if (!completed.count) continue;
        const remaining = await this.db.schoolTransportPushJob.count({ where: { eventId: job.eventId, state: { not: 'COMPLETED' } } });
        if (!remaining) await this.db.schoolTransportNotificationEvent.update({ where: { id: job.eventId }, data: { deliveredAt: new Date() } });
      }
    } catch {
      this.logger.warn('Could not process school transport push queue.');
    } finally {
      this.running = false;
    }
  }
}
