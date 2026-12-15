import { Module } from '@nestjs/common';
import { CampusController } from './campus.controller';
import { CampusService } from './campus.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { ModuleAccessGuard } from '../../common/guards/module-access.guard';
import { SchoolsModule } from '../schools/schools.module';
import { NotificationsModule } from '../notifications/notifications.module';

@Module({
  imports: [SchoolsModule, NotificationsModule],
  controllers: [CampusController],
  providers: [
    CampusService,
    SchoolScopeService,
    ModuleAccessGuard,
  ],
})
export class CampusModule {}
