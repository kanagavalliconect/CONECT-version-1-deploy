import { strict as assert } from 'assert';
import { test } from 'node:test';
import { PrismaService } from '../src/database/prisma.service';
import { SchoolTransportRepository } from '../src/modules/school-transport/school-transport.repository';
import { SchoolTransportAttendanceService } from '../src/modules/school-transport/school-transport-attendance.service';
import { SchoolTransportService } from '../src/modules/school-transport/school-transport.service';
import { SchoolTransportTrackingService } from '../src/modules/school-transport/school-transport-tracking.service';
import { SchoolTransportLocationRepository } from '../src/modules/school-transport/school-transport-location.repository';

test('trip lifecycle queues one event for each transition', async () => {
  const events = new Map<string, string>();
  let status = 'SCHEDULED';
  const db = {
    schoolTransportTrip: {
      findFirst: async () => status === 'SCHEDULED' ? { direction: 'RETURN' } : null,
      updateMany: async ({ data }: { data: { status: string } }) => { status = data.status; return { count: 1 }; },
    },
    schoolTransportNotificationEvent: {
      upsert: async ({ where, create }: { where: { dedupeKey: string }; create: { kind: string } }) => {
        events.set(where.dedupeKey, create.kind);
      },
    },
    $transaction: async (action: (tx: unknown) => Promise<unknown>) => action(db),
  };
  const repo = new SchoolTransportRepository(db as unknown as PrismaService, new SchoolTransportService(),
    new SchoolTransportTrackingService(), {} as SchoolTransportLocationRepository);
  await repo.startTrip('school', 'trip', new Date(0));
  assert.equal(status, 'IN_PROGRESS');
  await repo.completeTrip('school', 'trip', new Date(60000), 2);
  assert.equal(status, 'COMPLETED');
  assert.deepEqual([...events.values()], ['RETURN_STARTED', 'TRIP_COMPLETED']);
});

test('arrival cannot be recorded before explicit boarding', async () => {
  const db = {
    schoolTransportTrip: { findFirst: async () => ({ routeId: 'route', direction: 'OUTBOUND', startedAt: new Date(0) }) },
    schoolTransportAssignment: { findFirst: async () => ({ routeId: 'route' }) },
    schoolTransportBoardingRecord: { findUnique: async () => null },
  };
  const attendance = new SchoolTransportAttendanceService(db as unknown as PrismaService);
  await assert.rejects(attendance.recordEvent('school', 'trip', 'assignment', 'REACHED_SCHOOL', new Date(60000)));
});
