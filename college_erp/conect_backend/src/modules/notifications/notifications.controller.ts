import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UploadedFile,
  UseInterceptors,
  UseGuards,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { extname } from 'path';
import * as fs from 'fs';
import { NotificationsService } from './notifications.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';

const MULTER_OPTS = {
  storage: diskStorage({
    destination: './uploads/notifications',
    filename: (_req: any, file: Express.Multer.File, cb: any) => {
      const unique = Date.now() + '-' + Math.round(Math.random() * 1e9);
      cb(null, unique + extname(file.originalname));
    },
  }),
  limits: { fileSize: 10 * 1024 * 1024 },
};

@Controller('notifications')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('notifications')
export class NotificationsController {
  constructor(private service: NotificationsService) {}

  // ── Announcements (admin) ──
  @Post('announcements')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  @UseInterceptors(FileInterceptor('attachment', MULTER_OPTS))
  createAnnouncement(
    @CurrentUser() user: JwtUser,
    @UploadedFile() file: Express.Multer.File,
    @Body() body: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    fs.mkdirSync('./uploads/notifications', { recursive: true });
    if (file) body.attachmentUrl = `/uploads/notifications/${file.filename}`;
    return this.service.createAnnouncement(user, body, overrideCollegeId);
  }

  @Get('announcements')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  listAnnouncements(
    @CurrentUser() user: JwtUser,
    @Query() query: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.listAnnouncements(user, query, overrideCollegeId);
  }

  @Delete('announcements/:id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  removeAnnouncement(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.removeAnnouncement(user, id, overrideCollegeId);
  }

  // ── Events (admin) ──
  @Post('events')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  @UseInterceptors(FileInterceptor('image', MULTER_OPTS))
  createEvent(
    @CurrentUser() user: JwtUser,
    @UploadedFile() file: Express.Multer.File,
    @Body() body: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    fs.mkdirSync('./uploads/notifications', { recursive: true });
    if (file) body.imageUrl = `/uploads/notifications/${file.filename}`;
    return this.service.createEvent(user, body, overrideCollegeId);
  }

  @Get('events')
  listEvents(
    @CurrentUser() user: JwtUser,
    @Query() query: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.listEvents(user, query, overrideCollegeId);
  }

  @Delete('events/:id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  removeEvent(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.removeEvent(user, id, overrideCollegeId);
  }

  // ── Notifications (self) ──
  @Get('unread-count')
  unreadCount(@CurrentUser() user: JwtUser) {
    return this.service.unreadCount(user);
  }

  @Get()
  listMine(@CurrentUser() user: JwtUser, @Query() query: any) {
    return this.service.listMine(user, query);
  }

  @Patch('read-all')
  markAllRead(@CurrentUser() user: JwtUser) {
    return this.service.markAllRead(user);
  }

  @Patch(':id/read')
  markRead(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.service.markRead(user, id);
  }
}
