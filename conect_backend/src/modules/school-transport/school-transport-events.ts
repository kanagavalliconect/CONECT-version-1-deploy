import { Prisma, SchoolTransportNotificationKind } from '@prisma/client';

/** Stores one notification event per trip, kind and optional assignment. */
export function queueTransportEvent(
  tx: Prisma.TransactionClient, tripId: string, kind: SchoolTransportNotificationKind, assignmentId?: string,
) {
  const dedupeKey = JSON.stringify([tripId, kind, assignmentId ?? null]);
  return tx.schoolTransportNotificationEvent.upsert({
    where: { dedupeKey },
    create: { dedupeKey, tripId, kind, assignmentId },
    update: {},
  });
}
