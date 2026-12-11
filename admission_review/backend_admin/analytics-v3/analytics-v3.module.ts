
import { Module } from '@nestjs/common';
import { AnalyticsV3Controller } from './analytics-v3.controller';
import { ChartsService } from './charts.service';
import { TimetableV3Service } from './timetable-v3.service';
import { HeatmapService } from './heatmap.service';
import { ComparisonService } from './comparison.service';
import { PrismaService } from '../../../database/prisma.service';
import { SchoolScopeService } from '../../../common/guards/school-scope.service';

@Module({
  controllers: [AnalyticsV3Controller],
  providers: [
    ChartsService,
    TimetableV3Service,
    HeatmapService,
    ComparisonService,
    PrismaService,
    SchoolScopeService,
  ],
  exports: [TimetableV3Service],
})
export class AnalyticsV3Module {}
