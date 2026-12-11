
import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  UseGuards,
} from '@nestjs/common';
import { IsString, Length } from 'class-validator';

import { ChatService } from './chat.service';
import { ChatGateway } from './chat.gateway';
import { NotificationsService } from '../notifications/notifications.service';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';

class SendMessageDto {
  @IsString()
  @Length(1, 2000)
  content: string;
}

@Controller('chat')
@UseGuards(JwtAuthGuard, ModuleAccessGuard)
@RequireModule('chat')
export class ChatController {
  constructor(
    private readonly chat: ChatService,
    private readonly gateway: ChatGateway,
    private readonly notifications: NotificationsService,
  ) {}

  @Get('contacts')
  getContacts(@CurrentUser() user: JwtUser) {
    return this.chat.getContacts(user);
  }

  @Get('threads')
  getThreads(@CurrentUser() user: JwtUser) {
    return this.chat.getThreads(user);
  }

  @Get('messages/:partnerId')
  async getMessages(
    @CurrentUser() user: JwtUser,
    @Param('partnerId') partnerId: string,
  ) {
    const messages = await this.chat.getMessages(user, partnerId);

    this.gateway.notifyRead(
      partnerId,
      user.id,
      new Date().toISOString(),
    );

    return messages;
  }

  @Post('messages/:partnerId/read')
  async markRead(
    @CurrentUser() user: JwtUser,
    @Param('partnerId') partnerId: string,
  ) {
    const result = await this.chat.markRead(user, partnerId);

    if (result.updatedCount > 0) {
      this.gateway.notifyRead(
        partnerId,
        user.id,
        result.readAt,
      );
    }

    return result;
  }

  @Get('unread-count')
  getUnreadCount(@CurrentUser() user: JwtUser) {
    return this.chat.unreadCount(user);
  }

  @Post('messages/:partnerId')
  async sendMessage(
    @CurrentUser() user: JwtUser,
    @Param('partnerId') partnerId: string,
    @Body() dto: SendMessageDto,
  ) {
    const message = await this.chat.sendMessage(
      user,
      partnerId,
      dto.content,
    );

    this.gateway.notifyNewMessage(message);
    await this.notifications.createNotification({
      recipientId: partnerId,
      actorId: user.id,
      type: 'MESSAGE',
      title: (user.name || 'Someone') + ' sent you a message',
      message: message.content.slice(0, 240),
      entityId: user.id,
      entityType: 'CHAT',
    });

    return message;
  }
}
