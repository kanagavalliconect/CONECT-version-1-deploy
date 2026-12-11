import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UploadedFiles,
  UseInterceptors,
  UseGuards,
} from '@nestjs/common';
import { FilesInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { extname } from 'path';
import * as fs from 'fs';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';
import { HomeworkService } from './homework.service';
import {
  CreateHomeworkDto,
  UpdateHomeworkDto,
  SubmitHomeworkDto,
  GradeSubmissionDto,
} from './dto/homework.dto';

const ALL_ROLES = [
  'SUPER_ADMIN',
  'COLLEGE_ADMIN',
  'COLLEGE_FACULTY',
  'COLLEGE_STUDENT',
  'STUDENT',
] as const;
  const TEACHER_ROLES = ['SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY'] as const;
const STUDENT_ROLES = ['COLLEGE_STUDENT', 'STUDENT'] as const;

const uploadInterceptor = () =>
  FilesInterceptor('files', 10, {
    storage: diskStorage({
      destination: './uploads/homework',
      filename: (_req, file, cb) => {
        const unique = Date.now() + '-' + Math.round(Math.random() * 1e9);
        cb(null, unique + extname(file.originalname));
      },
    }),
  });

@Controller('homework')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('homework')
@Roles(...ALL_ROLES)
export class HomeworkController {
  constructor(private service: HomeworkService) {}

  // Static route before ':id'.
  @Get('stats')
  stats(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.stats(user, overrideCollegeId);
  }

  @Get('my-assignments')
  @Roles(...TEACHER_ROLES)
  myAssignments(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.myAssignments(user, overrideCollegeId);
  }

  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Query()
    q: {
      overrideCollegeId?: string;
      courseOfferingId?: string;
      semesterId?: string;
      subjectId?: string;
      status?: string;
      page?: number;
      take?: number;
    },
  ) {
    return this.service.list(user, q);
  }

  @Get(':id')
  getOne(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.getOne(user, id, overrideCollegeId);
  }

  @Post()
  @Roles(...TEACHER_ROLES)
  @UseInterceptors(uploadInterceptor())
  create(
    @CurrentUser() user: JwtUser,
    @Body() dto: CreateHomeworkDto,
    @UploadedFiles() files: Express.Multer.File[],
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    if (files && files.length > 0) {
      fs.mkdirSync('./uploads/homework', { recursive: true });
      dto.attachmentUrls = files.map((f) => `/uploads/homework/${f.filename}`);
    }
    return this.service.create(user, dto, overrideCollegeId);
  }

  @Patch(':id')
  @Roles(...TEACHER_ROLES)
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: UpdateHomeworkDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.update(user, id, dto, overrideCollegeId);
  }

  @Delete(':id')
  @Roles(...TEACHER_ROLES)
  remove(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.remove(user, id, overrideCollegeId);
  }

  @Post(':id/publish')
  @Roles(...TEACHER_ROLES)
  publish(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.publish(user, id, overrideCollegeId);
  }

  @Post(':id/close')
  @Roles(...TEACHER_ROLES)
  close(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.close(user, id, overrideCollegeId);
  }

  @Post(':id/archive')
  @Roles(...TEACHER_ROLES)
  archive(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.archive(user, id, overrideCollegeId);
  }

  @Get(':id/submissions')
  listSubmissions(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.listSubmissions(user, id, overrideCollegeId);
  }

  @Get(':id/my-submissions')
  @Roles(...STUDENT_ROLES)
  mySubmissions(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.mySubmissions(user, id, overrideCollegeId);
  }

  @Post(':id/submissions')
  @Roles(...STUDENT_ROLES)
  @UseInterceptors(uploadInterceptor())
  submit(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: SubmitHomeworkDto,
    @UploadedFiles() files: Express.Multer.File[],
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    if (files && files.length > 0) {
      fs.mkdirSync('./uploads/homework', { recursive: true });
      dto.attachmentUrls = files.map((f) => `/uploads/homework/${f.filename}`);
    }
    return this.service.submit(user, id, dto, overrideCollegeId);
  }

  @Post(':id/submissions/:sid/grade')
  @Roles(...TEACHER_ROLES)
  grade(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('sid') sid: string,
    @Body() dto: GradeSubmissionDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.grade(user, id, sid, dto, overrideCollegeId);
  }
}
