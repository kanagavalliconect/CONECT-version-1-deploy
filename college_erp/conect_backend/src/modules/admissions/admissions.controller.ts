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
import { FileFieldsInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { extname } from 'path';
import * as fs from 'fs';
import { AdmissionsService } from './admissions.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';

const UPLOAD_FIELDS = [
  { name: 'studentPhoto', maxCount: 1 },
  { name: 'tenthMarksheet', maxCount: 1 },
  { name: 'twelfthMarksheet', maxCount: 1 },
  { name: 'transferCertificate', maxCount: 1 },
];

const MULTER_OPTS = {
  storage: diskStorage({
    destination: './uploads/admissions',
    filename: (_req: any, file: Express.Multer.File, cb: any) => {
      const unique = Date.now() + '-' + Math.round(Math.random() * 1e9);
      cb(null, unique + extname(file.originalname));
    },
  }),
  limits: { fileSize: 10 * 1024 * 1024 },
};

@Controller('admissions')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('admissions')
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
export class AdmissionsController {
  constructor(private service: AdmissionsService) {}

  @Get('stats')
  stats(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.stats(user, overrideCollegeId);
  }

  @Get('analytics')
  analytics(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.admissionAnalytics(user, overrideCollegeId);
  }

  @Get('report')
  report(
    @CurrentUser() user: JwtUser,
    @Query('academicYearId') academicYearId?: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.admissionReport(user, { academicYearId }, overrideCollegeId);
  }

  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Query()
    query: {
      status?: string;
      courseId?: string;
      search?: string;
      page?: number;
      take?: number;
      overrideCollegeId?: string;
    },
  ) {
    return this.service.list(user, query, query.overrideCollegeId);
  }

  @Post()
  @UseInterceptors(FileFieldsInterceptor(UPLOAD_FIELDS, MULTER_OPTS))
  create(
    @CurrentUser() user: JwtUser,
    @UploadedFiles() files: Record<string, Express.Multer.File[]>,
    @Body() body: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    fs.mkdirSync('./uploads/admissions', { recursive: true });
    return this.service.create(user, body, files ?? {}, overrideCollegeId);
  }

  @Get(':id')
  getOne(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.getOne(user, id, overrideCollegeId);
  }

  @Patch(':id')
  @UseInterceptors(FileFieldsInterceptor(UPLOAD_FIELDS, MULTER_OPTS))
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @UploadedFiles() files: Record<string, Express.Multer.File[]>,
    @Body() body: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    fs.mkdirSync('./uploads/admissions', { recursive: true });
    return this.service.update(user, id, body, files ?? {}, overrideCollegeId);
  }

  @Patch(':id/status')
  setStatus(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: { status: string },
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.setStatus(user, id, body.status, overrideCollegeId);
  }

  @Delete(':id')
  remove(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.remove(user, id, overrideCollegeId);
  }
}
