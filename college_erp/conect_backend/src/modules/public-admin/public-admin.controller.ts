import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { PublicAdminService } from './public-admin.service';

/**
 * Super Admin Public Management. Full control over PUBLIC (non-college) users
 * and the content they post. SUPER_ADMIN only.
 */
@Controller('public-admin')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN')
export class PublicAdminController {
  constructor(private svc: PublicAdminService) {}

  @Get('users')
  listUsers(@CurrentUser() user: JwtUser) {
    return this.svc.listUsers(user);
  }

  @Get('posts')
  listPosts(@CurrentUser() user: JwtUser) {
    return this.svc.listPosts(user);
  }

  @Patch('users/:id/status')
  setStatus(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body('isActive') isActive: boolean,
  ) {
    return this.svc.setStatus(user, id, isActive === true);
  }

  @Delete('users/:id')
  deleteUser(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.svc.deleteUser(user, id);
  }

  @Delete('posts/:id')
  deletePost(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.svc.deletePost(user, id);
  }

  @Post('users/:id/warn')
  warn(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body('message') message: string,
  ) {
    return this.svc.warnUser(user, id, message ?? '');
  }
}