import { Body, Controller, Delete, Get, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { DigitalFormsService } from './digital-forms.service';

@Controller('digital-forms')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT')
export class DigitalFormsController {
  constructor(private readonly service: DigitalFormsService) {}
  @Get('dashboard') dashboard(@CurrentUser() user: JwtUser) { return this.service.dashboard(user); }
  @Get('options') options(@CurrentUser() user: JwtUser) { return this.service.options(user); }
  @Get() list(@CurrentUser() user: JwtUser, @Query() query: any) { return this.service.list(user, query); }
  @Post() create(@CurrentUser() user: JwtUser, @Body() body: any) { return this.service.create(user, body); }
  @Get(':id/submissions') submissions(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.service.submissions(user, id); }
  @Post(':id/submit') submit(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.service.submit(user, id, body); }
  @Patch(':id/submissions/:submissionId/review') review(@CurrentUser() user: JwtUser, @Param('id') id: string, @Param('submissionId') sid: string, @Body() body: any) { return this.service.review(user, id, sid, body); }
  @Get(':id') detail(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.service.detail(user, id); }
  @Patch(':id') update(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.service.update(user, id, body); }
  @Post(':id/publish') publish(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.service.publish(user, id); }
  @Patch(':id/approval') approve(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.service.approve(user, id, body); }
  @Patch(':id/status') setStatus(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body('status') status: string) { return this.service.setStatus(user, id, status); }
  @Post(':id/duplicate') duplicate(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.service.duplicate(user, id); }
  @Delete(':id') remove(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.service.remove(user, id); }
}
