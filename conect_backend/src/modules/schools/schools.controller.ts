import {
  Body,
  Controller,
  Get,
  Patch,
  Param,
  Post,
  Put,
  Query,
  UseGuards,
  ForbiddenException,
} from '@nestjs/common';
import { SchoolsService } from './schools.service';
import { CreateSchoolDto } from './dto/create-school.dto';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { r2Storage } from '../feeds/r2-storage.service';

@Controller('schools')
@UseGuards(JwtAuthGuard, RolesGuard)
export class SchoolsController {
  constructor(private readonly schoolsService: SchoolsService) {}

  @Get('super-admin/stats')
  @Roles('SUPER_ADMIN')
  getSuperAdminStats() {
    return this.schoolsService.getSubscriptionStats();
  }

  @Get('super-admin/users')
  @Roles('SUPER_ADMIN')
  getPlatformUsers() {
    return this.schoolsService.getAllPlatformUsers();
  }

  @Get('super-admin/analytics')
  @Roles('SUPER_ADMIN')
  getPlatformAnalytics() {
    return this.schoolsService.getPlatformAnalytics();
  }

  @Get('super-admin/all')
  @Roles('SUPER_ADMIN')
  getAllForSuperAdmin() {
    return this.schoolsService.findAllInstitutions();
  }

  @Get('generate-code')
  @Roles('SUPER_ADMIN')
  generateCode() {
    return this.schoolsService.generateCode();
  }

  @Get('check-code')
  @Roles('SUPER_ADMIN')
  checkCode(@Query('code') code: string) {
    return this.schoolsService.checkCode(code);
  }

  @Get('check-admin-email')
  @Roles('SUPER_ADMIN')
  checkAdminEmail(@Query('email') email: string) {
    return this.schoolsService.checkAdminEmail(email);
  }

  @Get('stats')
  @Roles('SUPER_ADMIN')
  stats(@CurrentUser() user: JwtUser) {
    return this.schoolsService.stats(user);
  }

  @Get('modules/catalog')
  @Roles('SUPER_ADMIN')
  getModuleCatalog() {
    return this.schoolsService.getModuleCatalog();
  }

  @Post('modules/:key/price')
  @Roles('SUPER_ADMIN')
  updateModulePrice(
    @Param('key') key: string,
    @Body() body: { price: number },
  ) {
    return this.schoolsService.updateModulePrice(key, body.price);
  }

  @Post('subscriptions/plans/:name/price')
  @Roles('SUPER_ADMIN')
  updatePlanPrice(
    @Param('name') name: string,
    @Body() body: { price: number },
  ) {
    return this.schoolsService.updatePlanPrice(name, body.price);
  }

    // ─── Per-School Analytics (for School Admin Dashboard) ───
  @Get(':id/analytics/fee-collection')
  @Roles('ADMIN', 'SUPER_ADMIN')
  async schoolFeeCollection(
    @CurrentUser() user: JwtUser,
    @Param('id') schoolId: string,
  ) {
    if (user.role === 'ADMIN' && user.schoolId !== schoolId) {
      throw new ForbiddenException('Not your school');
    }
    return this.schoolsService.schoolFeeCollection(schoolId);
  }

  @Get(':id/analytics/attendance-trend')
  @Roles('ADMIN', 'SUPER_ADMIN')
  async schoolAttendanceTrend(
    @CurrentUser() user: JwtUser,
    @Param('id') schoolId: string,
  ) {
    if (user.role === 'ADMIN' && user.schoolId !== schoolId) {
      throw new ForbiddenException('Not your school');
    }
    return this.schoolsService.schoolAttendanceTrend(schoolId);
  }

  @Get(':id/analytics/fee-status')
  @Roles('ADMIN', 'SUPER_ADMIN')
  async schoolFeeStatus(
    @CurrentUser() user: JwtUser,
    @Param('id') schoolId: string,
  ) {
    if (user.role === 'ADMIN' && user.schoolId !== schoolId) {
      throw new ForbiddenException('Not your school');
    }
    return this.schoolsService.schoolFeeStatus(schoolId);
  }

