
import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';

import { SubjectsService } from './subjects.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class SubjectsController {
  constructor(private readonly subjectsService: SubjectsService) {}

  // List all subjects in the current school
  @Get('subjects')
  list(@CurrentUser() user: JwtUser, @Query('search') search?: string) {
    return this.subjectsService.list(user, search);
  }

  // Create a subject
  @Post('subjects')
  create(@CurrentUser() user: JwtUser, @Body() body: any) {
    return this.subjectsService.create(user, body);
  }

  // Update subject details or active status
  @Patch('subjects/:subjectId')
  update(
    @CurrentUser() user: JwtUser,
    @Param('subjectId') subjectId: string,
    @Body() body: any,
  ) {
    return this.subjectsService.update(user, subjectId, body);
  }

  // List subjects assigned to a class
  @Get('classes/:classRoomId/subjects')
  getClassSubjects(
    @CurrentUser() user: JwtUser,
    @Param('classRoomId') classRoomId: string,
  ) {
    return this.subjectsService.getClassSubjects(user, classRoomId);
  }

  // Assign subjects and optional teachers to a class
  @Post('classes/:classRoomId/subjects')
  assignClassSubjects(
    @CurrentUser() user: JwtUser,
    @Param('classRoomId') classRoomId: string,
    @Body() body: any,
  ) {
    return this.subjectsService.assignClassSubjects(
      user,
      classRoomId,
      body,
    );
  }

  // Change or remove the teacher assigned to a class subject
  @Patch('classes/:classRoomId/subjects/:subjectId/teacher')
  assignTeacher(
    @CurrentUser() user: JwtUser,
    @Param('classRoomId') classRoomId: string,
    @Param('subjectId') subjectId: string,
    @Body() body: { teacherProfileId: string | null },
  ) {
    return this.subjectsService.assignTeacher(
      user,
      classRoomId,
      subjectId,
      body,
    );
  }

  // Activate or deactivate a class-subject mapping
  @Patch('classes/:classRoomId/subjects/:subjectId/status')
  updateClassSubjectStatus(
    @CurrentUser() user: JwtUser,
    @Param('classRoomId') classRoomId: string,
    @Param('subjectId') subjectId: string,
    @Body() body: { isActive: boolean },
  ) {
    return this.subjectsService.updateClassSubjectStatus(
      user,
      classRoomId,
      subjectId,
      body,
    );
  }

  // List eligible teachers for a class and subject
  @Get('classes/:classRoomId/subjects/:subjectId/teachers')
  getEligibleTeachers(
    @CurrentUser() user: JwtUser,
    @Param('classRoomId') classRoomId: string,
    @Param('subjectId') subjectId: string,
  ) {
    return this.subjectsService.getEligibleTeachers(
      user,
      classRoomId,
      subjectId,
    );
  }
}
