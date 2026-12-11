import { Controller, Get, Query, UseGuards } from '@nestjs/common';
import { ChartsService } from './charts.service';
import { TimetableV3Service } from './timetable-v3.service';
import { HeatmapService } from './heatmap.service';
import { ComparisonService } from './comparison.service';
import { JwtAuthGuard } from '../../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../../common/guards/roles.guard';
import { Roles } from '../../../common/decorators/roles.decorator';
import { CurrentUser } from '../../../common/decorators/current-user.decorator';
import { JwtUser } from '../../../common/interfaces/jwt-user.interface';

@Controller('admin/analytics/v3')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN')
export class AnalyticsV3Controller {
  constructor(
    private charts: ChartsService,
    private timetable: TimetableV3Service,
    private heatmap: HeatmapService,
    private comparison: ComparisonService,
  ) {}

  // ── Charts ──
  @Get('charts/attendance-donut')
  attendanceDonut(@CurrentUser() u: JwtUser) { return this.charts.attendanceDonut(u); }

  @Get('charts/class-strength')
  classStrength(@CurrentUser() u: JwtUser) { return this.charts.classStrengthBar(u); }

  @Get('charts/class-attendance')
  classAttendance(@CurrentUser() u: JwtUser) { return this.charts.classAttendanceStacked(u); }

  @Get('charts/fee-status-donut')
  feeStatusDonut(@CurrentUser() u: JwtUser) { return this.charts.feeStatusDonut(u); }

  @Get('charts/fee-progress-ring')
  feeProgressRing(@CurrentUser() u: JwtUser) { return this.charts.feeProgressRing(u); }

  @Get('charts/attendance-trend')
  attendanceTrend(@CurrentUser() u: JwtUser) { return this.charts.attendanceTrendLine(u); }

  @Get('charts/fee-monthly')
  feeMonthly(@CurrentUser() u: JwtUser) { return this.charts.feeMonthlyLine(u); }

  @Get('charts/teacher-attendance')
  teacherAttendance(@CurrentUser() u: JwtUser) { return this.charts.teacherAttendanceBar(u); }

  @Get('charts/academic-results')
  academicResults(@CurrentUser() u: JwtUser) { return this.charts.academicResultsBar(u); }

  @Get('charts/admissions-funnel')
  admissionsFunnel(@CurrentUser() u: JwtUser) { return this.charts.admissionsFunnel(u); }

  // ── Timetable & operations (§6) ──
  @Get('operations/panel')
  operationsPanel(@CurrentUser() u: JwtUser) { return this.timetable.fullOperationsPanel(u); }

  // ── Heatmap (§15.3) ──
  @Get('heatmap/attendance')
  attendanceHeatmap(@CurrentUser() u: JwtUser) { return this.heatmap.attendanceHeatmap(u); }

  // ── Class comparison (§15.2) ──
  @Get('comparison/classes')
  compareClasses(
    @CurrentUser() u: JwtUser,
    @Query('ids') ids: string,
  ) {
    const list = (ids ?? '').split(',').filter(Boolean);
    return this.comparison.compareClasses(u, list);
  }
}