
import {
  BadGatewayException,
  BadRequestException,
  Body,
  Controller,
  Get,
  Param,
  Post,
  ServiceUnavailableException,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { IsArray, IsNumber, IsOptional, IsString, Length, MaxLength, Min, ValidateNested } from 'class-validator';
import { Type } from 'class-transformer';
import { FileInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { randomUUID } from 'node:crypto';
import { tmpdir } from 'node:os';
import { unlink } from 'node:fs/promises';
import { v2 as cloudinary } from 'cloudinary';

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
  @IsOptional()
  @IsString()
  @MaxLength(2000)
  content?: string;

  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => ChatAttachmentDto)
  attachments?: ChatAttachmentDto[];
}

class ChatAttachmentDto {
  @IsString()
  @Length(1, 2048)
  url: string;
  @IsString()
  @Length(1, 255)
  name: string;
  @IsString()
  @Length(1, 160)
  mimeType: string;
  @IsString()
  @Length(1, 64)
  resourceType: string;
  @IsString()
  @Length(1, 255)
  publicId: string;
  @IsNumber()
  @Min(0)
  sizeBytes: number;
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

  @Get('classes')
  getClasses(@CurrentUser() user: JwtUser) {
    return this.chat.getClasses(user);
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
      dto.content ?? '',
      dto.attachments ?? [],
    );

    this.gateway.notifyNewMessage(message);
    await this.notifications.createNotification({
      recipientId: partnerId,
      actorId: user.id,
      type: 'MESSAGE',
      title: (user.name || 'Someone') + ' sent you a message',
      message: (message.content || 'Sent an attachment').slice(0, 240),
      entityId: user.id,
      entityType: 'CHAT',
    });

    return message;
  }

  @Post('messages/:partnerId/attachments')
  @UseInterceptors(
    FileInterceptor('file', {
      storage: diskStorage({
        destination: tmpdir(),
        filename: (_request, file, callback) => {
          const safeName = file.originalname.replace(/[^a-zA-Z0-9._-]/g, '_').slice(-120);
          callback(null, `${randomUUID()}-${safeName}`);
        },
      }),
      limits: { fileSize: 100 * 1024 * 1024, files: 1 },
      fileFilter: (_request, file, callback) => {
        const supported = file.mimetype === 'application/pdf' ||
          file.mimetype.startsWith('image/') || file.mimetype.startsWith('video/');
        callback(supported ? null : new BadRequestException('Only PDF, image, and video files are supported.'), supported);
      },
    }),
  )
  async uploadAttachment(
    @CurrentUser() user: JwtUser,
    @Param('partnerId') partnerId: string,
    @UploadedFile() file?: Express.Multer.File,
  ) {
    if (!file) throw new BadRequestException('Choose a PDF, image, or video file.');
    if (!(await this.chat.canCommunicate(user, partnerId))) {
      await unlink(file.path).catch(() => undefined);
      throw new BadRequestException('You cannot attach files to this conversation.');
    }

    const cloudName = process.env.CLOUDINARY_CLOUD_NAME;
    const apiKey = process.env.CLOUDINARY_API_KEY;
    const apiSecret = process.env.CLOUDINARY_API_SECRET;
    if (!cloudName || !apiKey || !apiSecret) {
      await unlink(file.path).catch(() => undefined);
      throw new ServiceUnavailableException('Chat file uploads are not configured.');
    }

    cloudinary.config({ cloud_name: cloudName, api_key: apiKey, api_secret: apiSecret });
    try {
      const uploaded = await cloudinary.uploader.upload(file.path, {
        folder: 'conect_chat',
        resource_type: 'auto',
      });
      return {
        url: uploaded.secure_url,
        name: file.originalname,
        mimeType: file.mimetype,
        sizeBytes: uploaded.bytes,
        resourceType: uploaded.resource_type,
        publicId: uploaded.public_id,
      };
    } catch {
      throw new BadGatewayException('Cloudinary could not store this attachment.');
    } finally {
      await unlink(file.path).catch(() => undefined);
    }
  }
}
