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

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

import { AdminOnlyGuard } from './admin-only.guard';
import { AdmissionsService } from './admissions.service';

@Controller('admin/admissions')
@UseGuards(JwtAuthGuard, AdminOnlyGuard)
export class AdmissionsController {
  constructor(private readonly admissionsService: AdmissionsService) {}

  @Post()
  create(@CurrentUser() user: JwtUser, @Body() body: any) {
    return this.admissionsService.create(user, body);
  }

  @Get('dashboard')
  dashboard(@CurrentUser() user: JwtUser) {
    return this.admissionsService.dashboard(user);
  }

  @Get()
  findAll(
    @CurrentUser() user: JwtUser,
    @Query('status') status?: string,
  ) {
    return this.admissionsService.findAll(user, status);
  }

  @Get(':id')
  findOne(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.admissionsService.findOne(user, id);
  }

  @Patch(':id/status')
  updateStatus(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.admissionsService.updateStatus(user, id, body);
  }
}