import { Module } from '@nestjs/common';
import { ReportsV3Controller } from './reports-v3.controller';
import { ReportsV3Service } from './reports-v3.service';
import { ExcelExportService } from './excel-export.service';
import { PdfExportService } from './pdf-export.service';
import { PrismaService } from '../../../database/prisma.service';
import { SchoolScopeService } from '../../../common/guards/school-scope.service';

@Module({
  controllers: [ReportsV3Controller],
  providers: [
    ReportsV3Service,
    ExcelExportService,
    PdfExportService,
    PrismaService,
    SchoolScopeService,
  ],
})
export class ReportsV3Module {}