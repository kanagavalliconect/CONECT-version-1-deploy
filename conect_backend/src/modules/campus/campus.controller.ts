
import {
  Controller,
  Get,
  Param,
  Post,
  UseGuards,
  Body,
  BadRequestException,
  UploadedFile,
  UseInterceptors,
  Query,
} from '@nestjs/common';

import { FileInterceptor } from '@nestjs/platform-express';
import { v2 as cloudinary } from 'cloudinary';

import { CampusService } from './campus.service';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';

import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';

cloudinary.config({
  cloud_name: process.env.CLOUDINARY_CLOUD_NAME,
  api_key: process.env.CLOUDINARY_API_KEY,
  api_secret: process.env.CLOUDINARY_API_SECRET,
});

@Controller('campus')
@UseGuards(JwtAuthGuard, ModuleAccessGuard)
export class CampusController {
  constructor(private campus: CampusService) {}

  // ============================================================
  // DASHBOARD
  // ============================================================

  @Get('dashboard')
  @UseGuards(RolesGuard)
  @Roles(
    'SUPER_ADMIN',
    'ADMIN',
    'COLLEGE_ADMIN',
    'TEACHER',
    'COLLEGE_FACULTY',
    'STUDENT',
    'COLLEGE_STUDENT',
    'PARENT',
  )
  getDashboard(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.getDashboard(user, studentId);
  }

  // ============================================================
  // STUDENT REPORT CARD
  // ============================================================

  @Get('report-card')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  getStudentReportCard(@CurrentUser() user: JwtUser) {
    return this.campus.getStudentReportCard(user);
  }

  // ============================================================
  // PARENT TIMETABLE
  // ============================================================

  @Get('parent/timetable')
  @UseGuards(RolesGuard)
  @Roles('PARENT')
  getParentTimetable(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
    @Query('dayOfWeek') day?: string,
  ) {
    const dayOfWeek = day === undefined ? undefined : Number(day);

    return this.campus.getParentTimetable(
      user,
      studentId,
      dayOfWeek,
    );
  }

  @Get('parent/timetable/week')
  @UseGuards(RolesGuard)
  @Roles('PARENT')
  getParentWeeklyTimetable(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.getParentWeeklyTimetable(user, studentId);
  }

  // ============================================================
  // STUDENT EXAMS
  // ============================================================

  @Get('student/exams')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  getStudentExams(@CurrentUser() user: JwtUser) {
    return this.campus.getStudentExams(user);
  }

  @Get('student/exams/:examId')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  getStudentExamDetail(
    @CurrentUser() user: JwtUser,
    @Param('examId') examId: string,
  ) {
    return this.campus.getStudentExamDetail(user, examId);
  }

  // ============================================================
  // PARENT EXAMS
  // ============================================================

  @Get('parent/exams')
  @UseGuards(RolesGuard)
  @Roles('PARENT')
  getParentExams(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.getParentExams(user, studentId);
  }

  @Get('parent/exams/:examId')
  @UseGuards(RolesGuard)
  @Roles('PARENT')
  getParentExamDetail(
    @CurrentUser() user: JwtUser,
    @Param('examId') examId: string,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.getParentExamDetail(
      user,
      examId,
      studentId,
    );
  }

  // ============================================================
  // PARENT CHILDREN
  // ============================================================

  @Get('parent/children')
  @UseGuards(RolesGuard)
  @Roles('PARENT')
  getParentChildren(@CurrentUser() user: JwtUser) {
    return this.campus.getParentChildren(user);
  }

  // ============================================================
  // PARENT REPORT CARD
  // ============================================================

  @Get('parent/report-card')
  @UseGuards(RolesGuard)
  @Roles('PARENT')
  getParentReportCard(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.getParentReportCard(user, studentId);
  }

  // ============================================================
  // PARENT HOMEWORK
  // ============================================================

  @Get('parent/homework')
  @UseGuards(RolesGuard)
  @Roles('PARENT')
  getParentHomework(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.getParentHomework(user, studentId);
  }

  // ============================================================
  // HOMEWORK ATTACHMENT UPLOAD
  // ============================================================

  @Post('homework/:id/upload')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  @UseInterceptors(
    FileInterceptor('file', {
      limits: {
        fileSize: 10 * 1024 * 1024,
      },
    }),
  )
  async uploadHomeworkAttachment(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @UploadedFile() file: Express.Multer.File,
  ) {
    if (!file) {
      throw new BadRequestException('Please select a file');
    }

    await this.campus.validateStudentHomeworkAssignment(user, id);

    const allowedTypes: Record<string, string> = {
      '.pdf': 'application/pdf',
      '.doc': 'application/msword',
      '.docx':
        'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
      '.jpg': 'image/jpeg',
      '.jpeg': 'image/jpeg',
      '.png': 'image/png',
    };

    const extension = file.originalname
      .substring(file.originalname.lastIndexOf('.'))
      .toLowerCase();

    const expectedMime = allowedTypes[extension];

    if (!expectedMime || file.mimetype !== expectedMime) {
      throw new BadRequestException(
        'Only PDF, DOC, DOCX, JPG, JPEG and PNG files are allowed',
      );
    }

    const resourceType = ['.jpg', '.jpeg', '.png'].includes(extension)
      ? 'image'
      : 'raw';

    return new Promise((resolve, reject) => {
      const uploadStream = cloudinary.uploader.upload_stream(
        {
          resource_type: resourceType,
          folder: 'conect_homework',
        },
        (error, result) => {
          if (error || !result) {
            return reject(
              new BadRequestException('File upload failed'),
            );
          }

          resolve({
            fileName: file.originalname,
            fileUrl: result.secure_url,
            publicId: result.public_id,
            mimeType: file.mimetype,
            fileSize: file.size,
          });
        },
      );

      uploadStream.end(file.buffer);
    });
  }

