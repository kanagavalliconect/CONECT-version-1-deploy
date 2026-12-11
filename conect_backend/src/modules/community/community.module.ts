import { Module } from '@nestjs/common';
import { CommunityController } from './community.controller';
import { CommunityService } from './community.service';
import { CommunityAuthGuard } from './community-auth.guard';
import { NotificationsModule } from '../notifications/notifications.module';

@Module({
  imports: [NotificationsModule],
  controllers: [CommunityController],
  providers: [CommunityService, CommunityAuthGuard],
})
export class CommunityModule {}
