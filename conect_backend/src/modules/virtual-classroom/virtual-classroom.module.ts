import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module';
import { VirtualClassroomController } from './virtual-classroom.controller';
import { VirtualClassroomService } from './virtual-classroom.service';

@Module({
  imports: [NotificationsModule],
  controllers: [VirtualClassroomController],
  providers: [VirtualClassroomService],
  exports: [VirtualClassroomService],
})
export class VirtualClassroomModule {}
