
import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Put,
  Query,
  UseGuards,
  UsePipes,
  ValidationPipe,
  BadRequestException,
} from '@nestjs/common';

import { TimetableV3Service } from '../admin/analytics-v3/timetable-v3.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import {
  TimetableEntryDto,
  TimetableEntryUpdateDto,
  TimetablePlanDto,
  TimetableValidationDto,
} from './dto/timetable-plan.dto';

@Controller('admin/timetable')
@UseGuards(JwtAuthGuard, RolesGuard)
@UsePipes(new ValidationPipe({ transform: true, whitelist: true, forbidNonWhitelisted: true }))
@Roles('ADMIN', 'COLLEGE_ADMIN', 'SUPER_ADMIN')
export class TimetableController {
  constructor(
    private readonly timetableService: TimetableV3Service,
  ) {}

  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Query('classRoomId') classRoomId?: string,
    @Query('dayOfWeek') day?: string,
  ) {
    const dayOfWeek = day === undefined ? undefined : Number(day);

    if (
      dayOfWeek !== undefined &&
      (!Number.isInteger(dayOfWeek) || dayOfWeek < 1 || dayOfWeek > 7)
    ) {
      throw new BadRequestException('dayOfWeek must be between 1 and 7');
    }

    return this.timetableService.listTimetables(
      user,
      classRoomId,
      dayOfWeek,
    );
  }

  @Get('configuration')
  configuration(
    @CurrentUser() user: JwtUser,
    @Query('classRoomId') classRoomId: string,
    @Query('academicYear') academicYear?: string,
  ) {
    if (!classRoomId) throw new BadRequestException('classRoomId is required');
    return this.timetableService.timetableConfiguration(user, classRoomId, academicYear);
  }

  @Post('draft')
  saveDraft(@CurrentUser() user: JwtUser, @Body() body: TimetablePlanDto) {
    return this.timetableService.saveDraft(user, body);
  }

  @Post('publish')
  publish(@CurrentUser() user: JwtUser, @Body() body: TimetablePlanDto) {
    return this.timetableService.publishTimetable(user, body);
  }

  @Get('history/:classRoomId')
  history(
    @CurrentUser() user: JwtUser,
    @Param('classRoomId') classRoomId: string,
    @Query('academicYear') academicYear?: string,
  ) {
    return this.timetableService.timetablePlanHistory(user, classRoomId, academicYear);
  }

  @Get('published/class/:classRoomId')
  @Roles('ADMIN', 'COLLEGE_ADMIN', 'SUPER_ADMIN', 'TEACHER', 'COLLEGE_FACULTY', 'STUDENT', 'COLLEGE_STUDENT', 'PARENT')
  publishedClass(
    @CurrentUser() user: JwtUser,
    @Param('classRoomId') classRoomId: string,
    @Query('academicYear') academicYear?: string,
  ) {
    return this.timetableService.publishedClassTimetable(user, classRoomId, academicYear);
  }

  @Get('published/teacher')
  @Roles('TEACHER', 'COLLEGE_FACULTY', 'ADMIN', 'COLLEGE_ADMIN', 'SUPER_ADMIN')
  publishedTeacher(
    @CurrentUser() user: JwtUser,
    @Query('teacherId') teacherId?: string,
  ) {
    return this.timetableService.publishedTeacherTimetable(user, teacherId);
  }

  @Get('today')
  today(@CurrentUser() user: JwtUser) {
    return this.timetableService.todayTimetable(user);
  }

  @Get('unassigned')
  unassigned(@CurrentUser() user: JwtUser) {
    return this.timetableService.unassignedPeriodsToday(user);
  }

  @Get('classes-without-teacher')
  classesWithoutTeacher(@CurrentUser() user: JwtUser) {
    return this.timetableService.classesWithoutTeacher(user);
  }

  @Get('operations')
  operations(@CurrentUser() user: JwtUser) {
    return this.timetableService.fullOperationsPanel(user);
  }

  @Post()
  create(@CurrentUser() user: JwtUser, @Body() body: TimetableEntryDto) {
    return this.timetableService.createTimetable(user, body);
  }

  @Post('validate')
  validate(@CurrentUser() user: JwtUser, @Body() body: TimetableValidationDto) {
    return this.timetableService.validateEntry(user, body);
  }

  @Put(':id')
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: TimetableEntryUpdateDto,
  ) {
    return this.timetableService.updateTimetable(user, id, body);
  }

  @Delete(':id')
  remove(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.timetableService.deleteTimetable(user, id);
  }
}
