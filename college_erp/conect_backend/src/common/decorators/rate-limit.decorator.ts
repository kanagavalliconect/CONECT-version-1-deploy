import { SetMetadata } from '@nestjs/common';

export const RATE_LIMIT_KEY = 'rate_limit';

export interface RateLimitOptions {
  /** Max requests allowed within the window. */
  points: number;
  /** Window length in milliseconds. */
  durationMs: number;
}

/**
 * Per-route rate limit. Usage: `@RateLimit(30, 60_000)` → 30 requests / minute.
 * Enforced by RateLimitGuard (in-memory sliding window, keyed by user + route).
 */
export const RateLimit = (points: number, durationMs: number) =>
  SetMetadata(RATE_LIMIT_KEY, { points, durationMs } satisfies RateLimitOptions);