import {
  CanActivate,
  ExecutionContext,
  HttpException,
  HttpStatus,
  Injectable,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import {
  RATE_LIMIT_KEY,
  RateLimitOptions,
} from '../decorators/rate-limit.decorator';

interface Bucket {
  count: number;
  reset: number;
}

/**
 * Lightweight in-memory rate limiter (no external dependency).
 * Keyed by authenticated user id (falls back to IP) + handler. Default
 * 60 requests / 60s when a route has no `@RateLimit` metadata.
 */
@Injectable()
export class RateLimitGuard implements CanActivate {
  private readonly store = new Map<string, Bucket>();

  constructor(private readonly reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const opts = this.reflector.getAllAndOverride<RateLimitOptions | undefined>(
      RATE_LIMIT_KEY,
      [context.getHandler(), context.getClass()],
    );
    const points = opts?.points ?? 60;
    const durationMs = opts?.durationMs ?? 60_000;

    const req = context.switchToHttp().getRequest();
    const identity = req.user?.id ?? req.ip ?? 'anon';
    const route = `${context.getClass().name}.${context.getHandler().name}`;
    const key = `${identity}:${route}`;

    const now = Date.now();
    let bucket = this.store.get(key);
    if (!bucket || bucket.reset <= now) {
      bucket = { count: 0, reset: now + durationMs };
      this.store.set(key, bucket);
    }
    bucket.count += 1;

    // Opportunistic cleanup to keep the map bounded.
    if (this.store.size > 5000) {
      for (const [k, v] of this.store) {
        if (v.reset <= now) this.store.delete(k);
      }
    }

    if (bucket.count > points) {
      throw new HttpException(
        'Too many requests. Please slow down.',
        HttpStatus.TOO_MANY_REQUESTS,
      );
    }
    return true;
  }
}