import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Query,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { CareersService } from './careers.service';
import { ApplyJobDto, CreateJobDto } from './dto/careers.dto';

@Controller('careers')
@UseGuards(JwtAuthGuard, RolesGuard)
export class CareersController {
  constructor(private readonly careers: CareersService) {}

  @Get()
  list(@CurrentUser() user: JwtUser, @Query('collegeId') collegeId?: string) {
    return this.careers.list(user, collegeId);
  }

  @Get('saved')
  saved(@CurrentUser() user: JwtUser, @Query('collegeId') collegeId?: string) {
    return this.careers.saved(user, collegeId);
  }

  @Get(':id')
  detail(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.careers.detail(user, id, collegeId);
  }

  @Post()
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  create(
    @CurrentUser() user: JwtUser,
    @Body() dto: CreateJobDto,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.careers.create(user, dto, collegeId);
  }

  @Post(':id/save')
  toggleSave(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.careers.toggleSave(user, id, collegeId);
  }

  @Post(':id/apply')
  apply(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ApplyJobDto,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.careers.apply(user, id, dto, collegeId);
  }

  @Get(':id/applications')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  listApplicants(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('collegeId') collegeId?: string,
  ) {
    return this.careers.listApplicants(user, id, collegeId);
  }
}
