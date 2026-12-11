
import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Put,
  Patch,
  Query,
  UseGuards,
} from '@nestjs/common';

import { ExamsService } from './exams.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/exams')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN', 'COLLEGE_ADMIN')
export class ExamsController {
  constructor(private readonly exams: ExamsService) {}

  // LIST ALL EXAMS
  // GET /admin/exams
  @Get()
  list(@CurrentUser() user: JwtUser) {
    return this.exams.list(user);
  }

  // CREATE EXAM
  // POST /admin/exams
  @Post()
  create(@CurrentUser() user: JwtUser, @Body() body: any) {
    return this.exams.create(user, body);
  }

  // LIST EXAM CLASSES
  // GET /admin/exams/:id/classes
  @Get(':id/classes')
  listClasses(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.exams.listClasses(user, id);
  }

  // CLASS DETAIL
  // GET /admin/exams/:id/classes/:classRoomId
  @Get(':id/classes/:classRoomId')
  classDetail(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('classRoomId') classRoomId: string,
  ) {
    return this.exams.classDetail(user, id, classRoomId);
  }

  // LEGACY EXAM DETAIL
  // GET /admin/exams/:id?classRoomId=...
  @Get(':id')
  detail(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('classRoomId') classRoomId?: string,
  ) {
    return this.exams.detail(user, id, classRoomId);
  }

  // UPDATE EXAM
  // PUT /admin/exams/:id
  @Put(':id')
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.exams.update(user, id, body);
  }

  // CONFIGURE CLASS SUBJECTS
  // POST /admin/exams/:id/subjects
  @Post(':id/subjects')
  configureSubjects(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.exams.configureSubjects(user, id, body);
  }

  // ASSIGN SUBJECT TEACHER
  // PATCH /admin/exams/:id/subjects/:subjectId/teacher
  @Patch(':id/subjects/:subjectId/teacher')
  assignSubjectTeacher(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('subjectId') subjectId: string,
    @Body() body: { teacherId: string | null },
  ) {
    return this.exams.assignSubjectTeacher(
      user,
      id,
      subjectId,
      body,
    );
  }

  // ENTER MARKS
  // POST /admin/exams/:id/marks
  @Post(':id/marks')
  enterMarks(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.exams.enterMarks(user, id, body);
  }

  // SUBMIT SUBJECT FOR VERIFICATION
  // POST /admin/exams/:id/subjects/:subjectId/submit
  @Post(':id/subjects/:subjectId/submit')
  submitSubjectForVerification(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('subjectId') subjectId: string,
  ) {
    return this.exams.submitSubjectForVerification(
      user,
      id,
      subjectId,
    );
  }

  // VERIFY SUBJECT
  // POST /admin/exams/:id/subjects/:subjectId/verify
  @Post(':id/subjects/:subjectId/verify')
  verifySubject(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('subjectId') subjectId: string,
  ) {
    return this.exams.verifySubject(user, id, subjectId);
  }

  // RETURN SUBJECT
  // POST /admin/exams/:id/subjects/:subjectId/return
  @Post(':id/subjects/:subjectId/return')
  returnSubject(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('subjectId') subjectId: string,
    @Body() body: { reason?: string },
  ) {
    return this.exams.returnSubject(
      user,
      id,
      subjectId,
      body,
    );
  }

  // ADMIN REVIEW
  // GET /admin/exams/:id/review?classRoomId=...
  @Get(':id/review')
  adminExamReview(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('classRoomId') classRoomId?: string,
  ) {
    return this.exams.adminExamReview(
      user,
      id,
      classRoomId,
    );
  }

  // PUBLISH CLASS
  // POST /admin/exams/:id/classes/:classRoomId/publish
  @Post(':id/classes/:classRoomId/publish')
  publishClass(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('classRoomId') classRoomId: string,
  ) {
    return this.exams.publishClass(
      user,
      id,
      classRoomId,
    );
  }

  // UNPUBLISH CLASS
  // POST /admin/exams/:id/classes/:classRoomId/unpublish
  @Post(':id/classes/:classRoomId/unpublish')
  unpublishClass(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('classRoomId') classRoomId: string,
  ) {
    return this.exams.unpublishClass(
      user,
      id,
      classRoomId,
    );
  }

  // LEGACY PUBLISH
  // POST /admin/exams/:id/publish
  @Post(':id/publish')
  publish(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.exams.publish(user, id);
  }

  // LEGACY UNPUBLISH
  // POST /admin/exams/:id/unpublish
  @Post(':id/unpublish')
  unpublish(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.exams.unpublish(user, id);
  }

  // CLASS ANALYTICS
  // GET /admin/exams/:id/analytics?classRoomId=...
  @Get(':id/analytics')
  analytics(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('classRoomId') classRoomId?: string,
  ) {
    return this.exams.analytics(user, id, classRoomId);
  }

  // STUDENT REPORT CARD
  // GET /admin/exams/:id/report-card/:studentProfileId
  @Get(':id/report-card/:studentProfileId')
  reportCard(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('studentProfileId') studentProfileId: string,
  ) {
    return this.exams.reportCard(
      user,
      id,
      studentProfileId,
    );
  }
}
