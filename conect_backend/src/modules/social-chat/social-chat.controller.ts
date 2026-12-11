
import {
  Controller,
  Get,
  Post,
  Param,
  Body,
  UseGuards,
} from '@nestjs/common';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';

import { SocialChatService } from './social-chat.service';
import { SocialChatGateway } from './social-chat.gateway';
import { NotificationsService } from '../notifications/notifications.service';

@Controller('social-chat')
@UseGuards(JwtAuthGuard)
export class SocialChatController {
  constructor(
    private readonly socialChatService: SocialChatService,
    private readonly socialChatGateway: SocialChatGateway,
    private readonly notifications: NotificationsService,
  ) {}

  @Get('threads')
  getThreads(@CurrentUser('id') userId: string) {
    return this.socialChatService.getThreads(userId);
  }

  @Get('unread-count')
  getUnreadCount(@CurrentUser('id') userId: string) {
    return this.socialChatService.getUnreadCount(userId);
  }

  @Post('conversations/:partnerId')
  getOrCreateConversation(
    @CurrentUser('id') userId: string,
    @Param('partnerId') partnerId: string,
  ) {
    return this.socialChatService.getOrCreateConversation(
      userId,
      partnerId,
    );
  }

  @Get('messages/:partnerId')
  getMessages(
    @CurrentUser('id') userId: string,
    @Param('partnerId') partnerId: string,
  ) {
    return this.socialChatService.getMessages(userId, partnerId);
  }

  @Post('messages/:partnerId/read')
  async markRead(
    @CurrentUser('id') userId: string,
    @Param('partnerId') partnerId: string,
  ) {
    const result = await this.socialChatService.markRead(
      userId,
      partnerId,
    );

    if (result.updated > 0) {
      this.socialChatGateway.notifyRead(
        partnerId,
        userId,
        new Date(),
      );
    }

    return result;
  }

  @Post('messages/:partnerId')
  async sendMessage(
    @CurrentUser('id') userId: string,
    @Param('partnerId') partnerId: string,
    @Body('content') content: string,
  ) {
    const message = await this.socialChatService.sendMessage(
      userId,
      partnerId,
      content,
    );

    this.socialChatGateway.notifyNewMessage(message);
    await this.notifications.createNotification({
      recipientId: partnerId,
      actorId: userId,
      type: 'SOCIAL_MESSAGE',
      title: (message.sender?.name ?? 'Someone') + ' sent you a message',
      message: message.content.slice(0, 240),
      entityId: userId,
      entityType: 'SOCIAL_CHAT',
    });

    return message;
  }
}
