import { Module } from '@nestjs/common';
import { LearningResourcesController } from './learning-resources.controller';
import { LearningResourcesService } from './learning-resources.service';
import { PreviousYearQuestionPapersController } from './previous-year-question-papers.controller';
import { PreviousYearQuestionPapersService } from './previous-year-question-papers.service';

@Module({
  controllers: [LearningResourcesController, PreviousYearQuestionPapersController],
  providers: [LearningResourcesService, PreviousYearQuestionPapersService],
})
export class LearningResourcesModule {}
