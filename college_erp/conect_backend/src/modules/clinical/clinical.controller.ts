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
import {
  ModuleAccessGuard,
  RequireModule,
} from '../../common/guards/module-access.guard';
import { ClinicalService } from './clinical.service';

@Controller('clinical')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('clinical')
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
export class ClinicalController {
  constructor(private service: ClinicalService) {}

  @Get('rotations')
  rotations(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.rotations(user, studentId, override);
  }

  @Post('rotations')
  createRotation(
    @CurrentUser() user: JwtUser,
    @Body() dto: any,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.createRotation(user, dto, override);
  }

  @Delete('rotations/:id')
  removeRotation(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.removeRotation(user, id, override);
  }

  @Get('logbook/:rotationId')
  logbook(
    @CurrentUser() user: JwtUser,
    @Param('rotationId') rotationId: string,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.logbook(user, rotationId, override);
  }

  @Post('logbook')
  createLogbook(
    @CurrentUser() user: JwtUser,
    @Body() dto: any,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.createLogbook(user, dto, override);
  }

  @Get('assessments')
  assessments(
    @CurrentUser() user: JwtUser,
    @Query('studentId') studentId?: string,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.assessments(user, studentId, override);
  }

  @Post('assessments')
  createAssessment(
    @CurrentUser() user: JwtUser,
    @Body() dto: any,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.createAssessment(user, dto, override);
  }
}