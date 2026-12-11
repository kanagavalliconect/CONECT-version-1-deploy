import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../../common/guards/roles.guard';
import { Roles } from '../../../common/decorators/roles.decorator';
import { ReportsService } from './reports.service';

@Controller('admin/reports')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN')
export class ReportsController {
  constructor(private readonly svc: ReportsService) {}

  @Get('overview') overview() { return this.svc.overview(); }
  @Get('registration-trend')
  registrationTrend(@Query('months') m = '12') { return this.svc.registrationTrend(Number(m)); }
  @Get('users-by-role') usersByRole() { return this.svc.usersByRole(); }
  @Get('fee-collection')
  feeCollection(@Query('months') m = '6') { return this.svc.feeCollection(Number(m)); }
  @Get('attendance-trend')
  attendanceTrend(@Query('days') d = '30') { return this.svc.attendanceTrend(Number(d)); }
  @Get('schools') schools() { return this.svc.schoolsBreakdown(); }
  @Get('fee-status') feeStatus() { return this.svc.feeStatus(); }
}
