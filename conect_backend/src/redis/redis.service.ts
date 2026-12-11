import { Injectable, OnModuleDestroy, OnModuleInit, Logger } from '@nestjs/common';
import { createClient, RedisClientType } from 'redis';

@Injectable()
export class RedisService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(RedisService.name);
  private client: RedisClientType;

  async onModuleInit() {
    const host = process.env.REDIS_HOST ?? 'localhost';
    const port = Number(process.env.REDIS_PORT ?? 6379);
    const url = process.env.REDIS_URL ?? `redis://${host}:${port}`;

    // Docker Compose supplies REDIS_URL=redis://redis:6379. Prefer it so the
    // backend container connects to the Redis service instead of its own
    // localhost. REDIS_HOST/REDIS_PORT remain supported for local runs.
    this.logger.log(`Connecting to Redis at ${new URL(url).host}`);

    this.client = createClient({
      url,
      ...(process.env.REDIS_PASSWORD
        ? { password: process.env.REDIS_PASSWORD }
        : {}),
      socket: {
        connectTimeout: 10000,      // 10s — WSL NAT handshake can be slow
        reconnectStrategy: (retries) => {
          // Retry forever with capped backoff (max 3s between attempts)
          const delay = Math.min(200 * 2 ** retries, 3000);
          if (retries === 0 || retries % 10 === 0) {
            this.logger.warn(
              `Redis unavailable; retry ${retries + 1} in ${delay}ms`,
            );
          }
          return delay;
        },
      },
    });

    this.client.on('error', (e) => this.logger.error(`Redis: ${e.message}`));
    this.client.on('connect', () => this.logger.log('Redis: connected'));
    this.client.on('ready', () => this.logger.log('Redis: ready'));
    this.client.on('reconnecting', () => this.logger.warn('Redis: reconnecting'));

    try {
      await this.client.connect();
    } catch (err) {
      // Don't crash the whole Nest app if Redis is temporarily down;
      // the reconnectStrategy above will keep trying.
      this.logger.error(`Redis initial connect failed: ${(err as Error).message}`);
    }
  }

  async onModuleDestroy() {
    await this.client?.quit();
  }

  async get(key: string): Promise<string | null> {
    return this.client.get(key);
  }

  async set(key: string, value: string, ttlSeconds?: number): Promise<void> {
    if (ttlSeconds) {
      await this.client.set(key, value, { EX: ttlSeconds });
    } else {
      await this.client.set(key, value);
    }
  }

  async setNx(key: string, value: string, ttlSeconds: number): Promise<boolean> {
    const res = await this.client.set(key, value, { EX: ttlSeconds, NX: true });
    return res === 'OK';
  }

  async del(key: string): Promise<void> {
    await this.client.del(key);
  }
}
