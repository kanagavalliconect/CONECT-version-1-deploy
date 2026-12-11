import { Module } from '@nestjs/common';
import { PublicAdminController } from './public-admin.controller';
import { PublicAdminService } from './public-admin.service';

@Module({
  controllers: [PublicAdminController],
  providers: [PublicAdminService],
})
export class PublicAdminModule {}