import { Module } from '@nestjs/common';
import { AttendanceService } from './attendance.service';
import { AttendanceController } from './attendance.controller';
import { AttendanceReportsService } from './attendance-reports.service';
import { AttendanceReportsController } from './attendance-reports.controller';

@Module({
  controllers: [AttendanceController, AttendanceReportsController],
  providers: [AttendanceService, AttendanceReportsService],
  exports: [AttendanceService, AttendanceReportsService],
})
export class AttendanceModule {}
