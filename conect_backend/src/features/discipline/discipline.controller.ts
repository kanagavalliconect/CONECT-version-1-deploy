import {
  Controller,
  Post,
  Get,
  Patch,
  Body,
  Param,
  Req,
  UseGuards,
  BadRequestException,
} from '@nestjs/common';

import { DisciplineService } from './discipline.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';

@Controller('discipline')
@UseGuards(JwtAuthGuard, RolesGuard)
export class DisciplineController {
  constructor(
    private readonly disciplineService: DisciplineService,
  ) {}

  // TEACHER: Submit a discipline report
  @Post()
  @Roles('TEACHER', 'COLLEGE_FACULTY')
  async createReport(
    @Req() req: any,
    @Body()
    body: {
      studentId: string;
      photoUrl: string;
      photoPublicId?: string;
      reason: string;
      description?: string;
    },
  ) {
    if (
      !body.studentId?.trim() ||
      !body.photoUrl?.trim() ||
      !body.reason?.trim()
    ) {
      throw new BadRequestException(
        'Student, photo, and reason are required',
      );
    }

    return this.disciplineService.createReport({
      teacherId: req.user.id,
      schoolId: req.user.schoolId,
      studentId: body.studentId,
      photoUrl: body.photoUrl,
      photoPublicId: body.photoPublicId,
      reason: body.reason.trim(),
      description: body.description?.trim(),
    });
  }

  // TEACHER: View own submitted reports
  @Get('teacher')
  @Roles('TEACHER', 'COLLEGE_FACULTY')
  async getTeacherReports(@Req() req: any) {
    return this.disciplineService.getTeacherReports(
      req.user.id,
      req.user.schoolId,
    );
  }

  // ADMIN: View all reports for their institution
  @Get('admin')
  @Roles('ADMIN', 'COLLEGE_ADMIN')
  async getAdminReports(
    @Req() req: any,
  ) {
    return this.disciplineService.getAdminReports(
      req.user.schoolId,
    );
  }

  // ADMIN: View pending reports
  @Get('admin/pending')
  @Roles('ADMIN', 'COLLEGE_ADMIN')
  async getPendingReports(@Req() req: any) {
    return this.disciplineService.getPendingReports(
      req.user.schoolId,
    );
  }

  // ADMIN: Approve report
  @Patch(':id/approve')
  @Roles('ADMIN', 'COLLEGE_ADMIN')
  async approveReport(
    @Req() req: any,
    @Param('id') id: string,
    @Body()
    body: {
      adminRemarks?: string;
    },
  ) {
    return this.disciplineService.reviewReport({
      reportId: id,
      adminId: req.user.id,
      schoolId: req.user.schoolId,
      decision: 'APPROVED',
      adminRemarks: body.adminRemarks,
    });
  }

  // ADMIN: Reject report
  @Patch(':id/reject')
  @Roles('ADMIN', 'COLLEGE_ADMIN')
  async rejectReport(
    @Req() req: any,
    @Param('id') id: string,
    @Body()
    body: {
      adminRemarks?: string;
    },
  ) {
    if (!body.adminRemarks?.trim()) {
      throw new BadRequestException(
        'Please provide a reason for rejection',
      );
    }

    return this.disciplineService.reviewReport({
      reportId: id,
      adminId: req.user.id,
      schoolId: req.user.schoolId,
      decision: 'REJECTED',
      adminRemarks: body.adminRemarks.trim(),
    });
  }

  @Get('students')
@Roles('TEACHER', 'COLLEGE_FACULTY')
async getTeacherStudents(@Req() req: any) {
  return this.disciplineService.getTeacherStudents(
    req.user.id,
    req.user.schoolId,
  );
}

  // STUDENT / PARENT: View approved reports
  @Get('my')
  @Roles(
    'STUDENT',
    'COLLEGE_STUDENT',
    'PARENT',
  )
  async getMyReports(@Req() req: any) {
    return this.disciplineService.getMyReports({
      userId: req.user.id,
      role: req.user.role,
      schoolId: req.user.schoolId,
    });
  }

  // PARENT: Share whether the incident has been resolved and a message for staff.
  @Patch(':id/parent-response')
  @Roles('PARENT')
  async respondToReport(
    @Req() req: any,
    @Param('id') id: string,
    @Body()
    body: {
      status?: string;
      message?: string;
    },
  ) {
    const status = body.status?.trim().toUpperCase();
    const message = body.message?.trim();

    if (status !== 'SOLVED' && status !== 'NOT_SOLVED') {
      throw new BadRequestException(
        'Choose whether the incident is solved or not solved',
      );
    }

    if (!message || message.length > 1000) {
      throw new BadRequestException(
        'Enter a message for the teacher and administrator (maximum 1000 characters)',
      );
    }

    return this.disciplineService.respondToReport({
      reportId: id,
      parentId: req.user.id,
      schoolId: req.user.schoolId,
      status,
      message,
    });
  }
}
