
import {
  Controller,
  Get,
  Patch,
  Post,
  Delete,
  Param,
  Query,
  Body,
  UseGuards,
  UploadedFile,
  UseInterceptors,
  BadRequestException,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';

import { JwtAuthGuard } from '../common/guards/jwt-auth.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { JwtUser } from '../common/interfaces/jwt-user.interface';
import { ProfilesService } from './profiles.service';
import { r2Storage } from '../modules/feeds/r2-storage.service';

@Controller('profiles')
@UseGuards(JwtAuthGuard)
export class ProfilesController {
  constructor(
    private readonly profilesService: ProfilesService,
  ) {}

  // Logged-in user's profile
  @Get('me')
  getMyProfile(@CurrentUser() user: JwtUser) {
    return this.profilesService.getProfile(user, user.id);
  }

  // Authenticated members upload their own profile images here. The school
  // information upload endpoint is admin-only and must not be reused by users.
  @Post('me/upload-image')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: { fileSize: 5 * 1024 * 1024 },
      fileFilter: (_req, file, callback) => {
        if (!['image/jpeg', 'image/png', 'image/webp'].includes(file.mimetype)) {
          return callback(
            new BadRequestException('Only JPG, PNG and WEBP images are allowed.'),
            false,
          );
        }
        callback(null, true);
      },
    }),
  )
  async uploadMyProfileImage(
    @CurrentUser() user: JwtUser,
    @UploadedFile() file: Express.Multer.File,
  ) {
    if (!file?.buffer) {
      throw new BadRequestException('Please select an image.');
    }

    const publicUrl = await r2Storage.uploadBuffer({
      buffer: file.buffer,
      ownerId: user.id,
      originalName: file.originalname,
      contentType: file.mimetype,
      folder: 'profiles',
    });
    return { publicUrl };
  }

    // Search users
  @Get('search')
  searchUsers(
    @CurrentUser() user: JwtUser,
    @Query('username') username: string,
  ) {
    return this.profilesService.searchUsers(username, user);
  }

  // View another user's profile
  @Get(':userId')
  getProfile(
    @CurrentUser() user: JwtUser,
    @Param('userId') userId: string,
  ) {
    return this.profilesService.getProfile(user, userId);
  }

  

  // Update logged-in user's profile
  @Patch('me')
  async updateMyProfile(
    @CurrentUser() user: JwtUser,
    @Body()
    body: {
      name?: string;
      username?: string;
      bio?: string;
      avatarUrl?: string;
      coverImageUrl?: string;
    },
  ) {
    const avatarUrl = body.avatarUrl?.startsWith('data:')
      ? await r2Storage.uploadDataUri(body.avatarUrl, user.id, 'profiles', 'avatar')
      : body.avatarUrl;
    const coverImageUrl = body.coverImageUrl?.startsWith('data:')
      ? await r2Storage.uploadDataUri(body.coverImageUrl, user.id, 'profiles', 'cover')
      : body.coverImageUrl;
    return this.profilesService.updateMyProfile(user, { ...body, avatarUrl, coverImageUrl });
  }

  @Post(':userId/follow')
  followUser(
    @CurrentUser() user: JwtUser,
    @Param('userId') userId: string,
  ) {
    return this.profilesService.followUser(user, userId);
  }

  @Delete(':userId/follow')
  unfollowUser(
    @CurrentUser() user: JwtUser,
    @Param('userId') userId: string,
  ) {
    return this.profilesService.unfollowUser(user, userId);
  }

  @Get(':userId/followers')
  getFollowers(@Param('userId') userId: string) {
    return this.profilesService.getFollowers(userId);
  }

  @Get(':userId/following')
  getFollowing(@Param('userId') userId: string) {
    return this.profilesService.getFollowing(userId);
  }


  // View profile posts
  @Get(':userId/posts')
  getProfilePosts(
    @CurrentUser() user: JwtUser,
    @Param('userId') userId: string,
    @Query('cursor') cursor?: string,
  ) {
    return this.profilesService.getProfilePosts(
      user,
      userId,
      cursor,
    );
  }
}
