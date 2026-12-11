import {
  BadRequestException,
  Body,
  Controller,
  Delete,
  Get,
  Headers,
  Param,
  Patch,
  Post,
  Query,
  Res,
  UploadedFile,
  UploadedFiles,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { Response } from 'express';
import { createHash } from 'crypto';
import {
  FileFieldsInterceptor,
  FileInterceptor,
} from '@nestjs/platform-express';
import { FeedService } from './feed.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { CreateFeedPostDto } from './dto/create-feed-post.dto';
import { UpdateFeedPostDto } from './dto/update-feed-post.dto';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';
import { diskStorage } from 'multer';
import { extname } from 'path';
import * as fs from 'fs';
import { Role } from '@prisma/client';
import { RateLimitGuard } from '../../common/guards/rate-limit.guard';
import { RateLimit } from '../../common/decorators/rate-limit.decorator';

const POST_ROLES: Role[] = [
  'SUPER_ADMIN',
  'COLLEGE_ADMIN',
  'COLLEGE_FACULTY',
  'COLLEGE_STUDENT',
  'PARENT',
  'PUBLIC',
];
const VIEW_ROLES: Role[] = [...POST_ROLES, 'TEACHER', 'STUDENT'];

@Controller('feed')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard, RateLimitGuard)
@RequireModule('feed')
export class FeedController {
  constructor(private feed: FeedService) {}

  @Post()
  @Roles(...POST_ROLES)
  @RateLimit(5, 60_000)
  @UseInterceptors(
    FileFieldsInterceptor(
      [
        { name: 'image', maxCount: 1 },
        { name: 'video', maxCount: 1 },
      ],
      {
        storage: diskStorage({
          destination: './uploads/feed',
          filename: (req, file, cb) => {
            const uniqueSuffix =
              Date.now() + '-' + Math.round(Math.random() * 1e9);
            cb(null, uniqueSuffix + extname(file.originalname));
          },
        }),
        fileFilter: (req, file, cb) => {
          const allowed = [
            '.jpg',
            '.jpeg',
            '.png',
            '.gif',
            '.webp',
            '.mp4',
            '.mov',
            '.webm',
            '.mkv',
          ];
          if (!allowed.includes(extname(file.originalname).toLowerCase())) {
            return cb(new Error('Unsupported file type'), false);
          }
          cb(null, true);
        },
        limits: { fileSize: 50 * 1024 * 1024 },
      },
    ),
  )
  create(
    @CurrentUser() user: JwtUser,
    @Body() dto: CreateFeedPostDto,
    @UploadedFiles()
    files: { image?: Express.Multer.File[]; video?: Express.Multer.File[] },
  ) {
    fs.mkdirSync('./uploads/feed', { recursive: true });
    if (files?.image?.[0])
      dto.imageUrl = `/uploads/feed/${files.image[0].filename}`;
    if (files?.video?.[0])
      dto.videoUrl = `/uploads/feed/${files.video[0].filename}`;
    return this.feed.create(user, dto);
  }

  @Get()
  @Roles(...VIEW_ROLES)
  async list(
    @CurrentUser() user: JwtUser,
    @Query()
    query: {
      page?: number;
      take?: number;
      breakingOnly?: boolean;
      search?: string;
      category?: string;
      authorId?: string;
      following?: string;
    },
    @Headers('if-none-match') ifNoneMatch?: string,
    @Res({ passthrough: true }) res?: Response,
  ) {
    const result = await this.feed.list(user, query);
    const etag =
      '"' +
      createHash('md5').update(JSON.stringify(result)).digest('hex') +
      '"';
    res?.setHeader('ETag', etag);
    res?.setHeader('Cache-Control', 'private, max-age=15');
    if (ifNoneMatch === etag) {
      res?.status(304);
      return;
    }
    return result;
  }

  // ── moderation (static, before :id) ──
  @Get('moderation')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  moderation(@CurrentUser() user: JwtUser, @Query('status') status?: string) {
    return this.feed.moderation(user, status);
  }

  @Patch('reports/:rid')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  resolveReport(
    @CurrentUser() user: JwtUser,
    @Param('rid') rid: string,
    @Body('status') status: string,
  ) {
    return this.feed.resolveReport(user, rid, status);
  }

  // ── profiles (static, before :id) ──
  @Get('profiles/:id')
  @Roles(...VIEW_ROLES)
  getProfile(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.feed.getProfile(user, id);
  }

  // ── follow graph (Twitter/Instagram-style) ──
  @Post('profiles/:id/follow')
  @Roles(...POST_ROLES)
  @RateLimit(30, 60_000)
  follow(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body('on') on: boolean,
  ) {
    return this.feed.follow(user, id, on ?? true);
  }

  @Get('profiles/:id/followers')
  @Roles(...VIEW_ROLES)
  followers(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.feed.followers(user, id);
  }

  @Get('profiles/:id/following')
  @Roles(...VIEW_ROLES)
  following(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.feed.following(user, id);
  }

  @Get('profiles/:id/posts')
  @Roles(...VIEW_ROLES)
  profilePosts(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('tab') tab?: string,
    @Query('page') page?: string,
  ) {
    return this.feed.profilePosts(
      user,
      id,
      tab ?? 'posts',
      Math.max(parseInt(page ?? '1', 10) || 1, 1),
    );
  }

