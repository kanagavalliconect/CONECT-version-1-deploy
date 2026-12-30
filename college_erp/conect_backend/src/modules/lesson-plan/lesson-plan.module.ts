import { Module } from '@nestjs/common';
import { LessonPlanController } from './lesson-plan.controller';
import { LessonPlanService } from './lesson-plan.service';
import { PrismaModule } from '../../database/prisma.module';
import { CollegesModule } from '../colleges/colleges.module';

@Module({
  imports: [PrismaModule, CollegesModule],
  controllers: [LessonPlanController],
  providers: [LessonPlanService],
  exports: [LessonPlanService],
})
export class LessonPlanModule {}
