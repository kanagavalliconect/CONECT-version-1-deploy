import { BadRequestException, Body, Controller, Get, Param, Patch, Post, Query, UploadedFile, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { SchoolLostFoundService } from './school-lost-found.service';

@Controller('school-lost-found')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN', 'TEACHER', 'STUDENT', 'PARENT')
export class SchoolLostFoundController {
  constructor(private readonly lostFound: SchoolLostFoundService) {}

  @Get('categories') categories() { return this.lostFound.categories(); }
  @Get('dashboard') dashboard(@CurrentUser() user: JwtUser) { return this.lostFound.dashboard(user); }
  @Get('items') list(@CurrentUser() user: JwtUser, @Query() query: any) { return this.lostFound.list(user, query); }
  @Get('matches') matches(@CurrentUser() user: JwtUser) { return this.lostFound.matches(user); }
  @Get('claims') claims(@CurrentUser() user: JwtUser) { return this.lostFound.claims(user); }
  @Get('handovers') handovers(@CurrentUser() user: JwtUser) { return this.lostFound.handovers(user); }
  @Post('items')
  @UseInterceptors(FileInterceptor('photo', { limits: { fileSize: 10 * 1024 * 1024 } }))
  report(@CurrentUser() user: JwtUser, @Body() body: any, @UploadedFile() file?: Express.Multer.File) { return this.lostFound.report(user, body, file); }
  @Patch('items/:id/verify') verify(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.lostFound.verify(user, id, body); }
  @Patch('items/:id/archive') archive(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.lostFound.archive(user, id); }
  @Post('items/:id/claims')
  @UseInterceptors(FileInterceptor('evidence', { limits: { fileSize: 10 * 1024 * 1024 } }))
  claim(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any, @UploadedFile() file?: Express.Multer.File) { return this.lostFound.createClaim(user, id, body, file); }
  @Patch('claims/:id/review') reviewClaim(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.lostFound.reviewClaim(user, id, body); }
  @Post('claims/:id/handover') handover(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.lostFound.handover(user, id, body); }
  @Post('items/:id/remind') remind(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.lostFound.remind(user, id); }
}
