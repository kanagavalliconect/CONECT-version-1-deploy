import { BadRequestException, Injectable } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';

export interface TransportReportTrip {
  routeId: string;
  vehicleId: string;
  route: { name: string };
  vehicle: { number: string };
  status: 'SCHEDULED' | 'IN_PROGRESS' | 'COMPLETED' | 'CANCELLED';
  startedAt: Date | null;
  endedAt: Date | null;
  distanceKm: number | null;
  boardingRecords: Array<{ event: 'BOARDED' | 'REACHED_SCHOOL' | 'DROPPED_OFF' }>;
}

@Injectable()
export class SchoolTransportReportsService {
  constructor(private readonly db: PrismaService) {}

  async report(schoolId: string, from: Date, until: Date) {
    if (!Number.isFinite(from.getTime()) || !Number.isFinite(until.getTime()) || until <= from) {
      throw new BadRequestException('Enter a valid report period.');
    }
    const trips = await this.db.schoolTransportTrip.findMany({
      where: { route: { schoolId }, scheduledAt: { gte: from, lt: until } },
      select: {
        routeId: true, vehicleId: true, status: true, startedAt: true, endedAt: true, distanceKm: true,
        route: { select: { name: true } }, vehicle: { select: { number: true } },
        boardingRecords: { select: { event: true } },
      },
    });
    return this.summarize(trips);
  }

  summarize(trips: TransportReportTrip[]) {
    const totals = { trips: 0, completed: 0, cancelled: 0, distanceKm: 0, durationMinutes: 0, boarded: 0, reachedSchool: 0, droppedOff: 0 };
    const routes = new Map<string, { id: string; name: string; trips: number; distanceKm: number }>();
    const vehicles = new Map<string, { id: string; number: string; trips: number; distanceKm: number }>();
    for (const trip of trips) {
      totals.trips++;
      if (trip.status === 'CANCELLED') totals.cancelled++;
      if (trip.status === 'COMPLETED') totals.completed++;
      const distance = trip.status === 'COMPLETED' && trip.distanceKm != null && Number.isFinite(trip.distanceKm) && trip.distanceKm >= 0 ? trip.distanceKm : 0;
      totals.distanceKm += distance;
      if (trip.status === 'COMPLETED' && trip.startedAt && trip.endedAt) {
        const duration = (trip.endedAt.getTime() - trip.startedAt.getTime()) / 60000;
        if (Number.isFinite(duration) && duration >= 0) totals.durationMinutes += duration;
      }
      for (const record of trip.boardingRecords) {
        if (record.event === 'BOARDED') totals.boarded++;
        if (record.event === 'REACHED_SCHOOL') totals.reachedSchool++;
        if (record.event === 'DROPPED_OFF') totals.droppedOff++;
      }
      const route = routes.get(trip.routeId) ?? { id: trip.routeId, name: trip.route.name, trips: 0, distanceKm: 0 };
      route.trips++; route.distanceKm += distance; routes.set(route.id, route);
      const vehicle = vehicles.get(trip.vehicleId) ?? { id: trip.vehicleId, number: trip.vehicle.number, trips: 0, distanceKm: 0 };
      vehicle.trips++; vehicle.distanceKm += distance; vehicles.set(vehicle.id, vehicle);
    }
    return { totals, routes: [...routes.values()], vehicles: [...vehicles.values()] };
  }
}