  // ============================================================
  // STUDENT DASHBOARD
  // ============================================================

  @Get('student-dashboard')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  getStudentDashboard(@CurrentUser() user: JwtUser) {
    return this.campus.getStudentDashboard(user);
  }

  // ============================================================
  // STUDENT TIMETABLE
  // ============================================================

  @Get('student/timetable/week')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  getStudentWeeklyTimetable(@CurrentUser() user: JwtUser) {
    return this.campus.getStudentWeeklyTimetable(user);
  }

  @Get('student/timetable')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  getStudentTimetable(
    @CurrentUser() user: JwtUser,
    @Query('dayOfWeek') day?: string,
  ) {
    const dayOfWeek = day === undefined ? undefined : Number(day);
    if (
      dayOfWeek !== undefined &&
      (!Number.isInteger(dayOfWeek) || dayOfWeek < 1 || dayOfWeek > 7)
    ) {
      throw new BadRequestException('dayOfWeek must be between 1 and 7');
    }
    return this.campus.getStudentTimetable(user, dayOfWeek);
  }

  // ============================================================
  // STUDENT / PARENT FEE STATEMENT
  // ============================================================

  @Get('fees')
  @RequireModule('fees')
  @UseGuards(RolesGuard)
  @Roles('STUDENT', 'COLLEGE_STUDENT', 'PARENT')
  getFees(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.getFees(user, studentId);
  }

  // ============================================================
  // STUDENT / PARENT FEE DETAIL
  // ============================================================

  @Get('fees/:feeId')
  @RequireModule('fees')
  @UseGuards(RolesGuard)
  @Roles('STUDENT', 'COLLEGE_STUDENT', 'PARENT')
  getFeeDetail(
    @CurrentUser() user: JwtUser,
    @Param('feeId') feeId: string,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.getFeeDetail(
      user,
      feeId,
      studentId,
    );
  }

  // ============================================================
  // STUDENT / PARENT PAYMENT RECEIPT
  // ============================================================

  @Get('fees/:feeId/payments/:paymentId/receipt')
  @RequireModule('fees')
  @UseGuards(RolesGuard)
  @Roles('STUDENT', 'COLLEGE_STUDENT', 'PARENT')
  getFeeReceipt(
    @CurrentUser() user: JwtUser,
    @Param('feeId') feeId: string,
    @Param('paymentId') paymentId: string,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.getFeeReceipt(
      user,
      feeId,
      paymentId,
      studentId,
    );
  }

  // ============================================================
  // TEACHER FEE MONITORING — READ ONLY
  // ============================================================

  @Get('teacher/fees')
  @RequireModule('fees')
  @UseGuards(RolesGuard)
  @Roles('TEACHER', 'COLLEGE_FACULTY')
  getTeacherFees(
    @CurrentUser() user: JwtUser,
    @Query('classRoomId') classRoomId?: string,
  ) {
    return this.campus.getTeacherFees(
      user,
      classRoomId,
    );
  }

  // ============================================================
  // ONLINE PAYMENT
  // Disabled until verified bank payment integration is ready.
  // ============================================================

  @Post('fees/:id/pay')
  @RequireModule('fees')
  @UseGuards(RolesGuard)
  @Roles('STUDENT', 'COLLEGE_STUDENT', 'PARENT')
  payFee(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.campus.payFee(user, id);
  }

  // ============================================================
  // ATTENDANCE
  // ============================================================

  @Get('attendance')
  @RequireModule('attendance')
  getAttendance(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.getAttendance(user, studentId);
  }

  // ============================================================
  // CAMPUS SUMMARY
  // ============================================================

  @Get('summary')
  @RequireModule('campus')
  summary(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
  ) {
    return this.campus.summary(user, studentId);
  }

  // ============================================================
  // STUDENT HOMEWORK SUBMISSION
  // ============================================================

  @Post('homework/:id/submit')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  submitStudentHomework(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      answer?: string;
      attachmentUrl?: string;
      attachmentName?: string;
      attachments?: {
        fileName: string;
        fileUrl: string;
        publicId?: string;
        mimeType?: string;
        fileSize?: number;
      }[];
    },
  ) {
    return this.campus.submitStudentHomework(user, id, body);
  }

  // ============================================================
  // STUDENT HOMEWORK
  // ============================================================

  @Get('homework')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  getHomework(@CurrentUser() user: JwtUser) {
    return this.campus.getHomework(user);
  }
}
