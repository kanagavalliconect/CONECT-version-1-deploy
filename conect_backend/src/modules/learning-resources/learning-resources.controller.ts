import { BadRequestException, Body, Controller, Delete, Get, Param, Patch, Post, Query, UploadedFile, UseGuards, UseInterceptors, UsePipes, ValidationPipe } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { r2Storage } from '../feeds/r2-storage.service';
import { LearningResourcesService } from './learning-resources.service';
import { PracticeDto, ReviewQuestionDto, SaveQuestionDto, SaveResourceDto } from './dto/learning-resources.dto';

@Controller('learning-resources')
@UseGuards(JwtAuthGuard, RolesGuard)
@UsePipes(new ValidationPipe({ transform: true, whitelist: true, forbidNonWhitelisted: true }))
@Roles('ADMIN','TEACHER','STUDENT','PARENT')
export class LearningResourcesController {
  constructor(private readonly service: LearningResourcesService) {}

  @Get('summary') summary(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) { return this.service.summary(user, childId); }
  @Get('options') options(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) { return this.service.options(user, childId); }
  @Get('children') @Roles('PARENT') children(@CurrentUser() user: JwtUser) { return this.service.children(user); }
  @Get('questions') questions(@CurrentUser() user: JwtUser, @Query() query: Record<string,string>) { return this.service.questions(user, query); }
  @Post('questions') @Roles('ADMIN','TEACHER') createQuestion(@CurrentUser() user: JwtUser, @Body() dto: SaveQuestionDto) { return this.service.createQuestion(user, dto); }
  @Patch('questions/:id') @Roles('ADMIN','TEACHER') updateQuestion(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: SaveQuestionDto) { return this.service.updateQuestion(user, id, dto); }
  @Delete('questions/:id') @Roles('ADMIN','TEACHER') deleteQuestion(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.service.deleteQuestion(user, id); }
  @Post('questions/:id/review') @Roles('ADMIN') reviewQuestion(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: ReviewQuestionDto) { return this.service.reviewQuestion(user, id, dto); }
  @Patch('questions/:id/publish') @Roles('ADMIN') publishQuestion(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body('publish') publish: boolean) { return this.service.publishQuestion(user, id, publish); }
  @Post('questions/:id/bookmark') @Roles('STUDENT','TEACHER') bookmark(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.service.toggleBookmark(user, id); }
  @Post('practice') @Roles('STUDENT') practice(@CurrentUser() user: JwtUser, @Body() dto: PracticeDto) { return this.service.practice(user, dto); }

  @Get('resources') resources(@CurrentUser() user: JwtUser, @Query() query: Record<string,string>) { return this.service.resources(user, query); }
  @Post('resources') @Roles('ADMIN','TEACHER') createResource(@CurrentUser() user: JwtUser, @Body() dto: SaveResourceDto) { return this.service.createResource(user, dto); }
  @Patch('resources/:id') @Roles('ADMIN','TEACHER') updateResource(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: SaveResourceDto) { return this.service.updateResource(user, id, dto); }
  @Delete('resources/:id') @Roles('ADMIN','TEACHER') removeResource(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.service.removeResource(user, id); }
  @Patch('resources/:id/publish') @Roles('ADMIN') publishResource(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body('publish') publish: boolean) { return this.service.publishResource(user, id, publish); }
  @Post('resources/:id/view') view(@CurrentUser() user: JwtUser, @Param('id') id: string, @Query('childId') childId?: string) { return this.service.access(user, id, 'VIEW', childId); }
  @Post('resources/:id/download') download(@CurrentUser() user: JwtUser, @Param('id') id: string, @Query('childId') childId?: string) { return this.service.access(user, id, 'DOWNLOAD', childId); }

  @Post('upload') @Roles('ADMIN','TEACHER')
  @UseInterceptors(FileInterceptor('file', { limits: { fileSize: 50 * 1024 * 1024 }, fileFilter: (_req, file, done) => {
    const allowed = new Set(['application/pdf','image/jpeg','image/png','image/webp','video/mp4','audio/mpeg','audio/mp4','application/vnd.openxmlformats-officedocument.presentationml.presentation','application/vnd.openxmlformats-officedocument.wordprocessingml.document','application/vnd.openxmlformats-officedocument.spreadsheetml.sheet','text/csv']);
    if (!allowed.has(file.mimetype)) return done(new BadRequestException('Upload a PDF, image, video, audio, Office file or CSV.'), false);
    done(null, true);
  } }))
  async upload(@CurrentUser() user: JwtUser, @UploadedFile() file: Express.Multer.File) {
    if (!file?.buffer) throw new BadRequestException('Choose a file to upload');
    const fileUrl = await r2Storage.uploadBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype, folder: 'learning-resources' });
    return { fileUrl, fileName: file.originalname, mimeType: file.mimetype, fileSize: file.size };
  }
}
