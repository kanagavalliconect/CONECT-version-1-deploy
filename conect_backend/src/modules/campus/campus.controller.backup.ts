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
getDashboard(@CurrentUser() user: JwtUser) {
  return this.campus.getDashboard(user);
}

@Get('report-card')
@UseGuards(RolesGuard)
@Roles('STUDENT')
getStudentReportCard(@CurrentUser() user: JwtUser) {
  return this.campus.getStudentReportCard(user);
}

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

  // Confirm that this student can access the assignment.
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

  const extension =
    file.originalname.substring(
      file.originalname.lastIndexOf('.'),
    ).toLowerCase();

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

  

  // STUDENT DASHBOARD
  // Requires authentication and STUDENT role.
  // Does not require the optional campus module.
  @Get('student-dashboard')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  getStudentDashboard(@CurrentUser() user: JwtUser) {
    return this.campus.getStudentDashboard(user);
  }

  @Get('student/timetable')
  @UseGuards(RolesGuard)
  @Roles('STUDENT')
  getStudentTimetable(@CurrentUser() user: JwtUser) {
    return this.campus.getStudentTimetable(user);
  }

  // EXISTING CAMPUS MODULE ENDPOINTS
  // Keep their existing module permission checks.

@Get('fees')
@RequireModule('fees')
getFees(@CurrentUser() user: JwtUser) {
  return this.campus.getFees(user);
}



@Get('attendance')
@RequireModule('attendance')
getAttendance(@CurrentUser() user: JwtUser) {
  return this.campus.getAttendance(user);
}

  @Get('summary')
  @RequireModule('campus')
  summary(@CurrentUser() user: JwtUser) {
    return this.campus.summary(user);
  }

  @Post('fees/:id/pay')
  @RequireModule('campus')
  payFee(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.campus.payFee(user, id);
  }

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

@Get('homework')
@UseGuards(RolesGuard)
@Roles('STUDENT')
getHomework(@CurrentUser() user: JwtUser) {
  return this.campus.getHomework(user);
}
}
