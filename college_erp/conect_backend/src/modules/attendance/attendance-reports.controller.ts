import { Controller, Get, Param, Query, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { AttendanceReportsService } from './attendance-reports.service';

interface ReportQuery {
  courseOfferingId?: string;
  semesterId?: string;
  departmentId?: string;
  subjectId?: string;
  academicYearId?: string;
  date?: string;
  from?: string;
  to?: string;
}

@Controller('colleges/:collegeId/attendance/reports')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
export class AttendanceReportsController {
  constructor(private readonly reports: AttendanceReportsService) {}

  @Get('summary')
  summary(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.summary(user, collegeId, q);
  }

  @Get('daily')
  daily(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.daily(user, collegeId, q);
  }

  @Get('monthly')
  monthly(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.monthly(user, collegeId, q);
  }

  @Get('student-wise')
  studentWise(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.studentWise(user, collegeId, q);
  }

  @Get('department-wise')
  departmentWise(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.departmentWise(user, collegeId, q);
  }

  @Get('course-semester-wise')
  courseSemesterWise(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.courseSemesterWise(user, collegeId, q);
  }

  @Get('subject-wise')
  subjectWise(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.subjectWise(user, collegeId, q);
  }

  @Get('shortage')
  shortage(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.shortage(user, collegeId, q);
  }

  @Get('absent')
  absent(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.absent(user, collegeId, q);
  }

  @Get('staff')
  staff(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.staff(user, collegeId, q);
  }

  @Get('leave-od')
  leaveOd(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() q: ReportQuery,
  ) {
    return this.reports.leaveOd(user, collegeId, q);
  }
}