import { Module } from '@nestjs/common';
import { CollegesController } from './colleges.controller';
import { CollegesService } from './colleges.service';
import { PrismaService } from '../../database/prisma.service';

@Module({
  controllers: [CollegesController],
  providers: [CollegesService, PrismaService],
  exports: [CollegesService],
})
export class CollegesModule {}
