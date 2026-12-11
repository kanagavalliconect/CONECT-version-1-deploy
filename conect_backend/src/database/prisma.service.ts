import { Injectable, OnModuleDestroy, OnModuleInit } from '@nestjs/common';
import { Prisma, PrismaClient } from '@prisma/client';
import { InstitutionContextService } from './institution-context.service';

@Injectable()
export class PrismaService
  extends PrismaClient
  implements OnModuleInit, OnModuleDestroy
{
  private readonly collegeClient?: PrismaClient;
  private readonly modelDelegates = new Set(
    Prisma.dmmf.datamodel.models.map(
      ({ name }) => name[0].toLowerCase() + name.slice(1),
    ),
  );

  constructor(private readonly institutionContext: InstitutionContextService) {
    const databaseUrl =
      process.env.SCHOOL_DATABASE_URL || process.env.DATABASE_URL;

    if (!databaseUrl) {
      throw new Error('SCHOOL_DATABASE_URL (or DATABASE_URL) is not configured');
    }

    // Pass the direct PostgreSQL URL explicitly so Prisma does not resolve
    // this client as an Accelerate/Data Proxy datasource.
    super({
      datasources: {
        db: { url: databaseUrl },
      },
    });

    const collegeDatabaseUrl = process.env.COLLEGE_DATABASE_URL;
    this.collegeClient = collegeDatabaseUrl
      ? new PrismaClient({
          datasources: { db: { url: collegeDatabaseUrl } },
        })
      : undefined;

    return new Proxy(this, {
      get: (target, property, receiver) => {
        const isDelegate =
          typeof property === 'string' && this.modelDelegates.has(property);
        const isDatabaseOperation =
          typeof property === 'string' &&
          property.startsWith('$') &&
          property !== '$connect' &&
          property !== '$disconnect';

        if (isDelegate || isDatabaseOperation) {
          const activeClient =
            property !== 'communityFollow' &&
                this.institutionContext.current() === 'COLLEGE'
              ? this.collegeClient ?? target
              : target;
          const value = Reflect.get(activeClient, property, activeClient);
          return typeof value === 'function' ? value.bind(activeClient) : value;
        }

        return Reflect.get(target, property, receiver);
      },
    });
  }

  async onModuleInit() {
    await super.$connect();
    if (this.collegeClient) {
      await this.collegeClient.$connect();
    }
  }

  async onModuleDestroy() {
    await super.$disconnect();
    if (this.collegeClient) {
      await this.collegeClient.$disconnect();
    }
  }

  async queryCollege<T = unknown>(query: string, ...values: unknown[]): Promise<T> {
    if (!this.collegeClient) {
      throw new Error('COLLEGE_DATABASE_URL is not configured');
    }
    return this.collegeClient.$queryRawUnsafe<T>(query, ...values);
  }

  async querySchool<T = unknown>(query: string, ...values: unknown[]): Promise<T> {
    return super.$queryRawUnsafe<T>(query, ...values);
  }

  async executeSchool(query: string, ...values: unknown[]): Promise<number> {
    return super.$executeRawUnsafe(query, ...values);
  }

  async executeCollege(query: string, ...values: unknown[]): Promise<number> {
    if (!this.collegeClient) {
      throw new Error('COLLEGE_DATABASE_URL is not configured');
    }
    return this.collegeClient.$executeRawUnsafe(query, ...values);
  }
}
