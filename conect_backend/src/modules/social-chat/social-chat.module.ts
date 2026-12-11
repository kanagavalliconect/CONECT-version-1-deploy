
import { Module } from '@nestjs/common';

import { PrismaModule } from '../../database/prisma.module';
import { SocialChatController } from './social-chat.controller';
import { SocialChatService } from './social-chat.service';
import { SocialChatGateway } from './social-chat.gateway';
import { NotificationsModule } from '../notifications/notifications.module';

@Module({
  imports: [PrismaModule, NotificationsModule],
  controllers: [SocialChatController],
  providers: [
    SocialChatService,
    SocialChatGateway,
  ],
  exports: [
    SocialChatService,
    SocialChatGateway,
  ],
})
export class SocialChatModule {}
