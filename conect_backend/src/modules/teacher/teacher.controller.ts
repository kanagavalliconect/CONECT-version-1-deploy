import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UseGuards,
  ForbiddenException,
} from '@nestjs/common';

import { TeacherService } from './teacher.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('teacher')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('TEACHER')
export class TeacherController {
  constructor(private readonly teacherService: TeacherService) {}

  @Get('dashboard')
  dashboard(@CurrentUser() user: JwtUser) {
    return this.teacherService.dashboard(user);
  }

  @Get('self-attendance')
  selfAttendance(@CurrentUser() user: JwtUser) {
    return this.teacherService.getSelfAttendance(user);
  }

  @Post('self-attendance')
  markSelfAttendance() {
    throw new ForbiddenException('Teacher attendance can only be marked by school administration.');
  }

  @Post('self-attendance/checkout')
  checkoutSelfAttendance() {
    throw new ForbiddenException('Teacher attendance can only be marked by school administration.');
  }


@Post('exams/:examId/subjects/:subjectId/submit')
submitExamSubject(
  @CurrentUser() user: JwtUser,
  @Param('examId') examId: string,
  @Param('subjectId') subjectId: string,
) {
  return this.teacherService.submitExamSubject(
    user,
    examId,
    subjectId,
  );
}


  @Get('profile')
  profile(@CurrentUser() user: JwtUser) {
    return this.teacherService.profile(user);
  }

  @Get('classes')
  classes(@CurrentUser() user: JwtUser) {
    return this.teacherService.classes(user);
  }

  @Get('subjects')
  subjects(@CurrentUser() user: JwtUser) {
    return this.teacherService.subjects(user);
  }

  @Get('timetable')
  timetable(
    @CurrentUser() user: JwtUser,
    @Query('dayOfWeek') dayOfWeek?: string,
  ) {
    return this.teacherService.timetable(user, dayOfWeek);
  }

  @Get('homework')
  homework(@CurrentUser() user: JwtUser) {
    return this.teacherService.homework(user);
  }

  @Post('homework')
  createHomework(
    @CurrentUser() user: JwtUser,
    @Body() body: any,
  ) {
    return this.teacherService.createHomework(user, body);
  }

  @Patch('homework/:id')
  updateHomework(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.teacherService.updateHomework(user, id, body);
  }

  @Delete('homework/:id')
  deleteHomework(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.teacherService.deleteHomework(user, id);
  }

  @Get('homework/:id/submissions')
  submissions(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.teacherService.submissions(user, id);
  }

  @Patch('submissions/:id/review')
  reviewSubmission(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.teacherService.reviewSubmission(user, id, body);
  }

  @Get('attendance')
  attendance(
    @CurrentUser() user: JwtUser,
    @Query('classRoomId') classRoomId: string,
    @Query('date') date: string,
    @Query('session') session?: string,
  ) {
    return this.teacherService.getAttendance(user, classRoomId, date, session);
  }

  @Post('attendance')
  markAttendance(
    @CurrentUser() user: JwtUser,
    @Body() body: any,
  ) {
    return this.teacherService.markAttendance(user, body);
  }

  @Get('attendance/history')
  attendanceHistory(
    @CurrentUser() user: JwtUser,
    @Query('classRoomId') classRoomId: string,
    @Query('month') month: string,
  ) {
    return this.teacherService.attendanceHistory(
      user,
      classRoomId,
      month,
    );
  }

  @Get('classes/:classRoomId/students')
classStudents(
  @CurrentUser() user: JwtUser,
  @Param('classRoomId') classRoomId: string,
) {
  return this.teacherService.classStudents(user, classRoomId);
}


  @Get('exams/:examId/review')
  classTeacherExamReview(
    @CurrentUser() user: JwtUser,
    @Param('examId') examId: string,
  ) {
    return this.teacherService.classTeacherExamReview(
      user,
      examId,
    );
  }

  @Post('exams/:examId/subjects/:subjectId/verify')
  classTeacherVerifySubject(
    @CurrentUser() user: JwtUser,
    @Param('examId') examId: string,
    @Param('subjectId') subjectId: string,
  ) {
    return this.teacherService.classTeacherVerifySubject(
      user,
      examId,
      subjectId,
    );
  }

  @Post('exams/:examId/subjects/:subjectId/return')
  classTeacherReturnSubject(
    @CurrentUser() user: JwtUser,
    @Param('examId') examId: string,
    @Param('subjectId') subjectId: string,
    @Body() body: { reason?: string },
  ) {
    return this.teacherService.classTeacherReturnSubject(
      user,
      examId,
      subjectId,
      body,
    );
  }



  @Get('exams/:examId')
  examDetail(
    @CurrentUser() user: JwtUser,
    @Param('examId') examId: string,
  ) {
    return this.teacherService.examDetail(user, examId);
  }

  @Post('exams/:examId/marks')
  enterExamMarks(
    @CurrentUser() user: JwtUser,
    @Param('examId') examId: string,
    @Body() body: any,
  ) {
    return this.teacherService.enterExamMarks(user, examId, body);
  }



  @Get('exams')
  exams(@CurrentUser() user: JwtUser) {
    return this.teacherService.exams(user);
  }
}
