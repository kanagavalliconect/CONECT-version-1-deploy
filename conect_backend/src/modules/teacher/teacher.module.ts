
import { Module } from '@nestjs/common';

import { TeacherController } from './teacher.controller';
import { TeacherService } from './teacher.service';

import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { AdminExamReviewController } from './admin-exam-review.controller';
import { SubstituteAttendanceModule } from '../substitute-attendance/substitute-attendance.module';
import { TeacherSubstituteAttendanceController } from './substitute-attendance.controller';
import { NotificationsModule } from '../notifications/notifications.module';

@Module({
  imports: [SubstituteAttendanceModule, NotificationsModule],
  controllers: [
    TeacherController,
    AdminExamReviewController,
    TeacherSubstituteAttendanceController,
  ],
  providers: [
    TeacherService,
    SchoolScopeService,
    ],
})
export class TeacherModule {}
