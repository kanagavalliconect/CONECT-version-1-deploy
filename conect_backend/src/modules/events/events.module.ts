import { Module } from '@nestjs/common';
import { EventsController } from './events.controller';
import { EventsService } from './events.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { ModuleAccessGuard } from '../../common/guards/module-access.guard';
import { SchoolsModule } from '../schools/schools.module';

@Module({
  imports: [SchoolsModule],
  controllers: [EventsController],
  providers: [
    EventsService,
    SchoolScopeService,
    ModuleAccessGuard,
  ],
})
export class EventsModule {}