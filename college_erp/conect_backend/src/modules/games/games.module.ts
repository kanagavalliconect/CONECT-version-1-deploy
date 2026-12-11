import { Module } from '@nestjs/common';
import { GamesController } from './games.controller';
import { GamesService } from './games.service';
import { PrismaService } from '../../database/prisma.service';
import { ModuleAccessGuard } from '../../common/guards/module-access.guard';
import { CollegesModule } from '../colleges/colleges.module';

@Module({
  imports: [CollegesModule],
  controllers: [GamesController],
  providers: [GamesService, PrismaService, ModuleAccessGuard],
})
export class GamesModule {}
