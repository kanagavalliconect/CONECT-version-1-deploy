import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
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
import { ExamsService } from './exams.service';
import {
  CreateExamDto,
  UpdateExamDto,
  CreatePaperDto,
  UpdatePaperDto,
  SaveMarksDto,
  GradeScaleDto,
} from './dto/exam.dto';

@Controller('exams')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('exams')
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
export class ExamsController {
  constructor(private exams: ExamsService) {}

  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Query()
    q: {
      overrideCollegeId?: string;
      courseOfferingId?: string;
      semesterId?: string;
      status?: string;
      page?: number;
      take?: number;
    },
  ) {
    return this.exams.list(user, q);
  }

  // Static routes must be declared before ':id' so they are not captured.
  @Get('results')
  results(
    @CurrentUser() user: JwtUser,
    @Query()
    q: {
      overrideCollegeId?: string;
      courseOfferingId?: string;
      semesterId?: string;
    },
  ) {
    return this.exams.results(user, q);
  }

  @Get('grade-scales')
  gradeScales(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.listGradeScales(user, overrideCollegeId);
  }

  @Post('grade-scales')
  createGradeScale(
    @CurrentUser() user: JwtUser,
    @Body() dto: GradeScaleDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.createGradeScale(user, dto, overrideCollegeId);
  }

  @Get('results/:studentId')
  listResults(
    @CurrentUser() user: JwtUser,
    @Param('studentId') studentId: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.listResults(user, studentId, overrideCollegeId);
  }

  @Post('results')
  upsertResult(
    @CurrentUser() user: JwtUser,
    @Body() dto: any,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.upsertResult(user, dto, overrideCollegeId);
  }

  @Get('transcript/:studentId')
  transcript(
    @CurrentUser() user: JwtUser,
    @Param('studentId') studentId: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.transcript(user, studentId, overrideCollegeId);
  }

  @Get(':id')
  getOne(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.getOne(user, id, overrideCollegeId);
  }

  @Post()
  create(
    @CurrentUser() user: JwtUser,
    @Body() dto: CreateExamDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.create(user, dto, overrideCollegeId);
  }

  @Patch(':id')
  update(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: UpdateExamDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.update(user, id, dto, overrideCollegeId);
  }

  @Delete(':id')
  remove(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.remove(user, id, overrideCollegeId);
  }

  @Post(':id/publish')
  publish(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.publish(user, id, overrideCollegeId);
  }

  @Post(':id/close')
  close(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.close(user, id, overrideCollegeId);
  }

  @Get(':id/roster')
  roster(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.roster(user, id, overrideCollegeId);
  }

  // ── Papers (per subject) ──
  @Post(':id/papers')
  addPaper(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: CreatePaperDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.addPaper(user, id, dto, overrideCollegeId);
  }

  @Patch(':id/papers/:paperId')
  updatePaper(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('paperId') paperId: string,
    @Body() dto: UpdatePaperDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.updatePaper(user, id, paperId, dto, overrideCollegeId);
  }

  @Delete(':id/papers/:paperId')
  removePaper(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('paperId') paperId: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.removePaper(user, id, paperId, overrideCollegeId);
  }

  @Post(':id/papers/:paperId/marks')
  saveMarks(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('paperId') paperId: string,
    @Body() dto: SaveMarksDto,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.saveMarks(user, paperId, dto, overrideCollegeId);
  }

  @Post(':id/publish-results')
  publishResults(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.publishResults(user, id, overrideCollegeId);
  }

  @Post(':id/reopen-results')
  reopenResults(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') overrideCollegeId?: string,
  ) {
    return this.exams.reopenResults(user, id, overrideCollegeId);
  }
}
