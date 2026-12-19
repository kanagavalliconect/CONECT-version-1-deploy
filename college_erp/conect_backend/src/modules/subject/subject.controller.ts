import {
  Body,
  Controller,
  Delete,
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
import { SubjectService } from './subject.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { CreateSubjectDto } from './dto/create-subject.dto';
import { diskStorage } from 'multer';
import { extname } from 'path';

@Controller('subjects')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
export class SubjectController {
  constructor(private subjectService: SubjectService) {}

  // ═════════════════════════════════════════════════════════════
  // SINGLE SUBJECT CRUD
  // ═════════════════════════════════════════════════════════════

  @Post()
  create(@CurrentUser() user: JwtUser, @Body() dto: CreateSubjectDto) {
    return this.subjectService.create(user, dto);
  }

  @Get()
  list(@CurrentUser() user: JwtUser, @Query('collegeId') collegeId: string) {
    return this.subjectService.list(user, collegeId);
  }

  @Get(':id')
  getById(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.subjectService.getById(user, id);
  }

  @Patch(':id')
  update(@CurrentUser() user: JwtUser, @Param('id') id: string, @Body() body: any) {
    return this.subjectService.update(user, id, body);
  }

  @Delete(':id')
  delete(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.subjectService.delete(user, id);
  }

  // ═════════════════════════════════════════════════════════════
  // BULK IMPORT (CSV)
  // ═════════════════════════════════════════════════════════════

  @Post('bulk-import')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  @UseInterceptors(
    FileInterceptor('file', {
      storage: diskStorage({
        destination: './uploads/imports',
        filename: (_req, file, cb) => {
          const unique = Date.now() + '-' + Math.round(Math.random() * 1e9);
          cb(null, unique + extname(file.originalname));
        },
      }),
      limits: { fileSize: 5 * 1024 * 1024 },
    }),
  )
  bulkImport(
    @CurrentUser() user: JwtUser,
    @UploadedFile() file: Express.Multer.File,
    @Body() body: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.subjectService.bulkImport(user, file, body, overrideCollegeId);
  }
}
