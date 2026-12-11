
import { Module } from '@nestjs/common';
import { UsersController } from './users.controller';
import { ProfilesController } from './profiles.controller';
import { ProfilesService } from './profiles.service';
import { PrismaModule } from '../database/prisma.module';
import { NotificationsModule } from '../modules/notifications/notifications.module';

@Module({
  imports: [PrismaModule, NotificationsModule],
  controllers: [
    UsersController,
    ProfilesController,
  ],
  providers: [
    ProfilesService,
  ],
})
export class UsersModule {}
