import { Module } from '@nestjs/common';
import { PrismaModule } from '../../database/prisma.module';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { NotificationsModule } from '../notifications/notifications.module';
import { SubstituteAttendanceService } from './substitute-attendance.service';

@Module({
  imports: [PrismaModule, NotificationsModule],
  providers: [SubstituteAttendanceService, SchoolScopeService],
  exports: [SubstituteAttendanceService],
})
export class SubstituteAttendanceModule {}
