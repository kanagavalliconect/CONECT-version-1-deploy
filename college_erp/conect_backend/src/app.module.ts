import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import configuration from './config/configuration';
import { PrismaModule } from './database/prisma.module';
import { RedisModule } from './redis/redis.module';
import { AuthModule } from './modules/auth/auth.module';
import { GamesModule } from './modules/games/games.module';
import { CollegesModule } from './modules/colleges/colleges.module';
import { StaffModule } from './modules/staff/staff.module';
import { StudentModule } from './modules/student/student.module';
import { ParentModule } from './modules/parent/parent.module';
import { FeedModule } from './modules/feed/feed.module';
import { SubjectModule } from './modules/subject/subject.module';
import { TimetableModule } from './modules/timetable/timetable.module';
import { SubstitutionsModule } from './modules/substitutions/substitutions.module';
import { AttendanceModule } from './modules/attendance/attendance.module';
import { FeesModule } from './modules/fees/fees.module';
import { EventsModule } from './modules/events/events.module';
import { CareersModule } from './modules/careers/careers.module';
import { MeModule } from './modules/me/me.module';
import { ExamsModule } from './modules/exams/exams.module';
import { FeeHeadsModule } from './modules/feeheads/feeheads.module';
import { ClinicalModule } from './modules/clinical/clinical.module';
import { DisciplineModule } from './modules/discipline/discipline.module';
import { AdmissionsModule } from './modules/admissions/admissions.module';
import { NotificationsModule } from './modules/notifications/notifications.module';
import { HomeworkModule } from './modules/homework/homework.module';
import { ChatModule } from './modules/chat/chat.module';
import { PublicAdminModule } from './modules/public-admin/public-admin.module';
import { HostelModule } from './modules/hostel/hostel.module';
import { LessonPlanModule } from './modules/lesson-plan/lesson-plan.module';
import { AppController } from './app.controller';

@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      load: [configuration],
      envFilePath: '.env',
    }),
    PrismaModule,
    RedisModule,
    AuthModule,
    GamesModule,
    CollegesModule,
    StaffModule,
    StudentModule,
    ParentModule,
    SubjectModule,
    FeedModule,
    TimetableModule,
    SubstitutionsModule,
    AttendanceModule,
    FeesModule,
    EventsModule,
    CareersModule,
    MeModule,
    ExamsModule,
    FeeHeadsModule,
    ClinicalModule,
    DisciplineModule,
    AdmissionsModule,
    NotificationsModule,
    HomeworkModule,
    ChatModule,
    PublicAdminModule,
    HostelModule,
    LessonPlanModule,
  ],
  controllers: [AppController],
})
export class AppModule {}
