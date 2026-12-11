import { Controller, Get, Query, Res, UseGuards } from '@nestjs/common';
import { Response } from 'express';
import { ReportsService } from './reports.service';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/reports')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class ReportsController {
  constructor(private reports: ReportsService) {}

  private send(res: Response, buf: Buffer, filename: string) {
    res.setHeader('Content-Type', 'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet');
    res.setHeader('Content-Disposition', `attachment; filename="${filename}"`);
    res.setHeader('Content-Length', buf.length);
    res.end(buf);
  }

  @Get('attendance')
  async attendance(@CurrentUser() u: JwtUser, @Res() res: Response, @Query('from') from: string, @Query('to') to: string) {
    const buf = await this.reports.attendanceReport(u, from, to);
    this.send(res, buf, `attendance-${from}-to-${to}.xlsx`);
  }

  @Get('fees')
  async fees(@CurrentUser() u: JwtUser, @Res() res: Response, @Query('from') from?: string, @Query('to') to?: string) {
    const buf = await this.reports.feeReport(u, from, to);
    const suffix = from && to ? `-${from}-to-${to}` : '';
    this.send(res, buf, `fees${suffix}.xlsx`);
  }

  @Get('export')
async exportInstitutionData(
  @CurrentUser() u: JwtUser,
  @Res() res: Response,
  @Query('type') type = 'all',
  @Query('classRoomId') classRoomId?: string,
  @Query('academicYear') academicYear?: string,
  @Query('status') status?: string,
  @Query('gender') gender?: string,
  @Query('specialization') specialization?: string,
  @Query('subject') subject?: string,
  @Query('designation') designation?: string,
  @Query('department') department?: string,
) {
  const buf = await this.reports.exportInstitutionData(u, {
    type,
    classRoomId,
    academicYear,
    status,
    gender,
    specialization,
    subject,
    designation,
    department,
  });

  const safeType = type.replace(/[^a-z0-9_-]/gi, '');
  this.send(res, buf, `institution-${safeType || 'all'}-data.xlsx`);
}

  @Get('academic')
  async academic(@CurrentUser() u: JwtUser, @Res() res: Response, @Query('examId') examId?: string) {
    const buf = await this.reports.academicReport(u, examId);
    this.send(res, buf, `academic${examId ? `-${examId}` : ''}.xlsx`);
  }

  @Get('teachers')
  async teachers(@CurrentUser() u: JwtUser, @Res() res: Response, @Query('from') from: string, @Query('to') to: string) {
    const buf = await this.reports.teacherReport(u, from, to);
    this.send(res, buf, `teacher-attendance-${from}-to-${to}.xlsx`);
  }

  @Get('institution')
  async institution(@CurrentUser() u: JwtUser, @Res() res: Response) {
    const buf = await this.reports.institutionReport(u);
    this.send(res, buf, `institution-overview.xlsx`);
  }
}
