import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module';
import { SchoolLeavesController } from './school-leaves.controller';
import { SchoolLeavesService } from './school-leaves.service';

@Module({
  imports: [NotificationsModule],
  controllers: [SchoolLeavesController],
  providers: [SchoolLeavesService],
  exports: [SchoolLeavesService],
})
export class SchoolLeavesModule {}
