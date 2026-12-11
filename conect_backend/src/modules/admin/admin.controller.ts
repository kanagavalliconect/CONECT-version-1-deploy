import {
  Controller,
  Get,
  UseGuards,
  Param,
  Query,
  Body,
  Patch,
} from '@nestjs/common';
import { AdminService } from './admin.service';
import { AdminAnalyticsV3Service } from './admin-analytics-v3.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { DashboardV3QueryDto } from './dto/dashboard-v3-query.dto';


@Controller('admin')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class AdminController {
  constructor(
    private admin: AdminService,
    private analyticsV3: AdminAnalyticsV3Service,
  ) {}

  // ═══════════════════════════════════════════════════
  // EXISTING — DO NOT MODIFY
  // ═══════════════════════════════════════════════════
  @Get('dashboard/v2')
  dashboardV2(
    @CurrentUser() user: JwtUser,
    @Query('range') range = 'today',
    @Query('from') from?: string,
    @Query('to') to?: string,
  ) {
    return this.admin.dashboardV2(user, range, from, to);
  }

  // ADMIN: List homework assignments for this school.
@Get('homework')
getAdminHomework(@CurrentUser() user: JwtUser) {
  return this.admin.getAdminHomework(user);
}

// ADMIN: List submissions for one assignment.
@Get('homework/:id/submissions')
getAdminHomeworkSubmissions(
  @CurrentUser() user: JwtUser,
  @Param('id') id: string,
) {
  return this.admin.getAdminHomeworkSubmissions(user, id);
}

// ADMIN: Review a student submission.
@Patch('homework/submissions/:id/review')
reviewAdminHomeworkSubmission(
  @CurrentUser() user: JwtUser,
  @Param('id') id: string,
  @Body() body: any,
) {
  return this.admin.reviewAdminHomeworkSubmission(user, id, body);
}

  @Get('dashboard')
  dashboard(@CurrentUser() user: JwtUser) {
    return this.admin.dashboard(user);
  }

  @Get('analytics/alerts')
  smartAlerts(@CurrentUser() user: JwtUser) {
    return this.admin.smartAlerts(user);
  }

  @Get('analytics/class-wise')
  classWiseAnalytics(@CurrentUser() user: JwtUser) {
    return this.admin.classWiseAnalytics(user);
  }

  @Get('analytics/academic')
  academicAnalytics(@CurrentUser() user: JwtUser) {
    return this.admin.academicAnalytics(user);
  }

  @Get('analytics/fees')
  feeAnalytics(@CurrentUser() user: JwtUser) {
    return this.admin.feeAnalytics(user);
  }

  @Get('classes')
getAdminClasses(@CurrentUser() user: JwtUser) {
  return this.admin.getAdminClasses(user);
}

  @Get('analytics/fee-installments/:feeId')
  feeInstallments(@CurrentUser() user: JwtUser, @Param('feeId') feeId: string) {
    return this.admin.feeInstallments(user, feeId);
  }

  @Get('analytics/teacher-attendance')
  teacherAttendance(@CurrentUser() user: JwtUser) {
    return this.admin.teacherAttendanceAnalytics(user);
  }

  // ═══════════════════════════════════════════════════
  // V3 — NEW (real data, distinct-count, holiday-aware)
  // Institution Admin only — never used by Super Admin UI.
  // ═══════════════════════════════════════════════════

  @Get('analytics/v3/dashboard')
  dashboardV3(
    @CurrentUser() user: JwtUser,
    @Query() query: DashboardV3QueryDto,
  ) {
    return this.analyticsV3.dashboard(user, query);
  }

  @Get('analytics/v3/class-wise')
  classWiseV3(
    @CurrentUser() user: JwtUser,
    @Query() query: DashboardV3QueryDto,
  ) {
    return this.analyticsV3.classWise(user, query);
  }

  @Get('analytics/v3/fees/class-wise')
  classWiseFeesV3(
    @CurrentUser() user: JwtUser,
    @Query() query: DashboardV3QueryDto,
  ) {
    return this.analyticsV3.classWiseFees(user, query);
  }

  @Get('analytics/v3/teachers/summary')
  teachersSummaryV3(
    @CurrentUser() user: JwtUser,
    @Query() query: DashboardV3QueryDto,
  ) {
    return this.analyticsV3.teachersSummary(user, query);
  }

  @Get('analytics/v3/academic/overview')
  academicOverviewV3(
    @CurrentUser() user: JwtUser,
    @Query() query: DashboardV3QueryDto,
  ) {
    return this.analyticsV3.academicOverview(user, query);
  }

  @Get('analytics/v3/admissions/overview')
  admissionsOverviewV3(
    @CurrentUser() user: JwtUser,
    @Query() query: DashboardV3QueryDto,
  ) {
    return this.analyticsV3.admissionsOverview(user, query);
  }
}