import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { CollegesService } from './colleges.service';
import { CreateCollegeDto } from './dto/create-college.dto';
import { ResetAdminPasswordDto } from './dto/reset-admin-password.dto';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('colleges')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN')
export class CollegesController {
  constructor(private colleges: CollegesService) {}

  // ═══════════════════════════════════════════════════
  // LIST + STATS + CODE UTILITIES
  // ═══════════════════════════════════════════════════
  @Get()
  list() {
    return this.colleges.list();
  }

  @Get('stats')
  stats(@CurrentUser() user: JwtUser) {
    return this.colleges.stats(user);
  }

  @Get('generate-code')
  generateCode() {
    return this.colleges.generateCode();
  }

  @Get('check-code')
  checkCode(@Query('code') code: string) {
    return this.colleges.checkCode(code);
  }

  @Get('check-admin-email')
  checkAdminEmail(@Query('email') email: string) {
    return this.colleges.checkAdminEmail(email);
  }

  // ═══════════════════════════════════════════════════
  // CREATE / UPDATE
  // ═══════════════════════════════════════════════════
  @Post()
  create(@CurrentUser() user: JwtUser, @Body() dto: CreateCollegeDto) {
    return this.colleges.create(user, dto);
  }

  @Post(':id/status')
  updateStatus(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: { status: string },
  ) {
    return this.colleges.updateStatus(user, id, body.status);
  }

  @Post(':id/modules')
  updateModules(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: { modules: { moduleKey: string; enabled: boolean }[] },
  ) {
    return this.colleges.updateModules(user, id, body.modules);
  }

  // ═══════════════════════════════════════════════════
  // MODULE MANAGEMENT
  // ═══════════════════════════════════════════════════
  @Get('modules/catalog')
  getModuleCatalog() {
    return this.colleges.getModuleCatalog();
  }

  @Get(':id/modules')
  getCollegeModules(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.colleges.getCollegeModules(user, id);
  }

  @Post(':id/modules/:moduleKey/toggle')
  toggleModule(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('moduleKey') moduleKey: string,
    @Body()
    body: {
      enabled: boolean;
      activatedAt?: string;
      expiresAt?: string;
      amountPaid?: number;
      paymentStatus?: string;
      remarks?: string;
    },
  ) {
    return this.colleges.toggleModule(user, id, moduleKey, body.enabled, {
      activatedAt: body.activatedAt,
      expiresAt: body.expiresAt,
      amountPaid: body.amountPaid,
      paymentStatus: body.paymentStatus,
      remarks: body.remarks,
    });
  }

  @Get(':id/modules/history')
  getModuleHistory(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.colleges.getModuleHistory(user, id);
  }

  // ═══════════════════════════════════════════════════
  // ADMINS
  // ═══════════════════════════════════════════════════
  @Get(':id/admins')
  adminUsers(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.adminUsers(user, id);
  }

  @Post(':id/admin')
  createAdmin(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      name: string;
      email: string;
      password: string;
      role?: string;
    },
  ) {
    return this.colleges.createAdmin(user, id, body);
  }

  // ═══════════════════════════════════════════════════
  // PAYMENTS + ACTIVITY
  // ═══════════════════════════════════════════════════
  @Post(':id/admin/reset-password')
  @Roles('SUPER_ADMIN')
  resetAdminPassword(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ResetAdminPasswordDto,
  ) {
    return this.colleges.resetAdminPassword(user, id, dto);
  }
  @Get(':id/payments')
  payments(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.payments(user, id);
  }

  @Get(':id/activity')
  activity(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.activity(user, id);
  }

  // ═══════════════════════════════════════════════════
  // ANALYTICS
  // ═══════════════════════════════════════════════════
  @Get('analytics/overview')
  analyticsOverview(@CurrentUser() user: JwtUser) {
    return this.colleges.analyticsOverview(user);
  }

  @Get('analytics/top-colleges')
  topColleges(@CurrentUser() user: JwtUser) {
    return this.colleges.topColleges(user);
  }

  @Get('analytics/recent')
  recentRegistrations(@CurrentUser() user: JwtUser) {
    return this.colleges.recentRegistrations(user);
  }

  // ═══════════════════════════════════════════════════
  // DETAIL  (must be LAST so static routes above win)
  // ═══════════════════════════════════════════════════
  @Get(':id')
  getById(@Param('id') id: string) {
    return this.colleges.getById(id);
  }
}