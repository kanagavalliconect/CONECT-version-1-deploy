import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { AttendanceService } from './attendance.service';
import {
  MarkDailyDto,
  MarkPeriodDto,
  SaveAttendanceSettingsDto,
} from './dto/attendance.dto';

@Controller('colleges/:collegeId/attendance')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
export class AttendanceController {
  constructor(private readonly attendance: AttendanceService) {}

  // ── Daily ────────────────────────────────────────────────
  @Get('daily')
  getDaily(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('courseOfferingId') courseOfferingId: string,
    @Query('semesterId') semesterId: string,
    @Query('date') date: string,
  ) {
    return this.attendance.getDaily(
      user,
      courseOfferingId,
      semesterId,
      date,
      collegeId,
    );
  }

  @Post('daily')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  markDaily(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: MarkDailyDto,
  ) {
    return this.attendance.markDaily(user, dto, collegeId);
  }

  @Get('stats')
  getStats(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('courseOfferingId') courseOfferingId: string,
    @Query('semesterId') semesterId: string,
    @Query('date') date: string,
  ) {
    return this.attendance.getStats(
      user,
      courseOfferingId,
      semesterId,
      date,
      collegeId,
    );
  }

  @Get('overall-stats')
  getOverallStats(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('date') date: string,
  ) {
    return this.attendance.getOverallStats(user, date, collegeId);
  }

  // ── Period ───────────────────────────────────────────────
  @Get('period')
  getPeriod(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('courseOfferingId') courseOfferingId: string,
    @Query('semesterId') semesterId: string,
    @Query('subjectId') subjectId: string,
    @Query('date') date: string,
    @Query('period') period: string,
  ) {
    return this.attendance.getPeriod(
      user,
      courseOfferingId,
      semesterId,
      subjectId,
      date,
      Number(period),
      collegeId,
    );
  }

  @Post('period')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  markPeriod(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: MarkPeriodDto,
  ) {
    return this.attendance.markPeriod(user, dto, collegeId);
  }

  // ── Student history ──────────────────────────────────────
  @Get('student/:studentId')
  getStudentHistory(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Param('studentId') studentId: string,
    @Query('from') from?: string,
    @Query('to') to?: string,
  ) {
    return this.attendance.getStudentHistory(
      user,
      studentId,
      from,
      to,
      collegeId,
    );
  }

  // ── Shortage ─────────────────────────────────────────────
  @Get('shortage')
  getShortage(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('courseOfferingId') courseOfferingId: string,
    @Query('semesterId') semesterId: string,
  ) {
    return this.attendance.getShortage(
      user,
      courseOfferingId,
      semesterId,
      collegeId,
    );
  }

  // ── Settings ─────────────────────────────────────────────
  @Get('settings')
  getSettings(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
  ) {
    return this.attendance.getSettings(user, collegeId);
  }

  @Put('settings')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  saveSettings(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: SaveAttendanceSettingsDto,
  ) {
    return this.attendance.saveSettings(user, dto, collegeId);
  }
}
