import {
  Body,
  Controller,
  Delete,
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
import { CreateSubstitutionDto, ListSubstitutionsDto, SubstituteCoverageReportQueryDto } from './dto/substitution.dto';
import { SubstitutionsService } from './substitutions.service';

@Controller('colleges/:collegeId/substitutions')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
export class SubstitutionsController {
  constructor(private readonly substitutions: SubstitutionsService) {}

  // ────────────────────────────────────────────────────────────────
  //  Dropdown data for the create form
  // ────────────────────────────────────────────────────────────────
  @Get('staff')
  staffOptions(@CurrentUser() user: JwtUser, @Param('collegeId') collegeId: string) {
    return this.substitutions.getStaffOptions(user, collegeId);
  }

  @Get('subjects')
  subjectOptions(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('courseOfferingId') courseOfferingId: string,
    @Query('semesterId') semesterId: string,
  ) {
    return this.substitutions.getSubjectOptions(user, courseOfferingId, semesterId, collegeId);
  }

  @Get('timetable-slots')
  timetableSlots(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query('date') date: string,
    @Query('courseOfferingId') courseOfferingId?: string,
    @Query('semesterId') semesterId?: string,
  ) {
    return this.substitutions.getTimetableSlots(user, date, collegeId, courseOfferingId, semesterId);
  }

  // ────────────────────────────────────────────────────────────────
  //  LIST — paginated with filters
  // ────────────────────────────────────────────────────────────────
  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() query: ListSubstitutionsDto,
  ) {
    return this.substitutions.list(user, query, collegeId);
  }

  // ────────────────────────────────────────────────────────────────
  //  MINE — faculty view of own substitutions
  // ────────────────────────────────────────────────────────────────
  @Get('mine')
  mine(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() query: ListSubstitutionsDto,
  ) {
    return this.substitutions.mine(user, query, collegeId);
  }

  // ────────────────────────────────────────────────────────────────
  //  REPORT — substitute coverage vs attendance marked
  // ────────────────────────────────────────────────────────────────
  @Get('report')
  report(
    @CurrentUser() user: JwtUser,
    @Param('collegeId') collegeId: string,
    @Query() query: SubstituteCoverageReportQueryDto,
  ) {
    return this.substitutions.getSubstituteCoverageReport(user, query, collegeId);
  }

  // ────────────────────────────────────────────────────────────────
  //  CREATE — assign a substitute
  // ────────────────────────────────────────────────────────────────
  @Post()
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  create(@CurrentUser() user: JwtUser, @Param('collegeId') collegeId: string, @Body() dto: CreateSubstitutionDto) {
    return this.substitutions.create(user, dto, collegeId);
  }

  // ────────────────────────────────────────────────────────────────
  //  CANCEL
  // ────────────────────────────────────────────────────────────────
  @Delete(':id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  cancel(@CurrentUser() user: JwtUser, @Param('collegeId') collegeId: string, @Param('id') id: string) {
    return this.substitutions.cancel(user, id, collegeId);
  }
}
