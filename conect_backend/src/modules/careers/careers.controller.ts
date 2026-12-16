import { Body, Controller, Delete, Get, Param, Post, UseGuards } from '@nestjs/common';
import { IsBoolean, IsInt, IsOptional, IsString, Matches, Min } from 'class-validator';
import { CareersService } from './careers.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { r2Storage } from '../feeds/r2-storage.service';

class ApplyDto {
  // The mobile app uploads small resumes as data URIs; IsUrl rejects those.
  // Keep ordinary HTTPS URLs supported for clients that upload elsewhere.
  @IsString()
  @Matches(/^(https:\/\/\S+|data:application\/(pdf|msword|vnd\.openxmlformats-officedocument\.wordprocessingml\.document);base64,[A-Za-z0-9+/=]+)$/)
  resumeUrl: string;
  @IsOptional() @IsString() resumeFileName?: string;
  @IsOptional() @IsString() applicantName?: string;
  @IsOptional() @IsString() applicantEmail?: string;
  @IsOptional() @IsString() applicantPhone?: string;
  @IsOptional() @IsString() experience?: string;
  @IsOptional() @IsString() linkedin?: string;
}

class CreateJobDto {
  @IsString() title: string;
  @IsString() description: string;
  @IsInt() @Min(0) salaryMin: number;
  @IsInt() @Min(0) salaryMax: number;
  @IsString() salaryRange: string;
  @IsString() experience: string;
  @IsString() type: string;
  @IsOptional() @IsBoolean() urgent?: boolean;
  @IsOptional() @IsString({ each: true }) requirements?: string[];
}

@Controller('careers')
@UseGuards(JwtAuthGuard, ModuleAccessGuard)
@RequireModule('careers')
export class CareersController {
  constructor(private careers: CareersService) {}

  @Get()
  list(@CurrentUser() user: JwtUser) {
    return this.careers.list(user);
  }

  @Get('saved')
  getSaved(@CurrentUser() user: JwtUser) {
    return this.careers.getSavedJobs(user);
  }

  @Get('admin/applications')
  listApplicationsForAdmin(@CurrentUser() user: JwtUser) {
    return this.careers.listApplicationsForAdmin(user);
  }

  @Get('admin/applications/:id/resume')
  getApplicationResume(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
  ) {
    return this.careers.getApplicationResumeForAdmin(user, id);
  }
  @Get('admin/saved')
  listSavedJobsForAdmin(@CurrentUser() user: JwtUser) {
    return this.careers.listSavedJobsForAdmin(user);
  }

  @Post(':id')
  update(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.careers.updateJob(user, id, body);
  }

  @Delete(':id')
  remove(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.careers.deleteJob(user, id);
  }

  @Get(':id')
  getOne(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.careers.getOne(user, id);
  }

  @Post()
  @Roles('ADMIN', 'SUPER_ADMIN') // 👈 ADD THIS LINE
  createJob(@CurrentUser() user: JwtUser, @Body() dto: CreateJobDto) {
    return this.careers.createJob(user, dto);
  }

 

  @Post(':id/apply')
  async apply(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ApplyDto,
  ) {
    const resumeUrl = dto.resumeUrl.startsWith('data:')
      ? await r2Storage.uploadDataUri(dto.resumeUrl, user.id, 'career-resumes', dto.resumeFileName || 'resume')
      : dto.resumeUrl;
    return this.careers.apply(user, id, { ...dto, resumeUrl });
  }

  @Post(':id/save')
  toggleSave(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.careers.toggleSaveJob(user, id);
  }
}
