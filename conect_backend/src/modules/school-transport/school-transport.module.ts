import { Module } from '@nestjs/common';
import { SchoolTransportService } from './school-transport.service';
import { SchoolTransportRepository } from './school-transport.repository';
import { SchoolTransportAttendanceService } from './school-transport-attendance.service';
import { SchoolTransportFleetService } from './school-transport-fleet.service';
import { SchoolTransportReportsService } from './school-transport-reports.service';
import { SchoolTransportTrackingService } from './school-transport-tracking.service';
import { SchoolTransportLocationRepository } from './school-transport-location.repository';
import { SchoolTransportNotificationService } from './school-transport-notification.service';
import { SchoolTransportPushQueueService } from './school-transport-push-queue.service';
import { NotificationsModule } from '../notifications/notifications.module';

@Module({
  imports: [NotificationsModule],
  providers: [SchoolTransportService, SchoolTransportRepository, SchoolTransportAttendanceService, SchoolTransportFleetService, SchoolTransportReportsService, SchoolTransportTrackingService, SchoolTransportLocationRepository, SchoolTransportNotificationService, SchoolTransportPushQueueService],
  exports: [SchoolTransportService, SchoolTransportRepository, SchoolTransportAttendanceService, SchoolTransportFleetService, SchoolTransportReportsService, SchoolTransportTrackingService, SchoolTransportLocationRepository, SchoolTransportNotificationService, SchoolTransportPushQueueService],
})
export class SchoolTransportModule {}
