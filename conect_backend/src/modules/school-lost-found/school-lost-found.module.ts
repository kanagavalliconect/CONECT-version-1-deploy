import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module';
import { SchoolLostFoundController } from './school-lost-found.controller';
import { SchoolLostFoundService } from './school-lost-found.service';

@Module({
  imports: [NotificationsModule],
  controllers: [SchoolLostFoundController],
  providers: [SchoolLostFoundService],
})
export class SchoolLostFoundModule {}
