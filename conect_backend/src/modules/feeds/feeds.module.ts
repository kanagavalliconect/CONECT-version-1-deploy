import { Module } from '@nestjs/common';
import { FeedsController } from './feeds.controller';
import { FeedsService } from './feeds.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { ModuleAccessGuard } from '../../common/guards/module-access.guard';
import { SchoolsModule } from '../schools/schools.module';   // ✅ ADD THIS

@Module({
  imports: [SchoolsModule],
  controllers: [FeedsController],
  providers: [
    FeedsService,
    SchoolScopeService,
    ModuleAccessGuard,
  ],
})
export class FeedsModule {}