import { Module } from '@nestjs/common';
import { ConfigModule } from '@nestjs/config';
import { resolve } from 'path';
import configuration from './config/configuration';
import { PrismaModule } from './database/prisma.module';
import { RedisModule } from './redis/redis.module';
import { AuthModule } from './modules/auth/auth.module';
import { FeedsModule } from './modules/feeds/feeds.module';
import { CampusModule } from './modules/campus/campus.module';
import { CareersModule } from './modules/careers/careers.module';
import { EventsModule } from './modules/events/events.module';
import { GamesModule } from './modules/games/games.module';
import { ChatModule } from './modules/chat/chat.module';
import { SchoolsModule } from './modules/schools/schools.module';
import { CollegesModule } from './modules/colleges/colleges.module';
import { AdminModule } from './modules/admin/admin.module';
import { SocialChatModule } from './modules/social-chat/social-chat.module';
import { AnnouncementsModule } from './announcements/announcements.module';
import { UsersModule } from './users/users.module';
import { ReportsModule } from './admin/reports/reports.module';
import { ModerationController } from './modules/feed-admin/moderation.controller';
import { PostsController } from './modules/posts/posts.controller';
import { AppController } from './app.controller';
import { AppService } from './app.service';
import { SuperAdminModerationController } from './modules/feed-admin/super-admin-moderation.controller';
import { ReportsV3Module } from './modules/admin/reports-v3/reports-v3.module';
import { AnalyticsV3Module } from './modules/admin/analytics-v3/analytics-v3.module';
import { TimetableModule } from './modules/timetable/timetable.module';
import { TeacherModule } from './modules/teacher/teacher.module';
import { FollowsModule } from './modules/follows/follows.module';
import { NotificationsModule } from './modules/notifications/notifications.module';
import { DisciplineModule } from './features/discipline/discipline.module';
import { AboutSchoolModule } from './modules/about-school/about-school.module';
import { AdmissionsModule } from './modules/admissions/admissions.module';
import { CommunityModule } from './modules/community/community.module';
import { StoreModule } from './modules/store/store.module';
import { SubscriptionsModule } from './modules/subscriptions/subscriptions.module';
import { LessonPlansModule } from './modules/lesson-plans/lesson-plans.module';
import { SchoolTransportModule } from './modules/school-transport/school-transport.module';
import { FeedbackModule } from './modules/feedback/feedback.module';
import { SchoolHostelModule } from './modules/school-hostel/school-hostel.module';
import { GalleryModule } from './modules/gallery/gallery.module';
import { SchoolLeavesModule } from './modules/school-leaves/school-leaves.module';
import { SchoolLostFoundModule } from './modules/school-lost-found/school-lost-found.module';
import { VirtualClassroomModule } from './modules/virtual-classroom/virtual-classroom.module';
import { ScholarshipsModule } from './modules/scholarships/scholarships.module';
import { TaskManagementModule } from './modules/task-management/task-management.module';
import { LearningResourcesModule } from './modules/learning-resources/learning-resources.module';
import { CreditsModule } from './modules/credits/credits.module';
import { VisitorPassesModule } from './modules/visitor-passes/visitor-passes.module';
import { DigitalFormsModule } from './modules/digital-forms/digital-forms.module';
@Module({
  imports: [
    ConfigModule.forRoot({
      isGlobal: true,
      load: [configuration],
      // Resolve the backend's .env from this module location so starting Nest
      // from the repository root still loads the backend's configuration.
      envFilePath: [resolve(__dirname, '..', '.env'), '.env'],
    }),
    PrismaModule,
    RedisModule,
    AuthModule,
    FeedsModule,
    CampusModule,
    CareersModule,
    EventsModule,
    GamesModule,
    ChatModule,
    SchoolsModule,
    CollegesModule,
    AdminModule,
    AnnouncementsModule,
    UsersModule,
    ReportsModule,
    ReportsV3Module,
    AnalyticsV3Module,
    TimetableModule,
    TeacherModule,
    FollowsModule,
    SocialChatModule,
    NotificationsModule,
    DisciplineModule,
    AdmissionsModule,
    AboutSchoolModule,
    CommunityModule,
    StoreModule,
    SubscriptionsModule,
    LessonPlansModule,
    SchoolTransportModule,
    FeedbackModule,
    SchoolHostelModule,
    GalleryModule,
    SchoolLeavesModule,
    SchoolLostFoundModule,
    VirtualClassroomModule,
    ScholarshipsModule,
    TaskManagementModule,
    LearningResourcesModule,
    CreditsModule,
    VisitorPassesModule,
    DigitalFormsModule,
    
  ],
  controllers: [
    
    PostsController,AppController,
    ModerationController,
    SuperAdminModerationController,
  ],
  providers: [AppService],
})
export class AppModule {}


