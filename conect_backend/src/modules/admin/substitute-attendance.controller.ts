import { Body, Controller, Get, Post, Query, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { SubstituteAttendanceService } from '../substitute-attendance/substitute-attendance.service';

@Controller('admin/attendance/substitutes')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class AdminSubstituteAttendanceController {
  constructor(private readonly substitutes: SubstituteAttendanceService) {}

  @Get()
  assignments(@CurrentUser() user: JwtUser, @Query('date') date?: string) {
    return this.substitutes.adminAssignments(user, date);
  }

  @Get('available')
  available(
    @CurrentUser() user: JwtUser,
    @Query('classRoomId') classRoomId: string,
    @Query('date') date?: string,
  ) {
    return this.substitutes.availableTeachers(user, classRoomId, date);
  }

  @Post()
  assign(
    @CurrentUser() user: JwtUser,
    @Body() body: { classRoomId: string; substituteTeacherProfileId: string; date?: string },
  ) {
    return this.substitutes.assign(user, body);
  }
}
