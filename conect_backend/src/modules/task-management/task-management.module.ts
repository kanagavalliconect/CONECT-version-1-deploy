import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module';
import { TaskManagementController } from './task-management.controller';
import { TaskManagementService } from './task-management.service';

@Module({
  imports: [NotificationsModule],
  controllers: [TaskManagementController],
  providers: [TaskManagementService],
  exports: [TaskManagementService],
})
export class TaskManagementModule {}
