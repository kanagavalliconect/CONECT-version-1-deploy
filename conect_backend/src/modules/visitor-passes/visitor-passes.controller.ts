import { Body, Controller, Get, Param, Patch, Post, Query, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { VisitorPassesService } from './visitor-passes.service';

@Controller('visitor-passes')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT', 'STAFF')
export class VisitorPassesController {
  constructor(private readonly service: VisitorPassesService) {}

  @Get('dashboard') dashboard(@CurrentUser() user: JwtUser) { return this.service.dashboard(user); }
  @Get('options') options(@CurrentUser() user: JwtUser) { return this.service.options(user); }
  @Patch('settings/teacher-approval')
  @Roles('ADMIN', 'SUPER_ADMIN')
  teacherApprovalSetting(@CurrentUser() user: JwtUser, @Body('enabled') enabled: boolean) { return this.service.setTeacherApprovalEnabled(user, enabled); }
  @Get('reports/export') exportReport(@CurrentUser() user: JwtUser, @Query() query: Record<string, string>) { return this.service.exportReport(user, query); }
  @Get() list(@CurrentUser() user: JwtUser, @Query() query: Record<string, string>) { return this.service.list(user, query); }
  @Get(':id') detail(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.service.detail(user, id); }

  @Post()
  @Roles('ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT', 'STAFF')
  @UseInterceptors(FileInterceptor('photo', { limits: { fileSize: 8 * 1024 * 1024 } }))
  create(@CurrentUser() user: JwtUser, @Body() body: any, @UploadedFile() photo?: Express.Multer.File) { return this.service.create(user, body, photo); }

  @Patch(':id/review')
  @Roles('ADMIN', 'SUPER_ADMIN', 'TEACHER')
  review(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.service.review(user, id, body); }

  @Patch(':id/reschedule')
  @Roles('ADMIN', 'SUPER_ADMIN', 'TEACHER', 'PARENT', 'STUDENT')
  reschedule(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.service.reschedule(user, id, body); }

  @Patch(':id/cancel')
  @Roles('ADMIN', 'SUPER_ADMIN', 'TEACHER', 'PARENT', 'STUDENT')
  cancel(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.service.cancel(user, id, body); }

  @Post('gate/verify')
  @Roles('ADMIN', 'SUPER_ADMIN', 'STAFF')
  verify(@CurrentUser() user: JwtUser, @Body('verificationCode') code: string) { return this.service.verifyAtGate(user, code); }

  @Post('gate/entry')
  @Roles('ADMIN', 'SUPER_ADMIN', 'STAFF')
  entry(@CurrentUser() user: JwtUser, @Body('verificationCode') code: string) { return this.service.gateAction(user, code, 'CHECKED_IN'); }

  @Post('gate/exit')
  @Roles('ADMIN', 'SUPER_ADMIN', 'STAFF')
  exit(@CurrentUser() user: JwtUser, @Body('verificationCode') code: string) { return this.service.gateAction(user, code, 'CHECKED_OUT'); }

  @Post('gate/report')
  @Roles('ADMIN', 'SUPER_ADMIN', 'STAFF')
  reportIncident(@CurrentUser() user: JwtUser, @Body() body: any) { return this.service.reportIncident(user, body); }

  @Get('gate/incidents')
  @Roles('ADMIN', 'SUPER_ADMIN', 'STAFF')
  incidents(@CurrentUser() user: JwtUser) { return this.service.incidents(user); }

  @Patch('incidents/:id/resolve')
  @Roles('ADMIN', 'SUPER_ADMIN')
  resolveIncident(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.service.resolveIncident(user, id, body); }
}
