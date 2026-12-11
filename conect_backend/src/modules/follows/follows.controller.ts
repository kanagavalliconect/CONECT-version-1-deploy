
import {
  Controller,
  Post,
  Delete,
  Get,
  Param,
  Req,
  UseGuards,
} from '@nestjs/common';
import { Request } from 'express';
import { FollowsService } from './follows.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

interface AuthenticatedRequest extends Request {
  user: JwtUser;
}

@Controller('follows')
@UseGuards(JwtAuthGuard)
export class FollowsController {
  constructor(
    private readonly followsService: FollowsService,
  ) {}

  // Follow a user
  @Post(':userId')
  follow(
    @Req() req: AuthenticatedRequest,
    @Param('userId') userId: string,
  ) {
    return this.followsService.follow(req.user, userId);
  }

  // Unfollow a user
  @Delete(':userId')
  unfollow(
    @Req() req: AuthenticatedRequest,
    @Param('userId') userId: string,
  ) {
    return this.followsService.unfollow(req.user, userId);
  }

  // Get follower/following counts and current follow status
  @Get(':userId/stats')
  getStats(
    @Req() req: AuthenticatedRequest,
    @Param('userId') userId: string,
  ) {
    return this.followsService.getFollowStats(
      req.user.id,
      userId,
    );
  }

  // Get followers list
  @Get(':userId/followers')
  getFollowers(
    @Param('userId') userId: string,
  ) {
    return this.followsService.getFollowers(userId);
  }

  // Get following list
  @Get(':userId/following')
  getFollowing(
    @Param('userId') userId: string,
  ) {
    return this.followsService.getFollowing(userId);
  }
}
