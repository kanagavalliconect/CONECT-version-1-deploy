import { BadRequestException, Body, Controller, Get, Param, Patch, Post, Query, Res, UploadedFile, UseGuards, UseInterceptors, UsePipes, ValidationPipe } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { Response } from 'express';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { LessonPlansService } from './lesson-plans.service';
import { CreateLessonHomeworkDto, LessonPlanTemplateDto, LessonPlanTermDto, ReviewLessonPlanDto, SaveLessonPlanDto, UpdateLessonProgressDto } from './dto/lesson-plan.dto';
import { r2Storage } from '../feeds/r2-storage.service';

@Controller('lesson-plans')
@UseGuards(JwtAuthGuard, RolesGuard)
@UsePipes(new ValidationPipe({ transform: true, whitelist: true, forbidNonWhitelisted: true }))
@Roles('ADMIN', 'TEACHER', 'STUDENT', 'PARENT')
export class LessonPlansController {
  constructor(private readonly service: LessonPlansService) {}

  @Get() list(@CurrentUser() user: JwtUser, @Query() query: Record<string, string>) {
    return this.service.list(user, query);
  }

  @Get('summary') summary(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) {
    return this.service.summary(user, childId);
  }

  @Get('options') options(@CurrentUser() user: JwtUser) {
    return this.service.options(user);
  }

  @Get('reports') @Roles('ADMIN') reports(@CurrentUser() user: JwtUser, @Query() query: Record<string, string>) {
    return this.service.reports(user, query);
  }

  @Get('reports/export') @Roles('ADMIN')
  async exportReport(@CurrentUser() user: JwtUser, @Query('format') format: string, @Query() query: Record<string, string>, @Res() response: Response) {
    const result = await this.service.exportReport(user, format, query);
    response.setHeader('Content-Type', result.contentType);
    response.setHeader('Content-Disposition', `attachment; filename="${result.fileName}"`);
    response.send(result.buffer);
  }

  @Get('terms') terms(@CurrentUser() user: JwtUser) {
    return this.service.terms(user);
  }

  @Post('terms') @Roles('ADMIN') createTerm(@CurrentUser() user: JwtUser, @Body() dto: LessonPlanTermDto) {
    return this.service.createTerm(user, dto);
  }

  @Patch('terms/:id') @Roles('ADMIN') updateTerm(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: LessonPlanTermDto) {
    return this.service.updateTerm(user, id, dto);
  }

  @Get('templates') templates(@CurrentUser() user: JwtUser) {
    return this.service.templates(user);
  }

  @Post('templates') @Roles('ADMIN') createTemplate(@CurrentUser() user: JwtUser, @Body() dto: LessonPlanTemplateDto) {
    return this.service.createTemplate(user, dto);
  }

  @Post('upload') @Roles('TEACHER')
  @UseInterceptors(FileInterceptor('file', {
    limits: { fileSize: 20 * 1024 * 1024 },
    fileFilter: (_req, file, callback) => {
      const allowed = new Set(['application/pdf', 'image/jpeg', 'image/png', 'image/webp', 'application/vnd.openxmlformats-officedocument.wordprocessingml.document', 'application/vnd.openxmlformats-officedocument.presentationml.presentation']);
      if (!allowed.has(file.mimetype)) return callback(new BadRequestException('Upload a PDF, image, DOCX or PPTX file.'), false);
      callback(null, true);
    },
  }))
  async upload(@CurrentUser() user: JwtUser, @UploadedFile() file: Express.Multer.File) {
    if (!file?.buffer) throw new BadRequestException('Please select a learning resource.');
    const publicUrl = await r2Storage.uploadBuffer({ buffer: file.buffer, ownerId: user.id, originalName: file.originalname, contentType: file.mimetype, folder: 'lesson-plans' });
    return { publicUrl, fileName: file.originalname, mimeType: file.mimetype, fileSize: file.size };
  }

  @Get(':id/history') history(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.service.history(user, id);
  }

  @Post() @Roles('TEACHER') create(@CurrentUser() user: JwtUser, @Body() dto: SaveLessonPlanDto) {
    return this.service.create(user, dto);
  }

  @Patch(':id') @Roles('TEACHER') update(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: SaveLessonPlanDto) {
    return this.service.update(user, id, dto);
  }

  @Post(':id/submit') @Roles('TEACHER') submit(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.service.submit(user, id);
  }

  @Post(':id/review') @Roles('ADMIN') review(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: ReviewLessonPlanDto) {
    return this.service.review(user, id, dto);
  }

  @Post(':id/progress') @Roles('TEACHER') progress(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: UpdateLessonProgressDto) {
    return this.service.progress(user, id, dto);
  }

  @Post(':id/homework') @Roles('TEACHER') createHomework(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() dto: CreateLessonHomeworkDto) {
    return this.service.createHomework(user, id, dto);
  }
}
