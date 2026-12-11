
import { Module } from '@nestjs/common';
import { AnalyticsV3Module } from '../admin/analytics-v3/analytics-v3.module';
import { TimetableController } from './timetable.controller';

@Module({
  imports: [AnalyticsV3Module],
  controllers: [TimetableController],
})
export class TimetableModule {}
