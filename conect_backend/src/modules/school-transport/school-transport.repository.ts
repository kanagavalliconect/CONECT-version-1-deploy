import { BadRequestException, Injectable, NotFoundException } from '@nestjs/common';
import { Prisma, SchoolTransportDirection } from '@prisma/client';
import { PrismaService } from '../../database/prisma.service';
import { SchoolTransportService, TransportPoint } from './school-transport.service';
import { AcceptedLocation, SchoolTransportTrackingService, TrackingPreference } from './school-transport-tracking.service';
import { SchoolTransportLocationRepository } from './school-transport-location.repository';
import { queueTransportEvent } from './school-transport-events';

export interface PlannedStop extends TransportPoint {
  name: string;
}

function validPoint(p: TransportPoint) {
  return Number.isFinite(p.latitude) && Math.abs(p.latitude) <= 90 &&
    Number.isFinite(p.longitude) && Math.abs(p.longitude) <= 180;
}

@Injectable()
export class SchoolTransportRepository {
  constructor(
    private readonly db: PrismaService,
    private readonly calculations: SchoolTransportService,
    private readonly tracking: SchoolTransportTrackingService,
    private readonly locations: SchoolTransportLocationRepository,
  ) {}

  private async requireSchool(schoolId: string) {
    const school = await this.db.school.findFirst({ where: { id: schoolId, institutionType: 'SCHOOL' }, select: { id: true } });
    if (!school) throw new NotFoundException('School not found.');
  }

  async createRoute(schoolId: string, name: string, stops: PlannedStop[], points: TransportPoint[] = []) {
    if (!name.trim() || stops.length < 2 || stops.some(s => !s.name.trim() || !validPoint(s)) || points.some(p => !validPoint(p))) {
      throw new BadRequestException('A route needs a name and at least two valid stops.');
    }
    await this.requireSchool(schoolId);
    return this.db.schoolTransportRoute.create({
      data: {
        schoolId, name: name.trim(),
        ...(points.length ? { routePoints: points.map(p => ({ latitude: p.latitude, longitude: p.longitude })) as Prisma.InputJsonValue } : {}),
        stops: { create: stops.map((s, sequence) => ({ name: s.name.trim(), latitude: s.latitude, longitude: s.longitude, sequence })) },
      },
      include: { stops: { orderBy: { sequence: 'asc' } } },
    });
  }

  listRoutes(schoolId: string) {
    return this.db.schoolTransportRoute.findMany({
      where: { schoolId }, include: { stops: { orderBy: { sequence: 'asc' } } }, orderBy: { name: 'asc' },
    });
  }

  async updateRoute(schoolId: string, routeId: string, name: string, active: boolean, points?: TransportPoint[]) {
    if (!name.trim() || (points && points.some(p => !validPoint(p)))) throw new BadRequestException('Invalid route details.');
    const result = await this.db.schoolTransportRoute.updateMany({
      where: { id: routeId, schoolId }, data: {
        name: name.trim(), active,
        ...(points ? { routePoints: points.map(p => ({ latitude: p.latitude, longitude: p.longitude })) } : {}),
      },
    });
    if (!result.count) throw new NotFoundException('Route not found.');
    return { updated: true };
  }

  async updateStop(schoolId: string, routeId: string, stopId: string, stop: PlannedStop) {
    if (!stop.name.trim() || !validPoint(stop)) throw new BadRequestException('Invalid stop details.');
    const result = await this.db.schoolTransportStop.updateMany({
      where: { id: stopId, routeId, route: { schoolId } },
      data: { name: stop.name.trim(), latitude: stop.latitude, longitude: stop.longitude },
    });
    if (!result.count) throw new NotFoundException('Stop not found.');
    return { updated: true };
  }

  async createVehicle(schoolId: string, number: string, capacity: number) {
    if (!number.trim() || !Number.isInteger(capacity) || capacity < 1) {
      throw new BadRequestException('A vehicle needs a number and positive capacity.');
    }
    await this.requireSchool(schoolId);
    return this.db.schoolTransportVehicle.create({ data: { schoolId, number: number.trim(), capacity } });
  }

  listVehicles(schoolId: string) {
    return this.db.schoolTransportVehicle.findMany({ where: { schoolId }, orderBy: { number: 'asc' } });
  }

  async updateVehicle(schoolId: string, vehicleId: string, number: string, capacity: number, active: boolean) {
    if (!number.trim() || !Number.isInteger(capacity) || capacity < 1) throw new BadRequestException('Invalid vehicle details.');
    const result = await this.db.schoolTransportVehicle.updateMany({
      where: { id: vehicleId, schoolId }, data: { number: number.trim(), capacity, active },
    });
    if (!result.count) throw new NotFoundException('Vehicle not found.');
    return { updated: true };
  }

