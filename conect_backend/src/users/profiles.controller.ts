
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
  ServiceUnavailableException,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { v2 as cloudinary } from 'cloudinary';

import { JwtAuthGuard } from '../common/guards/jwt-auth.guard';
import { CurrentUser } from '../common/decorators/current-user.decorator';
import { JwtUser } from '../common/interfaces/jwt-user.interface';
import { ProfilesService } from './profiles.service';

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
  async uploadMyProfileImage(@UploadedFile() file: Express.Multer.File) {
    if (!file?.buffer) {
      throw new BadRequestException('Please select an image.');
    }

    const cloudName = process.env.CLOUDINARY_CLOUD_NAME;
    const apiKey = process.env.CLOUDINARY_API_KEY;
    const apiSecret = process.env.CLOUDINARY_API_SECRET;
    if (!cloudName || !apiKey || !apiSecret) {
      throw new ServiceUnavailableException(
        'Profile photo upload is not configured. Add CLOUDINARY_CLOUD_NAME, CLOUDINARY_API_KEY, and CLOUDINARY_API_SECRET to conect_backend/.env, then restart the backend.',
      );
    }

    // Configure at request time so values loaded from the Nest .env file are
    // available. Module-level configuration can run before ConfigModule loads.
    cloudinary.config({
      cloud_name: cloudName,
      api_key: apiKey,
      api_secret: apiSecret,
    });

    return new Promise<{ publicUrl: string }>((resolve, reject) => {
      const stream = cloudinary.uploader.upload_stream(
        { resource_type: 'image', folder: 'conect_profile' },
        (error, result) => {
          if (error || !result?.secure_url) {
            return reject(new BadRequestException('Profile image upload failed.'));
          }
          resolve({ publicUrl: result.secure_url });
        },
      );
      stream.end(file.buffer);
    });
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
  updateMyProfile(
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
    return this.profilesService.updateMyProfile(user, body);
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
