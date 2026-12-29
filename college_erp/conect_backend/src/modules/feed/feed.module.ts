import { Module } from '@nestjs/common';
import { FeedController } from './feed.controller';
import { CommunityController } from './feed.controller';
import { FeedService } from './feed.service';
import { PrismaService } from '../../database/prisma.service';
import { CollegesModule } from '../colleges/colleges.module';
import { CareersModule } from '../careers/careers.module';
import { EventsModule } from '../events/events.module';

@Module({
  imports: [CollegesModule, CareersModule, EventsModule],
  controllers: [FeedController, CommunityController],
  providers: [FeedService, PrismaService],
  exports: [FeedService],
})
export class FeedModule {}
