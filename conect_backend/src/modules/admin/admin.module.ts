
import { Module } from '@nestjs/common';

import { AdminController } from './admin.controller';
import { AdminService } from './admin.service';
import { AdminAnalyticsV3Service } from './admin-analytics-v3.service';

import { StudentsController } from './students.controller';
import { StudentsService } from './students.service';

import { TeachersController } from './teachers.controller';
import { TeachersService } from './teachers.service';

import { ExamsController } from './exams.controller';
import { ExamsService } from './exams.service';

import { AdminFeesController } from './fees.controller';
import { AdminFeesService } from './fees.service';

import { AttendanceController } from './attendance.controller';
import { AttendanceService } from './attendance.service';

import { FeedAdminController } from './feed.controller';
import { FeedAdminService } from './feed.service';

import { SettingsController } from './settings.controller';
import { SettingsService } from './settings.service';

import { BulkImportController } from './bulk-import.controller';
import { BulkImportService } from './bulk-import.service';

import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { NotificationsModule } from '../notifications/notifications.module';
import { AuthModule } from '../auth/auth.module';
import { SubstituteAttendanceModule } from '../substitute-attendance/substitute-attendance.module';
import { AdminSubstituteAttendanceController } from './substitute-attendance.controller';

import { ReportsController } from './reports.controller';
import { ReportsService } from './reports.service';

import { SubjectsController } from './subjects.controller';
import { SubjectsService } from './subjects.service';

@Module({
  imports: [NotificationsModule, AuthModule, SubstituteAttendanceModule],
  controllers: [
    AdminController,
    StudentsController,
    TeachersController,
    ExamsController,
    AdminFeesController,
    AttendanceController,
    AdminSubstituteAttendanceController,
    FeedAdminController,
    SettingsController,
    BulkImportController,
    ReportsController,
    SubjectsController,
  ],
  providers: [
    AdminService,
    AdminAnalyticsV3Service,
    StudentsService,
    TeachersService,
    ExamsService,
    AdminFeesService,
    AttendanceService,
    FeedAdminService,
    SettingsService,
    BulkImportService,
    SchoolScopeService,
    ReportsService,
    SubjectsService,
  ],
  exports: [AdminService],
})
export class AdminModule {}
