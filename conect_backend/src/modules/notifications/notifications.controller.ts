
import {
  Controller,
  Post,
  Delete,
  Body,
  Get,
  Patch,
  Param,
  Req,
  UseGuards,
} from '@nestjs/common';
import { Request } from 'express';
import { NotificationsService } from './notifications.service';
import { DevicePushTokenDto } from './dto/device-push-token.dto';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

interface AuthenticatedRequest extends Request {
  user: JwtUser;
}

@Controller('notifications')
@UseGuards(JwtAuthGuard)
export class NotificationsController {
  constructor(
    private readonly notificationsService: NotificationsService,
  ) {}

  @Post('device-token')
  registerDeviceToken(@Req() req: AuthenticatedRequest, @Body() dto: DevicePushTokenDto) {
    return this.notificationsService.registerDeviceToken(req.user.id, dto.token, dto.platform);
  }

  @Delete('device-token')
  removeDeviceToken(@Req() req: AuthenticatedRequest, @Body() dto: DevicePushTokenDto) {
    return this.notificationsService.removeDeviceToken(req.user.id, dto.token);
  }

  // Get all notifications
  @Get()
  getNotifications(@Req() req: AuthenticatedRequest) {
    return this.notificationsService.getNotifications(req.user);
  }

  // Get unread notification count
  @Get('unread-count')
  getUnreadCount(@Req() req: AuthenticatedRequest) {
    return this.notificationsService.getUnreadCount(req.user);
  }

  // Mark one notification as read
  @Patch(':notificationId/read')
  markAsRead(
    @Req() req: AuthenticatedRequest,
    @Param('notificationId') notificationId: string,
  ) {
    return this.notificationsService.markAsRead(
      req.user,
      notificationId,
    );
  }

  // Mark all notifications as read
  @Patch('read-all')
  markAllAsRead(@Req() req: AuthenticatedRequest) {
    return this.notificationsService.markAllAsRead(req.user);
  }
}
