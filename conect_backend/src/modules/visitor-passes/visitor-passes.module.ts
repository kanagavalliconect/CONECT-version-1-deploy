import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module';
import { VisitorPassesController } from './visitor-passes.controller';
import { VisitorPassesService } from './visitor-passes.service';

@Module({
  imports: [NotificationsModule],
  controllers: [VisitorPassesController],
  providers: [VisitorPassesService],
})
export class VisitorPassesModule {}
