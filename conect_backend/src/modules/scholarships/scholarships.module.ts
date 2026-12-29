import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module';
import { ScholarshipsController } from './scholarships.controller';
import { ScholarshipsService } from './scholarships.service';

@Module({ imports: [NotificationsModule], controllers: [ScholarshipsController], providers: [ScholarshipsService] })
export class ScholarshipsModule {}
