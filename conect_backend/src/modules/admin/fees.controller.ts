import {
  Body, Controller, Get, Param, Patch, Post, Query, Res, UseGuards,
} from '@nestjs/common';
import { Response } from 'express';
import { AdminFeesService } from './fees.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/fees')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'COLLEGE_ADMIN', 'SUPER_ADMIN')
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

  @Get('payments/report')
  transactionReport(
    @CurrentUser() u: JwtUser,
    @Query('from') from?: string,
    @Query('to') to?: string,
  ) {
    return this.fees.transactionReport(u, from, to);
  }

  @Get('payments/report/export')
  async exportTransactionReport(
    @CurrentUser() u: JwtUser,
    @Res() res: Response,
    @Query('from') from?: string,
    @Query('to') to?: string,
  ) {
    const workbook = await this.fees.transactionReportWorkbook(u, from, to);
    res.setHeader(
      'Content-Type',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    res.setHeader(
      'Content-Disposition',
      'attachment; filename="date-wise-transactions.xlsx"',
    );
    res.setHeader('Content-Length', workbook.length);
    res.end(workbook);
  }

  @Get('by-class/:classRoomId')
  classWiseDetail(
    @CurrentUser() u: JwtUser,
    @Param('classRoomId') classRoomId: string,
    @Query('status') status?: string,
  ) {
    return this.fees.classWiseFeeDetail(u, classRoomId, status);
  }

  @Get('payments/pending')
  pendingPayments(
    @CurrentUser() u: JwtUser,
    @Query('page') page = '1',
    @Query('limit') limit = '30',
  ) {
    return this.fees.pendingPayments(u, +page, +limit);
  }

  @Patch('payments/:paymentId/verify')
  verifyPayment(
    @CurrentUser() u: JwtUser,
    @Param('paymentId') paymentId: string,
  ) {
    return this.fees.verifyPayment(u, paymentId);
  }

  @Patch('payments/:paymentId/reject')
  rejectPayment(
    @CurrentUser() u: JwtUser,
    @Param('paymentId') paymentId: string,
    @Body() body: { reason: string },
  ) {
    return this.fees.rejectPayment(u, paymentId, body.reason ?? '');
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
      bankName?: string;
      instrumentNumber?: string;
      instrumentDate?: string;
      proofUrl?: string;
      collectedAt?: string;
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
