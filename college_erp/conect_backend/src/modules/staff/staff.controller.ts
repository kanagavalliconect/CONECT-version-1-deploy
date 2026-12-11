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
import { StaffService } from './staff.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { CreateStaffDto } from './dto/create-staff.dto';
import { UpdateStaffDto } from './dto/update-staff.dto';
import { StaffLeaveDto, ApproveLeaveDto } from './dto/staff-leave.dto';
import { StaffPayrollDto, PayPayrollDto } from './dto/staff-payroll.dto';
import { CreateTeachingAssignmentDto } from './dto/teaching-assignment.dto';
import { CreateLoginDto } from './dto/create-login.dto';
import { ResetPasswordDto } from './dto/reset-password.dto';
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';

@Controller('staff')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('staff')
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
export class StaffController {
  constructor(private staff: StaffService) {}

  // ══════════════════════════════════════════════════════
  // STAFF LIST / ONE
  // ══════════════════════════════════════════════════════

  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Query()
    query: {
      role?: string;
      status?: string;
      department?: string;
      search?: string;
      overrideCollegeId?: string;
      page?: number;
      take?: number;
    },
  ) {
    return this.staff.list(user, query);
  }

  @Get('stats')
  stats(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.stats(user, overrideCollegeId);
  }

  // ══════════════════════════════════════════════════════
  // TEACHING ASSIGNMENTS (Teacher → Subject)
  // ══════════════════════════════════════════════════════

  @Get('teaching-assignments')
  listTeachingAssignments(
    @CurrentUser() user: JwtUser,
    @Query()
    query: {
      staffId?: string;
      courseOfferingId?: string;
      semesterId?: string;
      overrideCollegeId?: string;
    },
  ) {
    return this.staff.listTeachingAssignments(user, query);
  }

  @Post('teaching-assignments')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  createTeachingAssignment(
    @CurrentUser() user: JwtUser,
    @Body() dto: CreateTeachingAssignmentDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.createTeachingAssignment(user, dto, overrideCollegeId);
  }

  @Delete('teaching-assignments/:id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  deleteTeachingAssignment(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.deleteTeachingAssignment(user, id, overrideCollegeId);
  }

  // ══════════════════════════════════════════════════════
  // CREATE / UPDATE / OFFBOARD
  // ══════════════════════════════════════════════════════

  @Post()
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  create(@CurrentUser() user: JwtUser, @Body() dto: CreateStaffDto) {
    return this.staff.create(user, dto);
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
    return this.staff.bulkImport(user, file, body, overrideCollegeId);
  }

  @Patch(':id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: UpdateStaffDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.update(user, id, dto, overrideCollegeId);
  }

  @Patch(':id/offboard')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  offboard(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.offboard(user, id, overrideCollegeId);
  }

  @Patch(':id/activate')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  activate(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.setActive(user, id, true, overrideCollegeId);
  }

  @Patch(':id/deactivate')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  deactivate(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.setActive(user, id, false, overrideCollegeId);
  }

  @Delete(':id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  remove(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.remove(user, id, overrideCollegeId);
  }

  @Post(':id/create-login')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  createLogin(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: CreateLoginDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.createLogin(user, id, dto, overrideCollegeId);
  }

  @Post(':id/reset-password')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  resetPassword(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ResetPasswordDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.resetPassword(user, id, dto, overrideCollegeId);
  }

  // ══════════════════════════════════════════════════════
  // LEAVE
  // ══════════════════════════════════════════════════════

  @Post('leave')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  applyLeave(@CurrentUser() user: JwtUser, @Body() dto: StaffLeaveDto) {
    return this.staff.applyLeave(user, dto);
  }

  @Get('leave')
  listLeaves(
    @CurrentUser() user: JwtUser,
    @Query()
    query: {
      staffId?: string;
      status?: string;
      overrideCollegeId?: string;
    },
  ) {
    return this.staff.listLeaves(user, query);
  }

  @Patch('leave/:id/approve')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  approveLeave(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ApproveLeaveDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.approveLeave(user, id, dto, overrideCollegeId);
  }

  // ══════════════════════════════════════════════════════
  // PAYROLL
  // ══════════════════════════════════════════════════════

  @Post('payroll')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  runPayroll(
    @CurrentUser() user: JwtUser,
    @Body() dto: StaffPayrollDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.runPayroll(user, dto, overrideCollegeId);
  }

  @Get('payroll')
  listPayroll(
    @CurrentUser() user: JwtUser,
    @Query()
    query: {
      staffId?: string;
      month?: number;
      year?: number;
      status?: string;
      overrideCollegeId?: string;
    },
  ) {
    return this.staff.listPayroll(user, query);
  }

  @Patch('payroll/:id/pay')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  payPayroll(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: PayPayrollDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.payPayroll(user, id, dto, overrideCollegeId);
  }

  // ══════════════════════════════════════════════════════
  // ATTENDANCE
  // ══════════════════════════════════════════════════════

  @Post('attendance')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  markAttendance(
    @CurrentUser() user: JwtUser,
    @Body()
    dto: {
      staffId: string;
      date: string;
      status: string;
      checkIn?: string;
      checkOut?: string;
    },
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.markAttendance(user, dto, overrideCollegeId);
  }

  @Get('attendance')
  listAttendance(
    @CurrentUser() user: JwtUser,
    @Query()
    query: {
      staffId?: string;
      startDate?: string;
      endDate?: string;
      status?: string;
      overrideCollegeId?: string;
    },
  ) {
    return this.staff.listAttendance(user, query);
  }

  // ══════════════════════════════════════════════════════
  // STAFF DETAIL (keep last: static routes above must match first)
  // ══════════════════════════════════════════════════════

  @Get(':id')
  getOne(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.staff.getOne(user, id, overrideCollegeId);
  }
}
