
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

  private client: RedisClientType | undefined;
  private isConnected = false;

  async onModuleInit(): Promise<void> {
    try {
      const redisUrl = process.env.REDIS_URL?.trim();
      const redisHost = process.env.REDIS_HOST?.trim() || 'localhost';
      const redisPort = Number(process.env.REDIS_PORT || 6379);
      const redisPassword = process.env.REDIS_PASSWORD?.trim();

      if (!redisUrl && (!redisHost || !Number.isInteger(redisPort) || redisPort < 1 || redisPort > 65535)) {
        this.logger.warn('Invalid Redis configuration. Running without cache.');
        return;
      }

      this.client = redisUrl
        ? createClient({
            url: redisUrl,
            socket: {
              reconnectStrategy: (retries) => {
                if (retries > 5) {
                  this.logger.warn('Redis reconnect limit reached.');
                  return new Error('Redis reconnect limit reached');
                }
                return Math.min(retries * 500, 3000);
              },
            },
          })
        : createClient({
            socket: {
              host: redisHost,
              port: redisPort,
              reconnectStrategy: (retries) => {
                if (retries > 5) {
                  this.logger.warn('Redis reconnect limit reached.');
                  return new Error('Redis reconnect limit reached');
                }
                return Math.min(retries * 500, 3000);
              },
            },
            password: redisPassword || undefined,
          });

      this.client.on('error', (error) => {
        this.isConnected = false;
        this.logger.warn(`Redis connection error: ${error.message}`);
      });

      this.client.on('connect', () => {
        this.logger.log('Redis connection established');
      });

      this.client.on('ready', () => {
        this.isConnected = true;
        this.logger.log('Redis connected and ready');
      });

      this.client.on('end', () => {
        this.isConnected = false;
        this.logger.warn('Redis connection closed');
      });

      await this.client.connect();

    } catch (error) {
      this.isConnected = false;

      this.logger.warn(
        `Redis unavailable - running without cache: ${
          error instanceof Error ? error.message : 'Unknown error'
        }`,
      );
    }
  }

  async onModuleDestroy(): Promise<void> {
    this.isConnected = false;

    if (this.client?.isOpen) {
      try {
        await this.client.quit();
        this.logger.log('Redis connection closed gracefully');
      } catch (error) {
        this.logger.warn(
          `Redis shutdown warning: ${
            error instanceof Error ? error.message : 'Unknown error'
          }`,
        );
      }
    }
  }

  async get(key: string): Promise<string | null> {
    if (!this.isConnected || !this.client) {
      return null;
    }

    return this.client.get(key);
  }

  async set(
    key: string,
    value: string,
    ttlSeconds?: number,
  ): Promise<void> {
    if (!this.isConnected || !this.client) {
      return;
    }

    if (ttlSeconds && ttlSeconds > 0) {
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
    if (!this.isConnected || !this.client) {
      return false;
    }

    if (ttlSeconds <= 0) {
      return false;
    }

    const result = await this.client.set(key, value, {
      EX: ttlSeconds,
      NX: true,
    });

    return result === 'OK';
  }

  async del(key: string): Promise<void> {
    if (!this.isConnected || !this.client) {
      return;
    }

    await this.client.del(key);
  }
}
