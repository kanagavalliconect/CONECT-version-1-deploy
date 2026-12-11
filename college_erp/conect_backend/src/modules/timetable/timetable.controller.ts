import {
  Body,
  Controller,
  Get,
  Param,
  Put,
  Query,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import { TimetableService } from './timetable.service';
import { SaveTimetableConfigDto, SaveTimetableDto } from './dto/timetable.dto';

@Controller('colleges/:collegeId/timetable')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
export class TimetableController {
  constructor(private readonly timetable: TimetableService) {}

  @Get('config')
  getConfig(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('offeringId') offeringId: string,
    @Query('semesterId') semesterId: string,
  ) {
    return this.timetable.getConfig(user, offeringId, semesterId, collegeId);
  }

  @Put('config')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  saveConfig(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: SaveTimetableConfigDto,
  ) {
    return this.timetable.saveConfig(user, dto, collegeId);
  }

  @Get('subjects')
  getSubjects(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('offeringId') offeringId: string,
    @Query('semesterId') semesterId: string,
  ) {
    return this.timetable.getSubjects(user, offeringId, semesterId, collegeId);
  }

  @Get()
  getTimetable(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('offeringId') offeringId: string,
    @Query('semesterId') semesterId: string,
  ) {
    return this.timetable.getTimetable(user, offeringId, semesterId, collegeId);
  }

  @Put()
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  saveTimetable(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Body() dto: SaveTimetableDto,
  ) {
    return this.timetable.saveTimetable(user, dto, collegeId);
  }
}
