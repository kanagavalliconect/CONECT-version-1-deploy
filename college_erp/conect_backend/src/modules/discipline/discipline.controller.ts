import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Post,
  Query,
  UploadedFiles,
  UseInterceptors,
  UseGuards,
} from '@nestjs/common';
import { FilesInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { extname } from 'path';
import * as fs from 'fs';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';
import { DisciplineService } from './discipline.service';
import {
  CreateCaseDto,
  ReviewCaseDto,
  AddActionDto,
  AppealDto,
  AppealDecisionDto,
  ReplyDto,
} from './dto/discipline.dto';

const ALL_ROLES = [
  'SUPER_ADMIN',
  'COLLEGE_ADMIN',
  'COLLEGE_FACULTY',
  'COLLEGE_STUDENT',
  'STUDENT',
  'PARENT',
] as const;
const ADMIN_ROLES = ['SUPER_ADMIN', 'COLLEGE_ADMIN'] as const;
const STAFF_ROLES = [
  'SUPER_ADMIN',
  'COLLEGE_ADMIN',
  'COLLEGE_FACULTY',
] as const;

@Controller('discipline')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('discipline')
@Roles(...ALL_ROLES)
export class DisciplineController {
  constructor(private service: DisciplineService) {}

  @Get('cases/stats')
  stats(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.stats(user, overrideCollegeId);
  }

  @Get('cases/analytics')
  @Roles(...ADMIN_ROLES)
  analytics(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.analytics(user, overrideCollegeId);
  }

  @Get('cases')
  list(
    @CurrentUser() user: JwtUser,
    @Query()
    q: {
      overrideCollegeId?: string;
      status?: string;
      severity?: string;
      departmentId?: string;
      page?: number;
      take?: number;
    },
  ) {
    return this.service.list(user, q);
  }

  @Get('cases/:id')
  getOne(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.getOne(user, id, overrideCollegeId);
  }

  @Post('cases')
  @Roles(...STAFF_ROLES)
  @UseInterceptors(
    FilesInterceptor('photos', 5, {
      storage: diskStorage({
        destination: './uploads/discipline',
        filename: (_req, file, cb) => {
          const unique = Date.now() + '-' + Math.round(Math.random() * 1e9);
          cb(null, unique + extname(file.originalname));
        },
      }),
    }),
  )
  create(
    @CurrentUser() user: JwtUser,
    @Body() dto: CreateCaseDto,
    @UploadedFiles() photos: Express.Multer.File[],
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    if (photos && photos.length > 0) {
      fs.mkdirSync('./uploads/discipline', { recursive: true });
      dto.attachmentUrls = photos.map(
        (p) => `/uploads/discipline/${p.filename}`,
      );
    }
    return this.service.create(user, dto, overrideCollegeId);
  }

  @Post('cases/:id/review')
  @Roles(...ADMIN_ROLES)
  review(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ReviewCaseDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.review(user, id, dto, overrideCollegeId);
  }

  @Post('cases/:id/action')
  @Roles(...ADMIN_ROLES)
  addAction(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: AddActionDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.addAction(user, id, dto, overrideCollegeId);
  }

  @Post('cases/:id/close')
  @Roles(...ADMIN_ROLES)
  close(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.close(user, id, overrideCollegeId);
  }

  @Delete('cases/:id')
  @Roles(...ADMIN_ROLES)
  deleteCase(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.delete(user, id, overrideCollegeId);
  }

  @Post('cases/:id/appeal')
  @Roles('COLLEGE_STUDENT', 'STUDENT')
  appeal(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: AppealDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.appeal(user, id, dto, overrideCollegeId);
  }

  @Post('cases/:id/reply')
  @Roles(...ALL_ROLES)
  reply(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ReplyDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.reply(user, id, dto, overrideCollegeId);
  }

  @Post('appeals/:appealId/decision')
  @Roles(...ADMIN_ROLES)
  decideAppeal(
    @CurrentUser() user: JwtUser,
    @Param('appealId') appealId: string,
    @Body() dto: AppealDecisionDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.service.decideAppeal(user, appealId, dto, overrideCollegeId);
  }
}
