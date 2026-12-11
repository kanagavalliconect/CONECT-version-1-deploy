import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { FeesService } from './fees.service';
import {
  AssignFeesDto,
  BulkAssignFeesDto,
  CollectPaymentDto,
  CreateInstallmentsDto,
  RefundPaymentDto,
  SaveFeeSettingsDto,
  SendRemindersDto,
} from './dto/fees.dto';

@Controller('colleges/:collegeId/fees')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
export class FeesController {
  constructor(private readonly fees: FeesService) {}

  @Get('dashboard')
  dashboard(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('academicYear') academicYear?: string,
  ) {
    return this.fees.dashboard(user, collegeId, academicYear);
  }

  @Get('filters')
  filters(@CurrentUser() user: JwtUser, @Param('collegeId') collegeId: string) {
    return this.fees.filters(user, collegeId);
  }

  @Get('students')
  students(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('search') search?: string,
    @Query('status') status?: string,
    @Query('department') department?: string,
    @Query('academicYear') academicYear?: string,
  ) {
    return this.fees.students(
      user,
      { search, status, department, academicYear },
      collegeId,
    );
  }

  @Post('assign')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  assign(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: AssignFeesDto,
  ) {
    return this.fees.assign(user, dto, collegeId);
  }

  @Post('assign/bulk')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  bulkAssign(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: BulkAssignFeesDto,
  ) {
    return this.fees.bulkAssign(user, dto, collegeId);
  }

  @Get('defaulters')
  defaulters(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
  ) {
    return this.fees.defaulters(user, collegeId);
  }

  @Post('reminders')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  sendReminders(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: SendRemindersDto,
  ) {
    return this.fees.sendReminders(user, dto, collegeId);
  }

  @Post('apply-late-fees')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  applyLateFees(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
  ) {
    return this.fees.applyLateFees(user, collegeId);
  }

  @Post(':studentFeeId/installments')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  createInstallments(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Param('studentFeeId') studentFeeId: string,
    @Body() dto: CreateInstallmentsDto,
  ) {
    return this.fees.createInstallments(user, studentFeeId, dto, collegeId);
  }

  @Get(':studentFeeId/installments')
  listInstallments(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Param('studentFeeId') studentFeeId: string,
  ) {
    return this.fees.listInstallments(user, studentFeeId, collegeId);
  }

  @Post('collect')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  collect(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: CollectPaymentDto,
  ) {
    return this.fees.collect(user, dto, collegeId);
  }

  @Post('refund')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  refund(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: RefundPaymentDto,
  ) {
    return this.fees.refund(user, dto, collegeId);
  }

  @Get('receipts')
  receipts(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('search') search?: string,
    @Query('status') status?: string,
    @Query('feeType') feeType?: string,
  ) {
    return this.fees.receipts(user, { search, status, feeType }, collegeId);
  }

  @Get('receipts/:id')
  receipt(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Param('id') id: string,
  ) {
    return this.fees.receipt(user, id, collegeId);
  }

  @Get('reports')
  reports(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('period') period?: string,
    @Query('academicYear') academicYear?: string,
  ) {
    return this.fees.reports(user, { period, academicYear }, collegeId);
  }

  @Get('settings')
  getSettings(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
  ) {
    return this.fees.getSettings(user, collegeId);
  }

  @Put('settings')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  saveSettings(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: SaveFeeSettingsDto,
  ) {
    return this.fees.saveSettings(user, dto, collegeId);
  }
}
