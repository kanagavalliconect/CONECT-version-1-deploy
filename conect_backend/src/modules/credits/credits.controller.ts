import { BadRequestException, Body, Controller, Get, Param, Patch, Post, Query, UploadedFile, UseGuards, UseInterceptors, UsePipes, ValidationPipe } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { feedR2Storage } from '../feeds/r2-storage.service';
import { AwardCreditsDto, CreditRequestDto, RejectCreditRequestDto, ReviewCreditRequestDto, RevokeCreditsDto, SaveCategoryDto, SaveCreditSettingsDto, SaveMilestoneDto } from './dto/credits.dto';
import { CreditsService } from './credits.service';

@Controller('credits')
@UseGuards(JwtAuthGuard, RolesGuard)
@UsePipes(new ValidationPipe({ transform: true, whitelist: true, forbidNonWhitelisted: true }))
@Roles('ADMIN', 'TEACHER', 'STUDENT', 'PARENT')
export class CreditsController {
  constructor(private readonly credits: CreditsService) {}

  @Get('dashboard') dashboard(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) { return this.credits.dashboard(user, childId); }
  @Get('children') @Roles('PARENT') children(@CurrentUser() user: JwtUser) { return this.credits.children(user); }
  @Get('students') @Roles('ADMIN', 'TEACHER') students(@CurrentUser() user: JwtUser, @Query() query: Record<string, string>) { return this.credits.students(user, query); }
  @Get('transactions') transactions(@CurrentUser() user: JwtUser, @Query() query: Record<string, string>) { return this.credits.transactions(user, query); }
  @Get('leaderboard') leaderboard(@CurrentUser() user: JwtUser, @Query() query: Record<string, string>) { return this.credits.leaderboard(user, query); }
  @Get('categories') categories(@CurrentUser() user: JwtUser) { return this.credits.categories(user); }
  @Post('categories') @Roles('ADMIN') createCategory(@CurrentUser() user: JwtUser, @Body() dto: SaveCategoryDto) { return this.credits.saveCategory(user, dto); }
  @Patch('categories/:id') @Roles('ADMIN') updateCategory(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: SaveCategoryDto) { return this.credits.saveCategory(user, dto, id); }
  @Get('milestones') milestones(@CurrentUser() user: JwtUser) { return this.credits.milestones(user); }
  @Post('milestones') @Roles('ADMIN') createMilestone(@CurrentUser() user: JwtUser, @Body() dto: SaveMilestoneDto) { return this.credits.saveMilestone(user, dto); }
  @Patch('milestones/:id') @Roles('ADMIN') updateMilestone(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: SaveMilestoneDto) { return this.credits.saveMilestone(user, dto, id); }
  @Get('settings') @Roles('ADMIN', 'TEACHER') settings(@CurrentUser() user: JwtUser) { return this.credits.settings(user); }
  @Patch('settings') @Roles('ADMIN') updateSettings(@CurrentUser() user: JwtUser, @Body() dto: SaveCreditSettingsDto) { return this.credits.updateSettings(user, dto); }
  @Get('requests') @Roles('ADMIN', 'TEACHER') requests(@CurrentUser() user: JwtUser, @Query() query: Record<string, string>) { return this.credits.requests(user, query); }
  @Post('requests') @Roles('TEACHER') createRequest(@CurrentUser() user: JwtUser, @Body() dto: CreditRequestDto) { return this.credits.createRequest(user, dto); }
  @Patch('requests/:id/approve') @Roles('ADMIN') approve(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: ReviewCreditRequestDto) { return this.credits.approve(user, id, dto); }
  @Patch('requests/:id/reject') @Roles('ADMIN') reject(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: RejectCreditRequestDto) { return this.credits.reject(user, id, dto); }
  @Post('awards') @Roles('ADMIN', 'TEACHER') award(@CurrentUser() user: JwtUser, @Body() dto: AwardCreditsDto) { return this.credits.award(user, dto); }
  @Post('transactions/:id/revoke') @Roles('ADMIN') revoke(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: RevokeCreditsDto) { return this.credits.revoke(user, id, dto); }

  @Post('evidence') @Roles('ADMIN', 'TEACHER')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 15 * 1024 * 1024 }, fileFilter: (_req, file, callback) => {
    const allowed = new Set(['application/pdf', 'image/jpeg', 'image/png', 'image/webp']);
    if (!allowed.has(file.mimetype)) return callback(new BadRequestException('Upload a PDF, JPG or PNG file.'), false);
    callback(null, true);
  } }))
  async uploadEvidence(@CurrentUser() user: JwtUser, @UploadedFile() file: Express.Multer.File) {
    if (!file?.buffer) throw new BadRequestException('Choose an evidence file.');
    const key = await feedR2Storage.uploadPrivateBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype, folder: 'student-achievements' });
    return { evidenceUrl: key, name: file.originalname, contentType: file.mimetype, size: file.size };
  }
}
