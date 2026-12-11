import { Body, Controller, Delete, Get, Param, Post, UseGuards } from '@nestjs/common';
import { IsBoolean, IsInt, IsOptional, IsString, Min, IsUrl } from 'class-validator';
import { CareersService } from './careers.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';
import { Roles } from '../../common/decorators/roles.decorator';

class ApplyDto {
  @IsString() @IsUrl() resumeUrl: string;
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
  apply(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ApplyDto,
  ) {
    return this.careers.apply(user, id, dto.resumeUrl);
  }

  @Post(':id/save')
  toggleSave(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.careers.toggleSaveJob(user, id);
  }
}