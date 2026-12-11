import { Module } from '@nestjs/common';

import { DisciplineController } from './discipline.controller';
import { DisciplineService } from './discipline.service';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { DisciplineUploadController } from './discipline-upload.controller';

@Module({
  controllers: [DisciplineController,DisciplineUploadController,],
  providers: [
    DisciplineService,
    JwtAuthGuard,
    RolesGuard,
  ],
  exports: [DisciplineService],
})
export class DisciplineModule {}