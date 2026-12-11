import { Injectable } from '@nestjs/common';
import { AsyncLocalStorage } from 'async_hooks';

export type InstitutionDatabase = 'SCHOOL' | 'COLLEGE';

@Injectable()
export class InstitutionContextService {
  private readonly storage = new AsyncLocalStorage<InstitutionDatabase>();

  current(): InstitutionDatabase {
    return this.storage.getStore() ?? 'SCHOOL';
  }

  run<T>(institution: InstitutionDatabase, work: () => T): T {
    return this.storage.run(institution, work);
  }
}
