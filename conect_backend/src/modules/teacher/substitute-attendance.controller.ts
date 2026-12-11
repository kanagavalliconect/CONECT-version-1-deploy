import { Body, Controller, Get, Param, Post, Query, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { SubstituteAttendanceService } from '../substitute-attendance/substitute-attendance.service';

@Controller('teacher/substitute-attendance')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('TEACHER')
export class TeacherSubstituteAttendanceController {
  constructor(private readonly substitutes: SubstituteAttendanceService) {}

  @Get()
  assignments(@CurrentUser() user: JwtUser, @Query('date') date?: string) {
    return this.substitutes.teacherAssignments(user, date);
  }

  @Get(':assignmentId/students')
  students(@CurrentUser() user: JwtUser, @Param('assignmentId') id: string) {
    return this.substitutes.roster(user, id);
  }

  @Post(':assignmentId/mark')
  mark(
    @CurrentUser() user: JwtUser,
    @Param('assignmentId') id: string,
    @Body() body: { records: Array<{ studentId: string; status: string }> },
  ) {
    return this.substitutes.mark(user, id, body?.records);
  }
}