  async scheduleTrip(schoolId: string, routeId: string, vehicleId: string, scheduledAt: Date, direction: SchoolTransportDirection = 'OUTBOUND') {
    if (!Number.isFinite(scheduledAt.getTime())) throw new BadRequestException('Invalid schedule time.');
    const [route, vehicle] = await Promise.all([
      this.db.schoolTransportRoute.findFirst({ where: { id: routeId, schoolId, active: true } }),
      this.db.schoolTransportVehicle.findFirst({ where: { id: vehicleId, schoolId, active: true } }),
    ]);
    if (!route || !vehicle) throw new NotFoundException('Route or vehicle not found.');
    return this.db.schoolTransportTrip.create({ data: { routeId, vehicleId, scheduledAt, direction } });
  }

  listTrips(schoolId: string, from: Date, until: Date) {
    if (!Number.isFinite(from.getTime()) || !Number.isFinite(until.getTime()) || until <= from) {
      throw new BadRequestException('Invalid trip date range.');
    }
    return this.db.schoolTransportTrip.findMany({
      where: { route: { schoolId }, scheduledAt: { gte: from, lt: until } },
      include: { route: true, vehicle: true, visits: { orderBy: { arrivedAt: 'asc' } } }, orderBy: { scheduledAt: 'asc' },
    });
  }

  async getTripView(schoolId: string, tripId: string, observations?: AcceptedLocation[], preference: TrackingPreference = 'AUTO', allowFallback = true) {
    const trip = await this.db.schoolTransportTrip.findFirst({
      where: { id: tripId, route: { schoolId } },
      include: {
        route: { include: { stops: true } },
        vehicle: { include: { crew: { include: { staffProfile: { select: { user: { select: { name: true } } } } } } } },
        visits: true,
      },
    });
    if (!trip) throw new NotFoundException('Trip not found.');
    const selection = this.tracking.selectLocation(observations ?? await this.locations.latest(schoolId, tripId), preference, allowFallback);
    return {
      ...this.calculations.buildTripView(trip, selection.location ?? undefined),
      source: selection.source,
      trackingState: selection.state,
      batteryPercent: selection.location?.batteryPercent ?? null,
      signal: selection.location?.signal ?? null,
      network: selection.location?.network ?? null,
    };
  }

  async startTrip(schoolId: string, tripId: string, startedAt: Date) {
    if (!Number.isFinite(startedAt.getTime())) throw new BadRequestException('Invalid start time.');
    return this.db.$transaction(async tx => {
      const trip = await tx.schoolTransportTrip.findFirst({
        where: { id: tripId, route: { schoolId }, status: 'SCHEDULED' }, select: { direction: true },
      });
      if (!trip) throw new NotFoundException('Scheduled trip not found.');
      const result = await tx.schoolTransportTrip.updateMany({
        where: { id: tripId, status: 'SCHEDULED' }, data: { status: 'IN_PROGRESS', startedAt },
      });
      if (!result.count) throw new NotFoundException('Scheduled trip not found.');
      await queueTransportEvent(tx, tripId, trip.direction === 'RETURN' ? 'RETURN_STARTED' : 'TRIP_STARTED');
      return { started: true };
    });
  }

  async confirmStopArrival(schoolId: string, tripId: string, stopId: string, arrivedAt: Date) {
    if (!Number.isFinite(arrivedAt.getTime())) throw new BadRequestException('Invalid arrival time.');
    const trip = await this.db.schoolTransportTrip.findFirst({
      where: { id: tripId, route: { schoolId }, status: 'IN_PROGRESS' },
      select: { routeId: true, startedAt: true },
    });
    if (!trip?.startedAt) throw new NotFoundException('Active trip not found.');
    if (arrivedAt < trip.startedAt) throw new BadRequestException('Arrival precedes trip start.');
    const stop = await this.db.schoolTransportStop.findFirst({ where: { id: stopId, routeId: trip.routeId } });
    if (!stop) throw new NotFoundException('Stop not found on this route.');
    return this.db.schoolTransportStopVisit.upsert({
      where: { tripId_stopId: { tripId, stopId } },
      create: { tripId, stopId, arrivedAt }, update: {},
    });
  }

  async completeTrip(schoolId: string, tripId: string, endedAt: Date, distanceKm: number) {
    if (!Number.isFinite(endedAt.getTime()) || !Number.isFinite(distanceKm) || distanceKm < 0) {
      throw new BadRequestException('Invalid trip times or distance.');
    }
    return this.db.$transaction(async tx => {
      const result = await tx.schoolTransportTrip.updateMany({
        where: { id: tripId, route: { schoolId }, status: 'IN_PROGRESS', startedAt: { lte: endedAt } },
        data: { endedAt, distanceKm, status: 'COMPLETED' },
      });
      if (!result.count) throw new NotFoundException('Open trip not found.');
      await queueTransportEvent(tx, tripId, 'TRIP_COMPLETED');
      return { completed: true };
    });
  }

  async cancelScheduledTrip(schoolId: string, tripId: string) {
    const result = await this.db.schoolTransportTrip.updateMany({
      where: { id: tripId, route: { schoolId }, status: 'SCHEDULED' },
      data: { status: 'CANCELLED' },
    });
    if (!result.count) throw new NotFoundException('Scheduled trip not found.');
    return { cancelled: true };
  }
}
