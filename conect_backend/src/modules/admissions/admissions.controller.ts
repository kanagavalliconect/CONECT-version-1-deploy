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
import { r2Storage } from '../feeds/r2-storage.service';

async function moveDataUrisToR2(value: any, ownerId: string, path = 'document'): Promise<any> {
  if (typeof value === 'string' && value.startsWith('data:')) {
    return r2Storage.uploadDataUri(value, ownerId, 'admissions', path);
  }
  if (Array.isArray(value)) {
    return Promise.all(value.map((item, index) => moveDataUrisToR2(item, ownerId, `${path}-${index + 1}`)));
  }
  if (value && typeof value === 'object') {
    const entries = await Promise.all(Object.entries(value).map(async ([key, item]) =>
      [key, await moveDataUrisToR2(item, ownerId, key)] as const));
    return Object.fromEntries(entries);
  }
  return value;
}

@Controller('admin/admissions')
@UseGuards(JwtAuthGuard, AdminOnlyGuard)
export class AdmissionsController {
  constructor(private readonly admissionsService: AdmissionsService) {}

  @Post()
  async create(@CurrentUser() user: JwtUser, @Body() body: any) {
    const documents = await moveDataUrisToR2(body.documents, user.id);
    return this.admissionsService.create(user, { ...body, documents });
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
