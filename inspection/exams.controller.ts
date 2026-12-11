import {
  Body, Controller, Get, Param, Post, Put, Query, UseGuards,
} from '@nestjs/common';
import { ExamsService } from './exams.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/exams')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class ExamsController {
  constructor(private exams: ExamsService) {}

  @Get()
  list(@CurrentUser() u: JwtUser) {
    return this.exams.list(u);
  }

  @Post()
  create(@CurrentUser() u: JwtUser, @Body() body: any) {
    return this.exams.create(u, body);
  }

  @Get(':id')
  detail(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.exams.detail(u, id);
  }

  @Put(':id')
  update(@CurrentUser() u: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.exams.update(u, id, body);
  }

  @Post(':id/marks')
  enterMarks(@CurrentUser() u: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.exams.enterMarks(u, id, body);
  }

  @Post(':id/publish')
  publish(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.exams.publish(u, id);
  }

  @Post(':id/unpublish')
  unpublish(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.exams.unpublish(u, id);
  }

  @Get(':id/analytics')
  analytics(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.exams.analytics(u, id);
  }

  @Get(':id/report-card/:studentProfileId')
  reportCard(
    @CurrentUser() u: JwtUser,
    @Param('id') id: string,
    @Param('studentProfileId') studentProfileId: string,
  ) {
    return this.exams.reportCard(u, id, studentProfileId);
  }
}