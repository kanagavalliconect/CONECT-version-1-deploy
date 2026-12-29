import { Module } from '@nestjs/common';
import { SchoolHostelController } from './school-hostel.controller';
import { SchoolHostelService } from './school-hostel.service';
import { NotificationsModule } from '../notifications/notifications.module';

@Module({ imports: [NotificationsModule], controllers: [SchoolHostelController], providers: [SchoolHostelService] })
export class SchoolHostelModule {}
