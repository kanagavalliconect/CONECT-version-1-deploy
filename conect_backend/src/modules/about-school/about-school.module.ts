import { Module } from '@nestjs/common';
import { PrismaModule } from '../../database/prisma.module';
import { AboutSchoolController } from './about-school.controller';
import { AboutSchoolService } from './about-school.service';

@Module({
  imports: [PrismaModule],
  controllers: [AboutSchoolController],
  providers: [AboutSchoolService],
  exports: [AboutSchoolService],
})
export class AboutSchoolModule {}