  @Patch('profiles/me')
  @Roles(...POST_ROLES)
  updateProfile(
    @CurrentUser() user: JwtUser,
    @Body() dto: { bio?: string; coverUrl?: string; avatarUrl?: string },
  ) {
    return this.feed.updateProfile(user, dto);
  }

  // Upload a profile avatar image; returns the saved URL.
  @Post('profiles/avatar')
  @Roles(...POST_ROLES)
  @UseInterceptors(
    FileInterceptor('file', {
      storage: diskStorage({
        destination: './uploads/profiles',
        filename: (req, file, cb) => {
          const uniqueSuffix =
            Date.now() + '-' + Math.round(Math.random() * 1e9);
          cb(null, uniqueSuffix + extname(file.originalname));
        },
      }),
      fileFilter: (req, file, cb) => {
        const allowed = ['.jpg', '.jpeg', '.png', '.gif', '.webp'];
        if (!allowed.includes(extname(file.originalname).toLowerCase())) {
          return cb(
            new BadRequestException(
              'Unsupported file type. Use jpg, png, gif or webp.',
            ),
            false,
          );
        }
        cb(null, true);
      },
      limits: { fileSize: 5 * 1024 * 1024 },
    }),
  )
  uploadAvatar(
    @CurrentUser() user: JwtUser,
    @UploadedFile() file: Express.Multer.File,
  ) {
    if (!file) throw new BadRequestException('No file uploaded');
    fs.mkdirSync('./uploads/profiles', { recursive: true });
    const avatarUrl = `/uploads/profiles/${file.filename}`;
    return this.feed.updateProfile(user, { avatarUrl });
  }

  // Upload a profile cover/banner image; returns the saved URL.
  @Post('profiles/cover')
  @Roles(...POST_ROLES)
  @UseInterceptors(
    FileInterceptor('file', {
      storage: diskStorage({
        destination: './uploads/profiles',
        filename: (req, file, cb) => {
          const uniqueSuffix =
            Date.now() + '-' + Math.round(Math.random() * 1e9);
          cb(null, uniqueSuffix + extname(file.originalname));
        },
      }),
      fileFilter: (req, file, cb) => {
        const allowed = ['.jpg', '.jpeg', '.png', '.gif', '.webp'];
        if (!allowed.includes(extname(file.originalname).toLowerCase())) {
          return cb(
            new BadRequestException(
              'Unsupported file type. Use jpg, png, gif or webp.',
            ),
            false,
          );
        }
        cb(null, true);
      },
      limits: { fileSize: 8 * 1024 * 1024 },
    }),
  )
  uploadCover(
    @CurrentUser() user: JwtUser,
    @UploadedFile() file: Express.Multer.File,
  ) {
    if (!file) throw new BadRequestException('No file uploaded');
    fs.mkdirSync('./uploads/profiles', { recursive: true });
    const coverUrl = `/uploads/profiles/${file.filename}`;
    return this.feed.updateProfile(user, { coverUrl });
  }

  @Get(':id')
  @Roles(...VIEW_ROLES)
  getOne(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.feed.getOne(user, id);
  }

  @Patch(':id')
  @Roles(...POST_ROLES)
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: UpdateFeedPostDto,
  ) {
    return this.feed.update(user, id, dto);
  }

  @Delete(':id')
  @Roles(...POST_ROLES)
  remove(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.feed.remove(user, id);
  }

  // ── claps / reposts ──
  @Post(':id/clap')
  @Roles(...VIEW_ROLES)
  @RateLimit(30, 60_000)
  clap(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body('on') on: boolean,
  ) {
    return this.feed.clap(user, id, on ?? true);
  }

  @Post(':id/repost')
  @Roles(...VIEW_ROLES)
  @RateLimit(30, 60_000)
  repost(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body('on') on: boolean,
  ) {
    return this.feed.repost(user, id, on ?? true);
  }

  // ── comments ──
  @Get(':id/comments')
  @Roles(...VIEW_ROLES)
  comments(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.feed.comments(user, id);
  }

  @Post(':id/comments')
  @Roles(...VIEW_ROLES)
  @RateLimit(20, 60_000)
  addComment(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: { content: string; parentId?: string },
  ) {
    return this.feed.addComment(user, id, dto.content, dto.parentId);
  }

  @Patch('comments/:cid')
  @Roles(...VIEW_ROLES)
  updateComment(
    @CurrentUser() user: JwtUser,
    @Param('cid') cid: string,
    @Body('content') content: string,
  ) {
    return this.feed.updateComment(user, cid, content);
  }

  @Delete('comments/:cid')
  @Roles(...VIEW_ROLES)
  removeComment(@CurrentUser() user: JwtUser, @Param('cid') cid: string) {
    return this.feed.removeComment(user, cid);
  }

  // ── reports ──
  @Post(':id/reports')
  @Roles(...VIEW_ROLES)
  @RateLimit(10, 60_000)
  report(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body('reason') reason: string,
  ) {
    return this.feed.report(user, id, reason);
  }
}
