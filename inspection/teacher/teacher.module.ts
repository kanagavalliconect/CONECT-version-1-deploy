import { Module } from '@nestjs/common';
import { TeacherController } from './teacher.controller';
import { TeacherService } from './teacher.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';

@Module({
  controllers: [TeacherController],
  providers: [TeacherService, SchoolScopeService],
})
export class TeacherModule {}