import { BadRequestException, Body, Controller, Delete, Get, Param, Patch, Post, Query, UploadedFile, UploadedFiles, UseGuards, UseInterceptors } from '@nestjs/common';
import { FileInterceptor, FilesInterceptor } from '@nestjs/platform-express';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { Roles } from '../../common/decorators/roles.decorator';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { PreviousYearQuestionPapersService } from './previous-year-question-papers.service';

const MAX_FILE_BYTES = 40 * 1024 * 1024;
const ALLOWED_EXTENSIONS = new Set(['.pdf', '.jpg', '.jpeg', '.png', '.webp', '.doc', '.docx', '.ppt', '.pptx', '.xls', '.xlsx', '.txt', '.rtf', '.odt', '.ods']);
const uploadOptions = {
  limits: { fileSize: MAX_FILE_BYTES },
  fileFilter: (_request: unknown, file: Express.Multer.File, done: (error: Error | null, acceptFile: boolean) => void) => {
    const extension = file.originalname.includes('.') ? `.${file.originalname.split('.').pop()!.toLowerCase()}` : '';
    if (!ALLOWED_EXTENSIONS.has(extension)) return done(new BadRequestException('Upload a PDF, image, Word, PowerPoint, Excel, text or OpenDocument file.'), false);
    done(null, true);
  },
};

@Controller('previous-year-question-papers')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'TEACHER', 'STUDENT', 'PARENT')
export class PreviousYearQuestionPapersController {
  constructor(private readonly papers: PreviousYearQuestionPapersService) {}

  @Get('dashboard') dashboard(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) { return this.papers.dashboard(user, childId); }
  @Get('options') options(@CurrentUser() user: JwtUser, @Query('childId') childId?: string) { return this.papers.options(user, childId); }
  @Get() list(@CurrentUser() user: JwtUser, @Query() query: Record<string, string | undefined>) { return this.papers.list(user, query); }
  @Post('upload')
  @Roles('ADMIN', 'TEACHER')
  @UseInterceptors(FilesInterceptor('files', 10, uploadOptions))
  upload(@CurrentUser() user: JwtUser, @Body() body: any, @UploadedFiles() files: Express.Multer.File[]) { return this.papers.upload(user, body, files); }
  @Patch(':id')
  @Roles('ADMIN', 'TEACHER')
  update(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) { return this.papers.update(user, id, body); }
  @Post(':id/replace')
  @Roles('ADMIN', 'TEACHER')
  @UseInterceptors(FileInterceptor('file', uploadOptions))
  replace(@CurrentUser() user: JwtUser, @Param('id') id: string, @UploadedFile() file: Express.Multer.File) { return this.papers.replace(user, id, file); }
  @Patch(':id/publish')
  @Roles('ADMIN', 'TEACHER')
  publish(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body('publish') publish: boolean) { return this.papers.publish(user, id, publish); }
  @Delete(':id')
  @Roles('ADMIN', 'TEACHER')
  remove(@CurrentUser() user: JwtUser, @Param('id') id: string) { return this.papers.remove(user, id); }
  @Get(':id/file') file(@CurrentUser() user: JwtUser, @Param('id') id: string, @Query('childId') childId?: string) { return this.papers.fileUrl(user, id, childId); }
}
