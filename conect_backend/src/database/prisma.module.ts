
import { Global, Module } from '@nestjs/common';
import { InstitutionContextService } from './institution-context.service';
import { PrismaService } from './prisma.service';

@Global()
@Module({
  providers: [InstitutionContextService, PrismaService],
  exports: [InstitutionContextService, PrismaService],
})
export class PrismaModule {}