  @Get('admin/payments')
  @Roles('SUPER_ADMIN')
  getAllPayments() {
    return this.schoolsService.getAllPayments();
  }

  @Get('simple-list')
  @Roles('SUPER_ADMIN')
  async simpleList() {
    return this.schoolsService.simpleList();
  }

 

  @Get('analytics/overview')
  @Roles('SUPER_ADMIN')
  analyticsOverview(@CurrentUser() user: JwtUser) {
    return this.schoolsService.analyticsOverview(user);
  }

  @Get('analytics/revenue')
  @Roles('SUPER_ADMIN')
  revenueByPlan(@CurrentUser() user: JwtUser) {
    return this.schoolsService.revenueByPlan(user);
  }

  @Get('analytics/growth')
  @Roles('SUPER_ADMIN')
  growthByMonth(@CurrentUser() user: JwtUser) {
    return this.schoolsService.growthByMonth(user);
  }

  @Get('analytics/modules')
  @Roles('SUPER_ADMIN')
  moduleAdoption(@CurrentUser() user: JwtUser) {
    return this.schoolsService.moduleAdoption(user);
  }

  @Get('analytics/top-schools')
  @Roles('SUPER_ADMIN')
  topSchools(@CurrentUser() user: JwtUser) {
    return this.schoolsService.topSchools(user);
  }

  @Get('analytics/recent')
  @Roles('SUPER_ADMIN')
  recentRegistrations(@CurrentUser() user: JwtUser) {
    return this.schoolsService.recentRegistrations(user);
  }

  @Get('analytics/trends')
  @Roles('SUPER_ADMIN')
  realTrends(@CurrentUser() user: JwtUser) {
    return this.schoolsService.realTrends(user);
  }

  @Get('analytics/weekly-insights')
  @Roles('SUPER_ADMIN')
  weeklyInsights(@CurrentUser() user: JwtUser) {
    return this.schoolsService.weeklyInsights(user);
  }

  @Get()
  @Roles('SUPER_ADMIN')
  list() {
    return this.schoolsService.list();
  }

  @Post('draft')
  @Roles('SUPER_ADMIN')
  async saveDraft(@CurrentUser() user: JwtUser, @Body() body: Partial<CreateSchoolDto>) {
    return this.schoolsService.saveDraft(user, await this.moveSchoolImagesToR2(user.id, body));
  }

  @Post()
  @Roles('SUPER_ADMIN')
  async create(@CurrentUser() user: JwtUser, @Body() dto: CreateSchoolDto) {
    return this.schoolsService.create(user, await this.moveSchoolImagesToR2(user.id, dto));
  }

  @Get(':id/admin-profile')
  getAdminProfile(
    @CurrentUser() user: JwtUser,
    @Param('id') schoolId: string,
  ) {
    return this.schoolsService.getAdminProfile(user, schoolId);
  }

