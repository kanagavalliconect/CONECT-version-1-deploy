import {
  Controller, Get, Param, Query, Res, UseGuards,
} from '@nestjs/common';
import { Response } from 'express';
import { ReportsV3Service } from './reports-v3.service';
import { ExcelExportService } from './excel-export.service';
import { PdfExportService } from './pdf-export.service';
import { ReportQueryDto } from './dto/report-query.dto';
import { JwtAuthGuard } from '../../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../../common/guards/roles.guard';
import { Roles } from '../../../common/decorators/roles.decorator';
import { CurrentUser } from '../../../common/decorators/current-user.decorator';
import { JwtUser } from '../../../common/interfaces/jwt-user.interface';
import { PrismaService } from '../../../database/prisma.service';

@Controller('admin/reports/v3')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN')
export class ReportsV3Controller {
  constructor(
    private svc: ReportsV3Service,
    private excel: ExcelExportService,
    private pdf: PdfExportService,
    private prisma: PrismaService,
  ) {}

  @Get(':reportKey')
  async list(
    @CurrentUser() user: JwtUser,
    @Param('reportKey') reportKey: string,
    @Query() q: ReportQueryDto,
  ) {
    return this.svc.runReport(user, reportKey, q);
  }

  @Get(':reportKey/export')
  async export(
    @CurrentUser() user: JwtUser,
    @Param('reportKey') reportKey: string,
    @Query() q: ReportQueryDto,
    @Res() res: Response,
  ) {
    const result = await this.svc.runReport(user, reportKey, q);

    const school = await this.prisma.school.findUnique({
      where: { id: user.schoolId },
      select: { name: true, logoUrl: true, academicYear: true },
    });

    const safeName = result.title.toLowerCase().replace(/\s+/g, '-');
    const timestamp = new Date().toISOString().split('T')[0];

    if (q.format === 'pdf') {
      const buf = await this.pdf.build({
        title: result.title,
        subtitle: `${q.from ?? 'start'} → ${q.to ?? 'today'}`,
        institution: school?.name ?? 'Institution',
        academicYear: school?.academicYear,
        generatedAt: new Date(),
        columns: this.columnsFrom(result.rows),
        rows: result.rows,
      });
      res.setHeader('Content-Type', 'application/pdf');
      res.setHeader(
        'Content-Disposition',
        `attachment; filename="${safeName}-${timestamp}.pdf"`,
      );
      res.end(buf);
      return;
    }

    const buf = this.excel.build(result.title, result.rows, result.title);
    res.setHeader(
      'Content-Type',
      'application/vnd.openxmlformats-officedocument.spreadsheetml.sheet',
    );
    res.setHeader(
      'Content-Disposition',
      `attachment; filename="${safeName}-${timestamp}.xlsx"`,
    );
    res.end(buf);
  }

  private columnsFrom(rows: Record<string, any>[]) {
    if (rows.length === 0) return [];
    return Object.keys(rows[0]).map((k) => ({
      key: k,
      label: this.prettify(k),
      width: 1,
    }));
  }

  private prettify(key: string) {
    return key
      .replace(/([A-Z])/g, ' $1')
      .replace(/^./, (s) => s.toUpperCase())
      .trim();
  }
}