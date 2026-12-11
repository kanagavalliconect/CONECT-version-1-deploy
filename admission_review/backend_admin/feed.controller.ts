import {
  Body, Controller, Delete, Get, Param, Post, Put, Query, UseGuards,
} from '@nestjs/common';
import { FeedAdminService } from './feed.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/feed')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class FeedAdminController {
  constructor(private feed: FeedAdminService) {}

  @Get('dashboard')
  @Roles('ADMIN')
  dashboard(@CurrentUser() u: JwtUser) {
    return this.feed.dashboard(u);
  }

  @Get('dashboard/platform')
  @Roles('SUPER_ADMIN')
  platformDashboard(@CurrentUser() u: JwtUser) {
    return this.feed.dashboardPlatform(u);
  }

  @Get('saved-posts')
  @Roles('SUPER_ADMIN')
  getSavedPosts(@CurrentUser() u: JwtUser) {
    return this.feed.getSavedPosts(u);
  }

  @Get('posts')
  posts(
    @CurrentUser() u: JwtUser,
    @Query('search') search?: string,
    @Query('category') category?: string,
    @Query('status') status?: string,
    @Query('page') page = '1',
    @Query('limit') limit = '20',
  ) {
    return this.feed.posts(u, {
      search,
      category,
      status,
      page: +page,
      limit: +limit,
    });
  }

  @Delete('posts/:id')
  deletePost(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.feed.deletePost(u, id);
  }

  @Put('posts/:id/status')
  updateStatus(
    @CurrentUser() u: JwtUser,
    @Param('id') id: string,
    @Body() body: { status: string },
  ) {
    return this.feed.updateStatus(u, id, body.status);
  }

  @Get('reports')
  reports(@CurrentUser() u: JwtUser) {
    return this.feed.reports(u);
  }

  @Post('reports/:id/resolve')
  resolveReport(
    @CurrentUser() u: JwtUser,
    @Param('id') id: string,
    @Body() body: { action: 'DISMISS' | 'REMOVE'; note?: string },
  ) {
    return this.feed.resolveReport(u, id, body);
  }

  @Get('comments')
  comments(
    @CurrentUser() u: JwtUser,
    @Query('postId') postId?: string,
  ) {
    return this.feed.comments(u, postId);
  }

  @Delete('comments/:id')
  deleteComment(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.feed.deleteComment(u, id);
  }

  @Post('notify')
  notify(
    @CurrentUser() u: JwtUser,
    @Body()
    body: {
      title: string;
      body: string;
      targetRoles?: string[];
      category?: string;
    },
  ) {
    return this.feed.notify(u, body);
  }
}