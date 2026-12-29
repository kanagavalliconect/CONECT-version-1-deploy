import {
  BadRequestException,
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  Query,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { SchoolLeavesService } from './school-leaves.service';

@Controller('leaves')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'TEACHER', 'STUDENT', 'PARENT', 'STAFF')
export class SchoolLeavesController {
  constructor(private readonly leaves: SchoolLeavesService) {}

  @Get('dashboard') dashboard(@CurrentUser() user: JwtUser) { return this.leaves.dashboard(user); }
  @Get() list(@CurrentUser() user: JwtUser, @Query() query: any) { return this.leaves.requests(user, query); }
  @Get('requests') requests(@CurrentUser() user: JwtUser, @Query() query: any) { return this.leaves.requests(user, query); }
  @Get('policies') policies(@CurrentUser() user: JwtUser) { return this.leaves.policies(user); }
  @Get('balance') balance(@CurrentUser() user: JwtUser) { return this.leaves.balance(user); }
  @Get('calendar') calendar(@CurrentUser() user: JwtUser, @Query() query: any) { return this.leaves.calendar(user, query); }
  @Post() create(@CurrentUser() user: JwtUser, @Body() body: any) { return this.leaves.create(user, body); }
  @Patch(':id/approve') approve(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.leaves.review(user, id, 'APPROVED', body); }
  @Patch(':id/reject') reject(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.leaves.review(user, id, 'REJECTED', body); }
  @Patch(':id/cancel') cancel(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.leaves.cancel(user, id); }
  @Post('policies') createPolicy(@CurrentUser() user: JwtUser, @Body() body: any) { return this.leaves.savePolicy(user, body); }
  @Patch('policies/:id') updatePolicy(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.leaves.savePolicy(user, body, id); }
  @Post('attachments')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 10 * 1024 * 1024 } }))
  attachment(@CurrentUser() user: JwtUser, @UploadedFile() file: Express.Multer.File) {
    if (!file) throw new BadRequestException('Choose a supporting document.');
    return this.leaves.uploadAttachment(user, file);
  }
}