  @Get(':id/theme')
  @Roles('ADMIN', 'TEACHER', 'STUDENT', 'PARENT', 'STAFF', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY', 'COLLEGE_STUDENT', 'SUPER_ADMIN')
  getTheme(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.schoolsService.getTheme(user, id);
  }

  @Put(':id/theme')
  @Roles('SUPER_ADMIN')
  updateTheme(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.schoolsService.updateTheme(user, id, body);
  }

  @Post(':id/theme/reset')
  @Roles('SUPER_ADMIN')
  resetTheme(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.schoolsService.resetTheme(user, id);
  }

  @Post(':id/status')
  @Roles('SUPER_ADMIN')
  updateStatus(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: { status: string },
  ) {
    return this.schoolsService.updateStatus(user, id, body.status);
  }

  @Post(':id/modules')
  @Roles('SUPER_ADMIN')
  updateModules(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: { modules: { moduleKey: string; enabled: boolean }[] },
  ) {
    return this.schoolsService.updateModules(user, id, body.modules);
  }

  @Get(':id/admins')
  @Roles('SUPER_ADMIN')
  adminUsers(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.schoolsService.adminUsers(user, id);
  }

  @Post(':id/admin/:userId/status')
  @Roles('SUPER_ADMIN')
  updateAdminStatus(
    @CurrentUser() user: JwtUser,
    @Param('id') schoolId: string,
    @Param('userId') userId: string,
    @Body() body: { active: boolean },
  ) {
    return this.schoolsService.updateAdminStatus(user, schoolId, userId, body.active);
  }

  @Put(':id/admin/:userId')
@Roles('SUPER_ADMIN')
updateAdminDetails(
  @CurrentUser() user: JwtUser,
  @Param('id') schoolId: string,
  @Param('userId') userId: string,
  @Body() body: {
    name?: string;
    email?: string;
    phone?: string;
  },
) {
  return this.schoolsService.updateAdminDetails(
    user,
    schoolId,
    userId,
    body,
  );
}



  @Post(':id/admin/:userId/resend-invite')
  @Roles('SUPER_ADMIN')
  resendAdminInvite(
    @CurrentUser() user: JwtUser,
    @Param('id') schoolId: string,
    @Param('userId') userId: string,
  ) {
    return this.schoolsService.resendAdminInvite(user, schoolId, userId);
  }

  @Get(':id/modules')
  @Roles('SUPER_ADMIN')
  getSchoolModules(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.schoolsService.getSchoolModules(user, id);
  }

  @Post(':id/modules/:moduleKey/toggle')
  @Roles('SUPER_ADMIN')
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
    return this.schoolsService.toggleModule(user, id, moduleKey, body.enabled, {
      activatedAt: body.activatedAt,
      expiresAt: body.expiresAt,
      amountPaid: body.amountPaid,
      paymentStatus: body.paymentStatus,
      remarks: body.remarks,
    });
  }

  @Get(':id/modules/history')
  @Roles('SUPER_ADMIN')
  getModuleHistory(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.schoolsService.getModuleHistory(user, id);
  }

  @Post(':id/subscription')
  @Roles('SUPER_ADMIN')
  updateSubscription(
    @Param('id') id: string,
    @Body()
    body: {
      subscriptionPlan: string;
      subscriptionStart?: string;
      subscriptionEnd?: string;
    },
  ) {
    return this.schoolsService.updateSubscription(id, body);
  }

  @Patch(':id/basic-info')
  @Roles('SUPER_ADMIN')
  async updateBasicInfo(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      name?: string;
      code?: string;
      type?: string;
      board?: string | null;
      establishedYear?: number | null;
      description?: string | null;
      website?: string | null;
      logoUrl?: string | null;
      bannerUrl?: string | null;
    },
  ) {
    const logoUrl = body.logoUrl?.startsWith('data:')
      ? await r2Storage.uploadDataUri(body.logoUrl, user.id, 'school-branding', 'logo')
      : body.logoUrl;
    const bannerUrl = body.bannerUrl?.startsWith('data:')
      ? await r2Storage.uploadDataUri(body.bannerUrl, user.id, 'school-branding', 'banner')
      : body.bannerUrl;
    return this.schoolsService.updateBasicInfo(user, id, { ...body, logoUrl, bannerUrl });
  }

  private async moveSchoolImagesToR2<T extends { logoUrl?: string; bannerUrl?: string }>(ownerId: string, body: T): Promise<T> {
    const logoUrl = body.logoUrl?.startsWith('data:')
      ? await r2Storage.uploadDataUri(body.logoUrl, ownerId, 'school-branding', 'logo')
      : body.logoUrl;
    const bannerUrl = body.bannerUrl?.startsWith('data:')
      ? await r2Storage.uploadDataUri(body.bannerUrl, ownerId, 'school-branding', 'banner')
      : body.bannerUrl;
    return { ...body, logoUrl, bannerUrl };
  }

  @Get(':id')
  @Roles('SUPER_ADMIN')
  getById(@Param('id') id: string) {
    return this.schoolsService.getById(id);
  }
}
