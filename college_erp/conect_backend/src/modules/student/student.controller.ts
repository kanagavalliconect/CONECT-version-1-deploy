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
  UseInterceptors,
  UseGuards,
} from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import { diskStorage } from 'multer';
import { extname } from 'path';
import { StudentService } from './student.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';
import { CreateLoginDto } from './dto/create-login.dto';
import { ResetPasswordDto } from './dto/reset-password.dto';

@Controller('students')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('student_mgmt')
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
export class StudentController {
  constructor(private student: StudentService) {}

  // ════════════════════════════════════════════════════════════
  // STUDENT LIST / ONE / STATS
  // ════════════════════════════════════════════════════════════

  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Query()
    query: {
      status?: string;
      department?: string;
      course?: string;
      semester?: number;
      search?: string;
      overrideCollegeId?: string;
      page?: number;
      take?: number;
    },
  ) {
    return this.student.list(user, query);
  }

  @Get('stats')
  stats(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.stats(user, overrideCollegeId);
  }

  @Get(':id')
  getOne(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.getOne(user, id, overrideCollegeId);
  }

  // ════════════════════════════════════════════════════════════
  // CREATE / UPDATE
  // ════════════════════════════════════════════════════════════

  @Post()
  create(@CurrentUser() user: JwtUser, @Body() dto: any) {
    return this.student.create(user, dto);
  }

  @Post('sync-semester-cache')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  syncSemesterCache(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.backfillSemesterCache(user, overrideCollegeId);
  }

  @Post('promote')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  promote(
    @CurrentUser() user: JwtUser,
    @Body() dto: { targetYearId: string },
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.promoteToYear(user, dto?.targetYearId, overrideCollegeId);
  }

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
    return this.student.bulkImport(user, file, body, overrideCollegeId);
  }

  @Patch(':id')
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.update(user, id, dto, overrideCollegeId);
  }

  @Delete(':id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  remove(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.remove(user, id, overrideCollegeId);
  }

  // ════════════════════════════════════════════════════════════
  // LOGIN / CREDENTIALS
  // ════════════════════════════════════════════════════════════

  @Post(':id/create-login')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  createLogin(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: CreateLoginDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.createLogin(user, id, dto, overrideCollegeId);
  }

  @Post(':id/parent-login')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  createParentLogin(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: CreateLoginDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.createParentLogin(user, id, dto, overrideCollegeId);
  }

  @Post(':id/reset-password')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  resetPassword(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ResetPasswordDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.resetPassword(user, id, dto, overrideCollegeId);
  }

  // ════════════════════════════════════════════════════════════
  // ENROLLMENT
  // ════════════════════════════════════════════════════════════

  @Post('enrollments/bulk')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  bulkEnroll(
    @CurrentUser() user: JwtUser,
    @Body() dto: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.bulkEnroll(user, dto, overrideCollegeId);
  }

  @Get(':id/enrollments')
  listEnrollments(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.listEnrollments(user, id, overrideCollegeId);
  }

  @Post(':id/enrollments')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  enroll(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.enrollStudent(user, id, dto, overrideCollegeId);
  }

  @Delete(':id/enrollments/:enrollmentId')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  removeEnrollment(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('enrollmentId') enrollmentId: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.student.removeEnrollment(
      user,
      id,
      enrollmentId,
      overrideCollegeId,
    );
  }
}
