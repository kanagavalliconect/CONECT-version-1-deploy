
import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  UseGuards,
} from '@nestjs/common';

import { TeacherService } from './teacher.service';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/exams')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class AdminExamReviewController {
  constructor(
    private readonly teacherService: TeacherService,
  ) {}

  // Admin consolidated exam review
  @Get(':examId/review')
  review(
    @CurrentUser() user: JwtUser,
    @Param('examId') examId: string,
  ) {
    return this.teacherService.adminExamReview(
      user,
      examId,
    );
  }

  // Admin verifies a submitted subject
  @Post(':examId/subjects/:subjectId/verify')
  verifySubject(
    @CurrentUser() user: JwtUser,
    @Param('examId') examId: string,
    @Param('subjectId') subjectId: string,
  ) {
    return this.teacherService.adminVerifyExamSubject(
      user,
      examId,
      subjectId,
    );
  }

  // Admin returns a submitted subject with a reason
  @Post(':examId/subjects/:subjectId/return')
  returnSubject(
    @CurrentUser() user: JwtUser,
    @Param('examId') examId: string,
    @Param('subjectId') subjectId: string,
    @Body() body: { reason?: string },
  ) {
    return this.teacherService.adminReturnExamSubject(
      user,
      examId,
      subjectId,
      body,
    );
  }
}
