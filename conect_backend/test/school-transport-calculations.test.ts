import { strict as assert } from 'assert';
import { test } from 'node:test';
import { SchoolTransportService, TransportTripViewInput } from '../src/modules/school-transport/school-transport.service';
import { SchoolTransportReportsService } from '../src/modules/school-transport/school-transport-reports.service';
import { PrismaService } from '../src/database/prisma.service';
import { SchoolTransportTrackingService, AcceptedLocation } from '../src/modules/school-transport/school-transport-tracking.service';

const service = new SchoolTransportService();
const stops = [
  { id: 'a', name: 'First', sequence: 0, latitude: 0, longitude: 0 },
  { id: 'b', name: 'Second', sequence: 1, latitude: 0, longitude: 1 },
];
const trip: TransportTripViewInput = {
  id: 'trip', direction: 'OUTBOUND', status: 'IN_PROGRESS', scheduledAt: new Date(0),
  vehicle: { number: 'Bus 1' }, route: { name: 'Route 1', stops }, visits: [],
};

test('estimates progress and time from route distance', () => {
  const result = service.estimateJourney(stops, { latitude: 0, longitude: 0.5 }, 60)!;
  assert.ok(Math.abs(result.progress - 0.5) < 0.001);
  assert.ok(Math.abs(result.remainingDistanceKm - 55.6) < 0.2);
  assert.equal(result.etaMinutes, 56);
  assert.equal(service.estimateJourney([], stops[0]), null);
});

test('return trips reverse stop order and use recorded arrivals', () => {
  const view = service.buildTripView({ ...trip, direction: 'RETURN', visits: [{ stopId: 'b', arrivedAt: new Date(1000) }] });
  assert.deepEqual(view.stops.map(s => s.id), ['b', 'a']);
  assert.equal(view.nextStopId, 'a');
  assert.equal(view.stops[0].completed, true);
});

test('stale locations do not produce an ETA', () => {
  const view = service.buildTripView(trip, { latitude: 0, longitude: 0.5, updatedAt: new Date(0), speedKmh: 60 }, new Date(180000));
  assert.equal(view.locationFresh, false);
  assert.equal(view.estimate, null);
});

test('stop estimates use distance along the route and omit passed stops', () => {
  const routeStops = [
    { id: 'a', name: 'First', sequence: 0, latitude: 0, longitude: 0 },
    { id: 'b', name: 'Middle', sequence: 1, latitude: 0, longitude: 1 },
    { id: 'c', name: 'Last', sequence: 2, latitude: 0, longitude: 2 },
  ];
  const view = service.buildTripView({ ...trip, route: { name: 'Route', stops: routeStops } },
    { latitude: 0, longitude: 0.5, updatedAt: new Date(0), speedKmh: 60 }, new Date(1000));
  assert.equal(view.stops[0].etaMinutes, null);
  assert.equal(view.stops[1].etaMinutes, 56);
  assert.equal(view.stops[2].etaMinutes, 167);
  assert.ok(view.stops[1].distanceToStopKm! < view.stops[2].distanceToStopKm!);
});

test('trip summaries exclude invalid records', () => {
  assert.deepEqual(service.summarizeTrips([
    { startedAt: new Date(0), endedAt: new Date(60000), distanceKm: 2 },
    { startedAt: new Date(60000), endedAt: new Date(0), distanceKm: 3 },
  ]), { tripCount: 1, totalDistanceKm: 2, totalDurationMinutes: 1 });
});

test('reports group completed mileage and count explicit boarding events', () => {
  const reports = new SchoolTransportReportsService({} as PrismaService);
  const report = reports.summarize([
    { routeId: 'r', vehicleId: 'v', route: { name: 'North' }, vehicle: { number: 'Bus 1' },
      status: 'COMPLETED', startedAt: new Date(0), endedAt: new Date(120000), distanceKm: 4,
      boardingRecords: [{ event: 'BOARDED' }, { event: 'REACHED_SCHOOL' }] },
    { routeId: 'r', vehicleId: 'v', route: { name: 'North' }, vehicle: { number: 'Bus 1' },
      status: 'CANCELLED', startedAt: null, endedAt: null, distanceKm: null, boardingRecords: [] },
  ]);
  assert.deepEqual(report.totals, { trips: 2, completed: 1, cancelled: 1, distanceKm: 4, durationMinutes: 2, boarded: 1, reachedSchool: 1, droppedOff: 0 });
  assert.equal(report.routes[0].trips, 2);
  assert.equal(report.vehicles[0].distanceKm, 4);
});

test('tracking selects fresh preferred observations and respects fallback', () => {
  const tracking = new SchoolTransportTrackingService();
  const now = new Date(300000);
  const observations: AcceptedLocation[] = [
    { latitude: 10, longitude: 20, source: 'SOFTWARE', updatedAt: new Date(1000) },
    { latitude: 11, longitude: 21, source: 'HARDWARE', updatedAt: new Date(290000) },
  ];
  assert.equal(tracking.selectLocation(observations, 'SOFTWARE', true, now).source, 'HARDWARE');
  assert.equal(tracking.selectLocation(observations, 'SOFTWARE', false, now).state, 'STALE');
  assert.equal(tracking.selectLocation([], 'AUTO', true, now).state, 'UNAVAILABLE');
  assert.equal(tracking.selectLocation([{ ...observations[1], updatedAt: new Date(400000) }], 'AUTO', true, now).state, 'UNAVAILABLE');
});
