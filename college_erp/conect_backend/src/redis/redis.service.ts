import {
  Injectable,
  OnModuleDestroy,
  OnModuleInit,
  Logger,
} from '@nestjs/common';
import { createClient, RedisClientType } from 'redis';

@Injectable()
export class RedisService implements OnModuleInit, OnModuleDestroy {
  private readonly logger = new Logger(RedisService.name);
  private client: RedisClientType;
  private isConnected = false;

  async onModuleInit() {
    try {
      this.client = createClient({
        socket: {
          host: process.env.REDIS_HOST ?? 'localhost',
          port: Number(process.env.REDIS_PORT ?? 6379),
        },
        password: process.env.REDIS_PASSWORD || undefined,
      });
      this.client.on('error', (e) => this.logger.warn(`Redis: ${e.message}`));
      this.client.on('connect', () => {
        this.isConnected = true;
        this.logger.log('Redis connected');
      });
      this.client.connect().catch(() => {
        this.isConnected = false;
        this.logger.warn('Redis not available — running without cache');
      });
    } catch {
      this.isConnected = false;
      this.logger.warn('Redis not available — running without cache');
    }
  }

  async onModuleDestroy() {
    if (this.isConnected) await this.client?.quit();
  }

  async get(key: string): Promise<string | null> {
    if (!this.isConnected) return null;
    return this.client.get(key);
  }

  async set(key: string, value: string, ttlSeconds?: number): Promise<void> {
    if (!this.isConnected) return;
    if (ttlSeconds) {
      await this.client.set(key, value, { EX: ttlSeconds });
    } else {
      await this.client.set(key, value);
    }
  }

  async setNx(
    key: string,
    value: string,
    ttlSeconds: number,
  ): Promise<boolean> {
    if (!this.isConnected) return false;
    const res = await this.client.set(key, value, { EX: ttlSeconds, NX: true });
    return res === 'OK';
  }

  async del(key: string): Promise<void> {
    if (!this.isConnected) return;
    await this.client.del(key);
  }
}
