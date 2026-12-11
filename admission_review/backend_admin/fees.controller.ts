import {
  Body, Controller, Get, Param, Post, Query, UseGuards,
} from '@nestjs/common';
import { AdminFeesService } from './fees.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/fees')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class AdminFeesController {
  constructor(private fees: AdminFeesService) {}

  // --------------------------------------------------
  // STATIC GET ROUTES — must be declared BEFORE ':id'
  // --------------------------------------------------

  @Get('dashboard')
  dashboard(@CurrentUser() u: JwtUser) {
    return this.fees.dashboard(u);
  }

  @Get('assignable-students')
  assignableStudents(@CurrentUser() u: JwtUser) {
    return this.fees.assignableStudents(u);
  }

  @Get('assignments')
  assignmentHistory(@CurrentUser() u: JwtUser) {
    return this.fees.assignmentHistory(u);
  }

  @Get('analytics/summary')
  analytics(@CurrentUser() u: JwtUser) {
    return this.fees.analytics(u);
  }

  @Get('by-class/:classRoomId')
  classWiseDetail(
    @CurrentUser() u: JwtUser,
    @Param('classRoomId') classRoomId: string,
    @Query('status') status?: string,
  ) {
    return this.fees.classWiseFeeDetail(u, classRoomId, status);
  }

  @Get()
  list(
    @CurrentUser() u: JwtUser,
    @Query('status') status?: string,
    @Query('search') search?: string,
    @Query('page') page = '1',
    @Query('limit') limit = '20',
  ) {
    return this.fees.list(u, {
      status,
      search,
      page: +page,
      limit: +limit,
    });
  }

  // --------------------------------------------------
  // PARAMETRIC GET ROUTE — must be declared LAST
  // --------------------------------------------------

  @Get(':id')
  detail(@CurrentUser() u: JwtUser, @Param('id') id: string) {
    return this.fees.detail(u, id);
  }

  // --------------------------------------------------
  // POST ROUTES — no GET conflict, order doesn't matter
  // --------------------------------------------------

  @Post(':id/collect')
  collect(
    @CurrentUser() u: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      amount: number;
      paymentMode?: string;
      note?: string;
      reference?: string;
    },
  ) {
    return this.fees.collect(u, id, body);
  }

  @Post('assign')
  assign(
    @CurrentUser() u: JwtUser,
    @Body()
    body: {
      title: string;
      category?: string;
      amount: number;
      dueDate: string;
      assignTo:
        | 'CLASS'
        | 'SELECTED_STUDENTS'
        | 'ALL_ACTIVE_STUDENTS';
      classRoomId?: string;
      studentUserIds?: string[];
      installments?: Array<{
        amount: number;
        dueDate: string;
        remarks?: string;
      }>;
    },
  ) {
    return this.fees.assign(u, body);
  }

  @Post()
  create(
    @CurrentUser() u: JwtUser,
    @Body()
    body: {
      studentUserId: string;
      title: string;
      amount: number;
      dueDate: string;
      status?: string;
    },
  ) {
    return this.fees.create(u, body);
  }
}