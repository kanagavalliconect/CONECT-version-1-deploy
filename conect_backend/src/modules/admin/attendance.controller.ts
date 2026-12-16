import {
  Body, Controller, Get, Param, Post, Put, Query, UseGuards,
} from '@nestjs/common';
import { AttendanceService } from './attendance.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/attendance')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class AttendanceController {
  constructor(private attendance: AttendanceService) {}

  @Get('dashboard')
  dashboard(@CurrentUser() u: JwtUser) {
    return this.attendance.dashboard(u);
  }

  @Get('teachers')
  teacherRecords(
    @CurrentUser() u: JwtUser,
    @Query('date') date?: string,
    @Query('teacherId') teacherId?: string,
    @Query('department') department?: string,
    @Query('session') session?: string,
  ) {
    return this.attendance.teacherAttendanceRecords(u, { date, teacherId, department, session });
  }

  @Put('teachers/mark')
  markTeacher(
    @CurrentUser() u: JwtUser,
    @Body()
    body: {
      teacherId: string;
      date: string;
      session?: string;
      status: string;
      note?: string;
    },
  ) {
    return this.attendance.markTeacherAttendance(u, body);
  }

  @Put('teachers/late-cutoff')
  updateTeacherLateCutoff(@CurrentUser() u: JwtUser, @Body() body: { lateAfter: string }) {
    return this.attendance.setTeacherAttendanceLateAfter(u, body?.lateAfter ?? '');
  }

  @Get('daily')
  daily(
    @CurrentUser() u: JwtUser,
    @Query('classRoomId') classRoomId: string,
    @Query('date') date: string,
    @Query('session') session?: string,
  ) {
    return this.attendance.dailyForClass(u, classRoomId, date, session);
  }

  @Post('daily')
  markDaily(@CurrentUser() u: JwtUser, @Body() body: any) {
    return this.attendance.markDaily(u, body);
  }

  @Get('monthly')
  monthly(
    @CurrentUser() u: JwtUser,
    @Query('classRoomId') classRoomId: string,
    @Query('month') month: string, // "2026-11"
  ) {
    return this.attendance.monthlyReport(u, classRoomId, month);
  }

  @Get('corrections')
  corrections(@CurrentUser() u: JwtUser) {
    return this.attendance.corrections(u);
  }

  @Post('corrections/:id')
  correct(
    @CurrentUser() u: JwtUser,
    @Param('id') id: string,
    @Body() body: { status: string; note?: string },
  ) {
    return this.attendance.correct(u, id, body);
  }
}
