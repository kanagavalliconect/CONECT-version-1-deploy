import { Body, Controller, Get, Param, Post, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';
import { ChatService } from './chat.service';
import { SendMessageDto } from './dto/send-message.dto';

/**
 * Teacher ↔ Student chat. Gated by the `chat` module (enabled per college by
 * the super admin). Only teachers and students of the same college may use it,
 * and only with partners who share one of the teacher's assigned classes.
 */
@Controller('chat')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('chat')
@Roles(
  'SUPER_ADMIN',
  'COLLEGE_ADMIN',
  'COLLEGE_FACULTY',
  'TEACHER',
  'COLLEGE_STUDENT',
  'STUDENT',
  'PARENT',
)
export class ChatController {
  constructor(private chat: ChatService) {}

  @Get('threads')
  threads(@CurrentUser() user: JwtUser) {
    return this.chat.listThreads(user);
  }

  @Get('unread-count')
  unreadCount(@CurrentUser() user: JwtUser) {
    return this.chat.unreadCount(user);
  }

  @Get('partners')
  partners(@CurrentUser() user: JwtUser) {
    return this.chat.listPartners(user);
  }

  @Get('classes')
  classes(@CurrentUser() user: JwtUser) {
    return this.chat.listClasses(user);
  }

  @Get('messages/:partnerId')
  messages(@CurrentUser() user: JwtUser, @Param('partnerId') partnerId: string) {
    return this.chat.listMessages(user, partnerId);
  }

  @Post('messages/:partnerId')
  send(
    @CurrentUser() user: JwtUser,
    @Param('partnerId') partnerId: string,
    @Body() dto: SendMessageDto,
  ) {
    return this.chat.sendMessage(user, partnerId, dto.content);
  }

  @Post('messages/:partnerId/read')
  markRead(
    @CurrentUser() user: JwtUser,
    @Param('partnerId') partnerId: string,
  ) {
    return this.chat.markRead(user, partnerId);
  }
}