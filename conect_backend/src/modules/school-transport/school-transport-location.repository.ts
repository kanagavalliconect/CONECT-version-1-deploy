import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { AcceptedLocation } from './school-transport-tracking.service';
import { transportDistanceKm } from './school-transport.service';
import { queueTransportEvent } from './school-transport-events';

@Injectable()
export class SchoolTransportLocationRepository {
  constructor(private readonly db: PrismaService) {}

  /** Persists an observation supplied by an upstream tracking integration. */
  async storeAcceptedLocation(schoolId: string, tripId: string, location: AcceptedLocation) {
    if (!Number.isFinite(location.latitude) || Math.abs(location.latitude) > 90 ||
      !Number.isFinite(location.longitude) || Math.abs(location.longitude) > 180 ||
      !Number.isFinite(location.updatedAt.getTime())) throw new BadRequestException('Invalid location observation.');
    const trip = await this.db.schoolTransportTrip.findFirst({
      where: { id: tripId, route: { schoolId }, status: 'IN_PROGRESS' }, select: { id: true, routeId: true, direction: true },
    });
    if (!trip) throw new NotFoundException('Active trip not found.');
    return this.db.$transaction(async tx => {
      const record = await tx.schoolTransportLocation.create({ data: {
        tripId, source: location.source, latitude: location.latitude, longitude: location.longitude,
        recordedAt: location.updatedAt, speedKmh: location.speedKmh,
        heading: location.heading, accuracyMeters: location.accuracyMeters,
        batteryPercent: location.batteryPercent, signal: location.signal, network: location.network,
      } });
      const age = Date.now() - location.updatedAt.getTime();
      if (age >= 0 && age <= 120000) {
        const assignments = await tx.schoolTransportAssignment.findMany({
          where: { routeId: trip.routeId },
          select: {
            id: true, pickupStop: { select: { latitude: true, longitude: true } },
            dropStop: { select: { latitude: true, longitude: true } },
            records: { where: { tripId }, select: { event: true } },
          },
        });
        for (const assignment of assignments) {
          const finished = assignment.records.some(r => r.event === (trip.direction === 'OUTBOUND' ? 'BOARDED' : 'DROPPED_OFF'));
          const stop = trip.direction === 'OUTBOUND' ? assignment.pickupStop : assignment.dropStop;
          if (!finished && transportDistanceKm(location, stop) <= 0.5) {
            await queueTransportEvent(tx, tripId, 'APPROACHING_STOP', assignment.id);
          }
        }
      }
      return record;
    });
  }

  async latest(schoolId: string, tripId: string): Promise<AcceptedLocation[]> {
    const rows = await Promise.all((['SOFTWARE', 'HARDWARE'] as const).map(source =>
      this.db.schoolTransportLocation.findFirst({
        where: { tripId, source, trip: { route: { schoolId } } },
        orderBy: [{ recordedAt: 'desc' }, { id: 'desc' }],
      }),
    ));
    return rows.flatMap(row => row ? [{
      source: row.source, latitude: row.latitude, longitude: row.longitude, updatedAt: row.recordedAt,
      speedKmh: row.speedKmh ?? undefined, batteryPercent: row.batteryPercent ?? undefined,
      heading: row.heading ?? undefined, accuracyMeters: row.accuracyMeters ?? undefined,
      signal: row.signal ?? undefined, network: row.network ?? undefined,
    }] : []);
  }

  history(schoolId: string, tripId: string, from: Date, until: Date) {
    if (!Number.isFinite(from.getTime()) || !Number.isFinite(until.getTime()) || until <= from) {
      throw new BadRequestException('Invalid location history period.');
    }
    return this.db.schoolTransportLocation.findMany({
      where: { tripId, trip: { route: { schoolId } }, recordedAt: { gte: from, lt: until } },
      orderBy: [{ recordedAt: 'desc' }, { id: 'desc' }], take: 1000,
    });
  }
}
