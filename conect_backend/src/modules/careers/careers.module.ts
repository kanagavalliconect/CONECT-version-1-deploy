import { Module } from '@nestjs/common';
import { CareersController } from './careers.controller';
import { CareersService } from './careers.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { ModuleAccessGuard } from '../../common/guards/module-access.guard';
import { SchoolsModule } from '../schools/schools.module';

@Module({
  imports: [SchoolsModule],
  controllers: [CareersController],
  providers: [
    CareersService,
    SchoolScopeService,
    ModuleAccessGuard,
  ],
})
export class CareersModule {}