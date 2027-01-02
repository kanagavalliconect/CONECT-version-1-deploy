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
  BadRequestException,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { LessonPlanService } from './lesson-plan.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  CreateLessonPlanDto,
  UpdateLessonPlanDto,
  LessonPlanQueryDto,
  ApproveLessonPlanDto,
  LessonPlanProgressDto,
} from './dto/lesson-plan.dto';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';

const MULTER_LIMITS = { fileSize: 15 * 1024 * 1024 };

@Controller('lesson-plans')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('lesson_plan')
@Roles(
  'SUPER_ADMIN',
  'COLLEGE_ADMIN',
  'COLLEGE_FACULTY',
  'COLLEGE_STUDENT',
  'PARENT',
  'STUDENT',
)
export class LessonPlanController {
  constructor(private lessonPlans: LessonPlanService) {}

  // ══════════════════════════════════════════════════════════════════════════
  // FACULTY — CRUD
  // ══════════════════════════════════════════════════════════════════════════

  @Post()
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  create(@CurrentUser() user: JwtUser, @Body() dto: CreateLessonPlanDto) {
    return this.lessonPlans.create(user, dto);
  }

  @Get()
  list(@CurrentUser() user: JwtUser, @Query() query: LessonPlanQueryDto) {
    return this.lessonPlans.list(user, query);
  }

  @Get(':id')
  getOne(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.lessonPlans.getOne(user, id);
  }

  @Patch(':id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: UpdateLessonPlanDto,
  ) {
    return this.lessonPlans.update(user, id, dto);
  }

  @Post(':id/submit')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  submit(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.lessonPlans.submit(user, id);
  }

  @Delete(':id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  remove(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.lessonPlans.remove(user, id);
  }

  @Get('teacher/options')
  @Roles('COLLEGE_FACULTY')
  teacherOptions(@CurrentUser() user: JwtUser) {
    return this.lessonPlans.getTeacherOptions(user);
  }

  @Get('teacher/batch-divisions')
  @Roles('COLLEGE_FACULTY')
  teacherBatchDivisions(@CurrentUser() user: JwtUser) {
    return this.lessonPlans.getTeacherBatchDivisions(user);
  }

  // ═══════════════════════════════════════════════════════════════════════════
  // ADMIN — REVIEW / APPROVE
  // ══════════════════════════════════════════════════════════════════════════

  @Post(':id/review')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  review(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ApproveLessonPlanDto,
  ) {
    return this.lessonPlans.review(user, id, dto);
  }

  // ══════════════════════════════════════════════════════════════════════════
  // EXECUTION PROGRESS (Faculty)
  // ══════════════════════════════════════════════════════════════════════════

  @Patch(':id/progress')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  progress(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: LessonPlanProgressDto,
  ) {
    return this.lessonPlans.updateProgress(user, id, dto);
  }

  // ══════════════════════════════════════════════════════════════════════════
  // ATTACHMENTS
  // ══════════════════════════════════════════════════════════════════════════

  @Post(':id/attachments')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  @UseInterceptors(FileInterceptor('file', { limits: MULTER_LIMITS }))
  uploadAttachment(
    @CurrentUser() user: JwtUser,
    @Param('id') lessonPlanId: string,
    @UploadedFile() file: Express.Multer.File,
  ) {
    if (!file) throw new BadRequestException('No file uploaded');
    return this.lessonPlans.uploadAttachment(user, lessonPlanId, file);
  }

  @Delete('attachments/:id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  deleteAttachment(
    @CurrentUser() user: JwtUser,
    @Param('id') attachmentId: string,
  ) {
    return this.lessonPlans.deleteAttachment(user, attachmentId);
  }

  // ══════════════════════════════════════════════════════════════════════════
  // DASHBOARD STATS
  // ══════════════════════════════════════════════════════════════════════════

  @Get('dashboard/stats')
  stats(@CurrentUser() user: JwtUser) {
    return this.lessonPlans.dashboardStats(user);
  }
}
