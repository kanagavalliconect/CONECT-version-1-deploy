import { Module } from '@nestjs/common';
import { FeeHeadsController } from './feeheads.controller';
import { FeeHeadsService } from './feeheads.service';
import { CollegesModule } from '../colleges/colleges.module';

@Module({
  imports: [CollegesModule],
  controllers: [FeeHeadsController],
  providers: [FeeHeadsService],
  exports: [FeeHeadsService],
})
export class FeeHeadsModule {}