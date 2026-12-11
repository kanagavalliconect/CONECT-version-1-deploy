import {
  Body, Controller, Delete, Get, Param, Post, Put, Query, UseGuards,
} from '@nestjs/common';
import { TeachersService } from './teachers.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/teachers')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class TeachersController {
  constructor(private teachers: TeachersService) {}

  @Get()
  list(@CurrentUser() u: JwtUser, @Query('search') search?: string) {
    return this.teachers.list(u, search);
  }

  @Get('transfers')
  transferHistory(@CurrentUser() u: JwtUser) {
    return this.teachers.transferHistory(u);
  }

  @Post(':id/replace')
  replace(@CurrentUser() u: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.teachers.replace(u, id, body?.newTeacherProfileId);
  }

  // ── PERFORMANCE ROUTES (must come before :id) ──
  @Get('performance/dashboard')
  performanceDashboard(@CurrentUser() u: JwtUser) {
    return this.teachers.performanceDashboard(u);
  }

  @Get('performance/class-results')
  classResults(@CurrentUser() u: JwtUser) {
    return this.teachers.classResults(u);
  }

  @Get('performance/monthly')
  monthlyPerformance(
    @CurrentUser() u: JwtUser,
    @Query('month') month: string,
  ) {
    return this.teachers.monthlyPerformance(u, month);
  }

  @Get(':id')
  detail(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.teachers.detail(u, id);
  }

  @Post(':id/password-reset')
  resetPassword(
    @CurrentUser() u: JwtUser,
    @Param('id') id: string,
    @Body() body: { newPassword: string },
  ) {
    return this.teachers.resetPassword(u, id, body?.newPassword);
  }

  @Post()
  create(@CurrentUser() u: JwtUser, @Body() body: any) {
    return this.teachers.create(u, body);
  }

  @Put(':id')
  update(@CurrentUser() u: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.teachers.update(u, id, body);
  }

  @Delete(':id')
  archive(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.teachers.archive(u, id);
  }

  @Get(':id/performance')
  performance(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.teachers.performance(u, id);
  }
}
