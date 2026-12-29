import { strict as assert } from 'assert';
import { test } from 'node:test';
import { PrismaService } from '../src/database/prisma.service';
import { SchoolTransportNotificationService } from '../src/modules/school-transport/school-transport-notification.service';
import { SchoolTransportPushQueueService } from '../src/modules/school-transport/school-transport-push-queue.service';

test('push queue completes successful jobs and retries failed jobs', async () => {
  const updates: Array<{ id: string; state: string }> = [];
  const db = {
    schoolTransportPushJob: {
      updateMany: async ({ where, data }: { where: { id?: string }; data: { state: string } }) => {
        if (where.id && data.state !== 'PROCESSING') updates.push({ id: where.id, state: data.state });
        return { count: 1 };
      },
      findMany: async () => [
        { id: 'one', eventId: 'e1', recipientId: 'u1', attempts: 0 },
        { id: 'two', eventId: 'e2', recipientId: 'u2', attempts: 1 },
      ],
      count: async () => 0,
    },
    schoolTransportNotificationEvent: { findMany: async () => [], update: async () => ({}) },
  };
  const delivery = { deliver: async (eventId: string) => { if (eventId === 'e2') throw new Error('temporary'); } };
  const queue = new SchoolTransportPushQueueService(db as unknown as PrismaService, delivery as unknown as SchoolTransportNotificationService);
  await queue.processPending();
  assert.deepEqual(updates, [{ id: 'one', state: 'COMPLETED' }, { id: 'two', state: 'PENDING' }]);
});

test('push queue deduplicates recipients when scheduling', async () => {
  let recipients: string[] = [];
  const tx = {
    schoolTransportNotificationEvent: { findUnique: async () => ({ id: 'e' }), update: async () => ({}) },
    schoolTransportPushJob: { createMany: async ({ data }: { data: Array<{ recipientId: string }> }) => {
      recipients = data.map(d => d.recipientId); return { count: data.length };
    } },
  };
  const db = { $transaction: async (fn: (value: typeof tx) => Promise<unknown>) => fn(tx) };
  const queue = new SchoolTransportPushQueueService(db as unknown as PrismaService, {} as SchoolTransportNotificationService);
  assert.deepEqual(await queue.enqueue('e', ['a', 'a', 'b']), { queued: 2 });
  assert.deepEqual(recipients, ['a', 'b']);
});

test('roster events schedule student and linked parent notifications', async () => {
  let queued: string[] = [];
  const event = { id: 'e', assignmentId: 'a', trip: { routeId: 'r', route: { schoolId: 's' } } };
  const db = {
    schoolTransportNotificationEvent: { findMany: async () => [event], findUnique: async () => event, update: async () => ({}) },
    schoolTransportAssignment: { findMany: async () => [{ student: { userId: 'student' } }] },
    parentChild: { findMany: async () => [{ parentId: 'parent' }] },
    schoolTransportPushJob: {
      createMany: async ({ data }: { data: Array<{ recipientId: string }> }) => {
        queued = data.map(d => d.recipientId); return { count: data.length };
      },
      updateMany: async () => ({ count: 0 }), findMany: async () => [],
    },
    $transaction: async (fn: (value: unknown) => Promise<unknown>) => fn(db),
  };
  const queue = new SchoolTransportPushQueueService(db as unknown as PrismaService, {} as SchoolTransportNotificationService);
  await queue.processPending();
  assert.deepEqual(queued, ['student', 'parent']);
});
