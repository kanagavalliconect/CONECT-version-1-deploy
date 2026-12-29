import { Injectable } from '@nestjs/common';

export interface TransportPoint {
  latitude: number;
  longitude: number;
}

export interface CompletedTransportTrip {
  startedAt: Date;
  endedAt: Date;
  distanceKm: number;
}

export interface JourneyEstimate {
  routeDistanceKm: number;
  remainingDistanceKm: number;
  progress: number;
  etaMinutes: number | null;
}

export interface TransportTripViewInput {
  id: string;
  direction: 'OUTBOUND' | 'RETURN';
  status: 'SCHEDULED' | 'IN_PROGRESS' | 'COMPLETED' | 'CANCELLED';
  scheduledAt: Date;
  vehicle: { number: string; crew?: Array<{ role: 'DRIVER' | 'ATTENDANT'; staffProfile: { user: { name: string } } }> };
  route: { name: string; routePoints?: unknown; stops: Array<TransportPoint & { id: string; name: string; sequence: number }> };
  visits: Array<{ stopId: string; arrivedAt: Date }>;
}

export interface TransportPosition extends TransportPoint {
  updatedAt: Date;
  speedKmh?: number;
}

const EARTH_RADIUS_KM = 6371.0088;
const radians = (degrees: number) => degrees * Math.PI / 180;
const validPoint = (point: TransportPoint) =>
  Number.isFinite(point.latitude) && Math.abs(point.latitude) <= 90 &&
  Number.isFinite(point.longitude) && Math.abs(point.longitude) <= 180;

function longitudeDelta(from: number, to: number): number {
  return ((to - from + 540) % 360) - 180;
}

export function transportDistanceKm(a: TransportPoint, b: TransportPoint): number {
  const dLat = radians(b.latitude - a.latitude);
  const dLon = radians(longitudeDelta(a.longitude, b.longitude));
  const h = Math.sin(dLat / 2) ** 2 + Math.cos(radians(a.latitude)) *
    Math.cos(radians(b.latitude)) * Math.sin(dLon / 2) ** 2;
  return 2 * EARTH_RADIUS_KM * Math.asin(Math.sqrt(Math.min(1, h)));
}

@Injectable()
export class SchoolTransportService {
  /** Builds a display view from recorded arrivals and an optional real position. */
  buildTripView(trip: TransportTripViewInput, position?: TransportPosition, now = new Date()) {
    const stops = [...trip.route.stops].sort((a, b) => a.sequence - b.sequence);
    if (trip.direction === 'RETURN') stops.reverse();
    const arrivals = new Map(trip.visits.map(v => [v.stopId, v.arrivedAt]));
    const age = position ? now.getTime() - position.updatedAt.getTime() : Infinity;
    const fresh = !!position && validPoint(position) && age >= 0 && age <= 120000;
    const geometry: TransportPoint[] = Array.isArray(trip.route.routePoints) &&
      trip.route.routePoints.length >= 2 && trip.route.routePoints.every(p => p && validPoint(p))
      ? [...trip.route.routePoints] : [...trip.route.stops].sort((a, b) => a.sequence - b.sequence);
    if (trip.direction === 'RETURN') geometry.reverse();
    const estimate = fresh && position && trip.status === 'IN_PROGRESS'
      ? this.estimateJourney(geometry, position, position.speedKmh) : null;
    const orderedStops = stops.map(s => {
      const completed = arrivals.has(s.id);
      const stopProjection = estimate && !completed ? this.estimateJourney(geometry, s) : null;
      const aheadKm = estimate && stopProjection
        ? (stopProjection.progress - estimate.progress) * estimate.routeDistanceKm : null;
      const distanceToStopKm = aheadKm != null && aheadKm >= 0 ? aheadKm : null;
      const speed = position?.speedKmh;
      const etaMinutes = distanceToStopKm != null && speed != null && Number.isFinite(speed) && speed > 0
        ? Math.ceil(distanceToStopKm / speed * 60) : null;
      return { ...s, completed, arrivedAt: arrivals.get(s.id) ?? null, distanceToStopKm, etaMinutes };
    });
    return {
      id: trip.id, busNumber: trip.vehicle.number, routeName: trip.route.name,
      driverName: trip.vehicle.crew?.find(c => c.role === 'DRIVER')?.staffProfile.user.name ?? null,
      attendantName: trip.vehicle.crew?.find(c => c.role === 'ATTENDANT')?.staffProfile.user.name ?? null,
      direction: trip.direction, status: trip.status, scheduledAt: trip.scheduledAt,
      stops: orderedStops, routePoints: geometry.map(p => ({ latitude: p.latitude, longitude: p.longitude })),
      nextStopId: orderedStops.find(s => !s.completed)?.id ?? null,
      position: position && validPoint(position) ? position : null,
      locationFresh: fresh, estimate,
    };
  }

  /** Estimates progress along the nearest route segment. Speed is in km/h. */
  estimateJourney(
    route: TransportPoint[], position: TransportPoint, speedKmh?: number,
  ): JourneyEstimate | null {
    if (route.length < 2 || !route.every(validPoint) || !validPoint(position)) return null;
    let total = 0;
    let along = 0;
    let nearest = Infinity;
    for (let i = 1; i < route.length; i++) {
      const a = route[i - 1];
      const b = route[i];
      const length = transportDistanceKm(a, b);
      // Project locally onto each segment to estimate its closest point.
      const scale = Math.cos(radians((a.latitude + b.latitude) / 2));
      const bx = longitudeDelta(a.longitude, b.longitude) * scale;
      const by = b.latitude - a.latitude;
      const px = longitudeDelta(a.longitude, position.longitude) * scale;
      const py = position.latitude - a.latitude;
      const denominator = bx * bx + by * by;
      const fraction = denominator === 0 ? 0 : Math.max(0, Math.min(1, (px * bx + py * by) / denominator));
      const separation = (px - fraction * bx) ** 2 + (py - fraction * by) ** 2;
      if (separation < nearest) {
        nearest = separation;
        along = total + fraction * length;
      }
      total += length;
    }
    if (total <= 0) return null;
    const remaining = Math.max(0, total - along);
    return {
      routeDistanceKm: total,
      remainingDistanceKm: remaining,
      progress: Math.max(0, Math.min(1, along / total)),
      etaMinutes: speedKmh != null && Number.isFinite(speedKmh) && speedKmh > 0
        ? Math.ceil(remaining / speedKmh * 60) : null,
    };
  }

  /** Summarizes completed trips supplied by the caller. */
  summarizeTrips(trips: CompletedTransportTrip[]) {
    let tripCount = 0;
    let totalDistanceKm = 0;
    let totalDurationMinutes = 0;
    for (const trip of trips) {
      const duration = trip.endedAt.getTime() - trip.startedAt.getTime();
      if (!Number.isFinite(duration) || duration < 0 || !Number.isFinite(trip.distanceKm) || trip.distanceKm < 0) continue;
      tripCount++;
      totalDistanceKm += trip.distanceKm;
      totalDurationMinutes += duration / 60000;
    }
    return { tripCount, totalDistanceKm, totalDurationMinutes };
  }
}
