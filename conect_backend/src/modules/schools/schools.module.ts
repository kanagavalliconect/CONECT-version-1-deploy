import { Module } from '@nestjs/common';
import { SchoolsController } from './schools.controller';
import { SchoolsService } from './schools.service';
import { ModuleAccessGuard } from '../../common/guards/module-access.guard';

@Module({
  controllers: [SchoolsController],
  providers: [SchoolsService, ModuleAccessGuard],
  exports: [SchoolsService, ModuleAccessGuard],
})
export class SchoolsModule {}