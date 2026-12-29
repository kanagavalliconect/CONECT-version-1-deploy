import { Injectable } from '@nestjs/common';
import { TransportPosition } from './school-transport.service';

export type TrackingSource = 'SOFTWARE' | 'HARDWARE';
export type TrackingPreference = TrackingSource | 'AUTO';

/** Location data already accepted by the upstream tracking integration. */
export interface AcceptedLocation extends TransportPosition {
  source: TrackingSource;
  heading?: number;
  accuracyMeters?: number;
  batteryPercent?: number;
  signal?: string;
  network?: string;
}

export interface TrackingSelection {
  location: AcceptedLocation | null;
  state: 'LIVE' | 'STALE' | 'UNAVAILABLE';
  source: TrackingSource | null;
}

@Injectable()
export class SchoolTransportTrackingService {
  /** Chooses among accepted observations. This does not collect device data. */
  selectLocation(
    observations: AcceptedLocation[], preference: TrackingPreference = 'AUTO',
    allowFallback = true, now = new Date(), maxAgeMs = 120000,
  ): TrackingSelection {
    const usable = observations.filter(o =>
      Number.isFinite(o.latitude) && Math.abs(o.latitude) <= 90 &&
      Number.isFinite(o.longitude) && Math.abs(o.longitude) <= 180 &&
      Number.isFinite(o.updatedAt.getTime()) && o.updatedAt.getTime() <= now.getTime(),
    ).sort((a, b) => b.updatedAt.getTime() - a.updatedAt.getTime());
    const preferred = preference === 'AUTO' ? usable : usable.filter(o => o.source === preference);
    const fresh = (o: AcceptedLocation) => now.getTime() - o.updatedAt.getTime() <= maxAgeMs;
    const selected = preferred.find(fresh) ?? (allowFallback ? usable.find(fresh) : undefined);
    if (selected) return { location: selected, state: 'LIVE', source: selected.source };
    const last = preferred[0] ?? (allowFallback ? usable[0] : undefined);
    return last
      ? { location: last, state: 'STALE', source: last.source }
      : { location: null, state: 'UNAVAILABLE', source: null };
  }
}
