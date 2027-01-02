import { Module } from '@nestjs/common';
import { ParentController } from './parent.controller';
import { ParentService } from './parent.service';
import { PrismaService } from '../../database/prisma.service';
import { CollegesModule } from '../colleges/colleges.module';

@Module({
  imports: [CollegesModule],
  controllers: [ParentController],
  providers: [ParentService, PrismaService],
})
export class ParentModule {}
