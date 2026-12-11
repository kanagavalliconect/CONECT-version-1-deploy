import {
  Body, Controller, Get, Param, Post, Put, Query, UseGuards,
} from '@nestjs/common';
import { SettingsService } from './settings.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/settings')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class SettingsController {
  constructor(private settings: SettingsService) {}

  @Get('institution')
  getInstitution(@CurrentUser() u: JwtUser) {
    return this.settings.getInstitution(u);
  }

  @Put('institution')
  updateInstitution(@CurrentUser() u: JwtUser, @Body() body: any) {
    return this.settings.updateInstitution(u, body);
  }

  @Put('academic-year')
  updateAcademicYear(
    @CurrentUser() u: JwtUser,
    @Body()
    body: {
      academicYear?: string;
      sessionStartDate?: string;
      sessionEndDate?: string;
      workingDays?: string[];
    },
  ) {
    return this.settings.updateAcademicYear(u, body);
  }

  @Get('users')
  listUsers(
    @CurrentUser() u: JwtUser,
    @Query('search') search?: string,
    @Query('role') role?: string,
  ) {
    return this.settings.listUsers(u, { search, role });
  }

  @Put('users/:id/role')
  updateUserRole(
    @CurrentUser() u: JwtUser,
    @Param('id') id: string,
    @Body() body: { role: string },
  ) {
    return this.settings.updateUserRole(u, id, body.role);
  }

  @Post('users/:id/deactivate')
  deactivateUser(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.settings.deactivateUser(u, id);
  }

  @Post('users/:id/activate')
  activateUser(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.settings.activateUser(u, id);
  }

  @Get('audit-log')
  auditLog(
    @CurrentUser() u: JwtUser,
    @Query('page') page = '1',
    @Query('limit') limit = '50',
  ) {
    return this.settings.auditLog(u, +page, +limit);
  }

  @Get('notification-preferences')
  getNotificationPreferences(@CurrentUser() u: JwtUser) {
    return this.settings.getNotificationPreferences(u);
  }

  @Put('notification-preferences')
  updateNotificationPreferences(@CurrentUser() u: JwtUser, @Body() body: any) {
    return this.settings.updateNotificationPreferences(u, body);
  }
}