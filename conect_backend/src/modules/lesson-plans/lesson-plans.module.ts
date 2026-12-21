import { Module } from '@nestjs/common';
import { NotificationsModule } from '../notifications/notifications.module';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { LessonPlansController } from './lesson-plans.controller';
import { LessonPlansService } from './lesson-plans.service';
import { LessonPlanRemindersService } from './lesson-plan-reminders.service';

@Module({
  imports: [NotificationsModule],
  controllers: [LessonPlansController],
  providers: [LessonPlansService, LessonPlanRemindersService, SchoolScopeService],
})
export class LessonPlansModule {}
