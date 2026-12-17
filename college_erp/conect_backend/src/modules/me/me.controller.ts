import { Body, Controller, Get, Patch, Param, Query, Post, UseGuards, HttpCode, HttpStatus, HttpException } from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { MeService } from './me.service';
import { LinkChildDto } from './dto/link-child.dto';

/**
 * Self-service endpoints for the authenticated user (any role).
 * Data is always scoped to the caller — used by the student panel.
 * `/me/parent/*` exposes a read-only, child-locked view for parent users.
 */
@Controller('me')
@UseGuards(JwtAuthGuard)
export class MeController {
  constructor(private me: MeService) {}

  @Get('dashboard')
  dashboard(@CurrentUser() user: JwtUser) {
    return this.me.dashboard(user);
  }

  @Get('timetable')
  timetable(@CurrentUser() user: JwtUser) {
    return this.me.timetable(user);
  }

  @Get('teachers')
  myTeachers(@CurrentUser() user: JwtUser) {
    return this.me.myTeachers(user);
  }

  @Get('attendance')
  attendance(@CurrentUser() user: JwtUser) {
    return this.me.myAttendance(user);
  }

  @Get('period-attendance')
  periodAttendance(@CurrentUser() user: JwtUser) {
    return this.me.myPeriodAttendance(user);
  }

  @Get('modules')
  modules(@CurrentUser() user: JwtUser) {
    return this.me.modules(user);
  }

  @Get('exams')
  exams(@CurrentUser() user: JwtUser) {
    return this.me.exams(user);
  }

  @Get('results')
  results(@CurrentUser() user: JwtUser) {
    return this.me.results(user);
  }

  // ── Parent (read-only, child-scoped) ──────────────────────────────

  @Get('parent/dashboard')
  parentDashboard(@CurrentUser() user: JwtUser) {
    return this.me.parentDashboard(user);
  }

  @Post('parent/link-child')
  @HttpCode(HttpStatus.OK)
  linkChild(
    @CurrentUser() user: JwtUser,
    @Body() dto: LinkChildDto,
  ) {
    try {
      return this.me.linkChild(
        dto.studentId,
        dto.parentEmail,
        dto.parentPassword,
        dto.relation,
        user.collegeId,
      );
    } catch (e: any) {
      throw new HttpException(e.message || 'Server error', HttpStatus.BAD_REQUEST);
    }
  }

  @Get('parent/exams')
  parentExams(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.me.parentExams(user, childId);
  }

  @Get('parent/results')
  parentResults(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.me.parentResults(user, childId);
  }

  @Get('parent/homework')
  parentHomework(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.me.parentHomework(user, childId);
  }

  @Get('parent/attendance')
  parentAttendance(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.me.parentAttendance(user, childId);
  }

  @Get('parent/period-attendance')
  parentPeriodAttendance(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.me.parentPeriodAttendance(user, childId);
  }

  @Get('parent/fees')
  parentFees(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.me.parentFees(user, childId);
  }

  @Get('parent/subjects')
  parentSubjects(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.me.parentSubjects(user, childId);
  }

  @Get('parent/notifications')
  parentNotifications(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.me.parentNotifications(user, childId);
  }

  @Get('parent/unread-count')
  parentUnreadCount(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.me.parentUnreadCount(user, childId);
  }

  @Patch('parent/notifications/read-all')
  parentMarkAllRead(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.me.parentMarkAllRead(user, childId);
  }

  @Patch('parent/notifications/:id/read')
  parentMarkRead(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('childId') childId?: string,
  ) {
    return this.me.parentMarkRead(user, id, childId);
  }

  // ── Public (no college) ──────────────────────────────────────
  @Get('public/notifications')
  publicNotifications(@CurrentUser() user: JwtUser) {
    return this.me.publicNotifications(user);
  }

  @Get('public/unread-count')
  publicUnreadCount(@CurrentUser() user: JwtUser) {
    return this.me.publicUnreadCount(user);
  }

  @Patch('public/notifications/read-all')
  publicMarkAllRead(@CurrentUser() user: JwtUser) {
    return this.me.publicMarkAllRead(user);
  }

  @Patch('public/notifications/:id/read')
  publicMarkRead(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.me.publicMarkRead(user, id);
  }
}
