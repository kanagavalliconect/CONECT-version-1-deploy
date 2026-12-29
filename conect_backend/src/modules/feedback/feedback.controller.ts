import { Body, Controller, Get, Param, Patch, Post, Query, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { FeedbackService } from './feedback.service';

@Controller('feedback')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT')
export class FeedbackController {
  constructor(private readonly feedback: FeedbackService) {}

  @Get('stats') stats(@CurrentUser() user: JwtUser) { return this.feedback.stats(user); }
  @Get('analytics') analytics(@CurrentUser() user: JwtUser, @Query() query: any) { return this.feedback.analytics(user, query); }
  @Get('staff') staff(@CurrentUser() user: JwtUser) { return this.feedback.staff(user); }
  @Get('children') children(@CurrentUser() user: JwtUser) { return this.feedback.children(user); }
  @Get('recipients') recipients(@CurrentUser() user: JwtUser, @Query('role') role: string) { return this.feedback.recipients(user, role); }
  @Get() list(@CurrentUser() user: JwtUser, @Query() query: any) { return this.feedback.list(user, query); }
  @Post() create(@CurrentUser() user: JwtUser, @Body() body: any) { return this.feedback.create(user, body); }
  @Get(':id') get(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.feedback.get(user, id); }
  @Patch(':id') update(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.feedback.update(user, id, body); }
  @Post(':id/messages') message(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.feedback.message(user, id, body); }
}
