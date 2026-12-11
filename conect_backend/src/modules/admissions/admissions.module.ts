import { Module } from '@nestjs/common';
import { AdmissionsController } from './admissions.controller';
import { AdmissionsService } from './admissions.service';
import { AdminOnlyGuard } from './admin-only.guard';

@Module({
  controllers: [AdmissionsController],
  providers: [AdmissionsService, AdminOnlyGuard, ],
})
export class AdmissionsModule {}