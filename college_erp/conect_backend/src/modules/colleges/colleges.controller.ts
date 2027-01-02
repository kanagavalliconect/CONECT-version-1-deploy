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
import { CollegesService } from './colleges.service';
import { CreateCollegeDto } from './dto/create-college.dto';
import { ResetAdminPasswordDto } from './dto/reset-admin-password.dto';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('colleges')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
export class CollegesController {
  constructor(private colleges: CollegesService) {}

  // ═══════════════════════════════════════════════════
  // LIST + STATS + CODE UTILITIES
  // ═══════════════════════════════════════════════════
  @Get()
  list(@CurrentUser() user: JwtUser) {
    return this.colleges.list(user);
  }

  @Get('stats')
  stats(@CurrentUser() user: JwtUser) {
    return this.colleges.stats(user);
  }

  @Get(':id/stats')
  getCollegeStats(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('date') date?: string,
  ) {
    return this.colleges.getCollegeStats(user, id, date);
  }

  @Get('me')
  getMyCollege(@CurrentUser() user: JwtUser) {
    return this.colleges.getMyCollege(user);
  }

  @Get('generate-code')
  generateCode() {
    return this.colleges.generateCode();
  }

  @Get('check-code')
  checkCode(@Query('code') code: string) {
    return this.colleges.checkCode(code);
  }

  @Get('check-admin-email')
  checkAdminEmail(@Query('email') email: string) {
    return this.colleges.checkAdminEmail(email);
  }

  // ═══════════════════════════════════════════════════
  // CREATE / UPDATE
  // ═══════════════════════════════════════════════════
  @Post()
  create(@CurrentUser() user: JwtUser, @Body() dto: CreateCollegeDto) {
    return this.colleges.create(user, dto);
  }

  @Post(':id/status')
  updateStatus(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: { status: string },
  ) {
    return this.colleges.updateStatus(user, id, body.status);
  }

  @Delete(':id')
  deleteCollege(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('force') force?: string,
  ) {
    return this.colleges.deleteCollege(user, id, { force: force === 'true' });
  }

  @Patch(':id/profile')
  updateProfile(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.colleges.updateProfile(user, id, body);
  }

  @Post(':id/modules')
  updateModules(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: { modules: { moduleKey: string; enabled: boolean }[] },
  ) {
    return this.colleges.updateModules(user, id, body.modules);
  }

  // ═══════════════════════════════════════════════════════
  // ANALYTICS
  // ══════════════════════════════════════════════════════
  @Get('analytics/revenue')
  analyticsRevenue(@CurrentUser() user: JwtUser) {
    return this.colleges.analyticsRevenue(user);
  }

  @Get('analytics/modules')
  analyticsModules(@CurrentUser() user: JwtUser) {
    return this.colleges.analyticsModules(user);
  }

  @Get('analytics/trends')
  analyticsTrends(@CurrentUser() user: JwtUser) {
    return this.colleges.analyticsTrends(user);
  }

  @Get('analytics/growth')
  analyticsGrowth(@CurrentUser() user: JwtUser) {
    return this.colleges.analyticsGrowth(user);
  }

  @Get('analytics/weekly-insights')
  analyticsWeeklyInsights(@CurrentUser() user: JwtUser) {
    return this.colleges.analyticsWeeklyInsights(user);
  }

  // ══════════════════════════════════════════════════════
  // MODULE MANAGEMENT
  // ══════════════════════════════════════════════════════
  @Get('modules/catalog')
  getModuleCatalog() {
    return this.colleges.getModuleCatalog();
  }

  @Get(':id/modules')
  getCollegeModules(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.getCollegeModules(user, id);
  }

  @Post(':id/modules/:moduleKey/toggle')
  toggleModule(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('moduleKey') moduleKey: string,
    @Body()
    body: {
      enabled: boolean;
      activatedAt?: string;
      expiresAt?: string;
      amountPaid?: number;
      paymentStatus?: string;
      remarks?: string;
    },
  ) {
    return this.colleges.toggleModule(user, id, moduleKey, body.enabled, {
      activatedAt: body.activatedAt,
      expiresAt: body.expiresAt,
      amountPaid: body.amountPaid,
      paymentStatus: body.paymentStatus,
      remarks: body.remarks,
    });
  }

  @Get(':id/modules/history')
  getModuleHistory(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.getModuleHistory(user, id);
  }

  // ═══════════════════════════════════════════════════
  // ADMINS
  // ═══════════════════════════════════════════════════
  @Get(':id/admins')
  adminUsers(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.adminUsers(user, id);
  }

  @Post(':id/admin')
  createAdmin(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      name: string;
      email: string;
      password: string;
      role?: string;
    },
  ) {
    return this.colleges.createAdmin(user, id, body);
  }

  @Post(':id/admin/reset-password')
  @Roles('SUPER_ADMIN')
  resetAdminPassword(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: ResetAdminPasswordDto,
  ) {
    return this.colleges.resetAdminPassword(user, id, dto);
  }

  // ══════════════════════════════════════════════════════════
  // PAYMENTS + ACTIVITY
  // ═══════════════════════════════════════════════════
  @Get(':id/payments')
  payments(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.payments(user, id);
  }

  @Get(':id/activity')
  activity(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.activity(user, id);
  }

  // ══════════════════════════════════════════════════════
  // ACADEMIC YEAR MANAGEMENT
  // ══════════════════════════════════════════════════════
  @Get(':id/academic-years')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  listAcademicYears(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.listAcademicYears(id);
  }

  @Post(':id/academic-years')
  createAcademicYear(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      name: string;
      startDate: string;
      endDate: string;
      isCurrent?: boolean;
      status?: string;
    },
  ) {
    return this.colleges.createAcademicYear(user, id, body);
  }

  @Patch(':id/academic-years/:yearId')
  updateAcademicYear(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('yearId') yearId: string,
    @Body()
    body: {
      name?: string;
      startDate?: string;
      endDate?: string;
      isCurrent?: boolean;
      status?: string;
    },
  ) {
    return this.colleges.updateAcademicYear(user, id, yearId, body);
  }

  @Delete(':id/academic-years/:yearId')
  deleteAcademicYear(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('yearId') yearId: string,
  ) {
    return this.colleges.deleteAcademicYear(user, id, yearId);
  }

  // ═══════════════════════════════════════════════════════
  // TERM MANAGEMENT
  // ═══════════════════════════════════════════════════════
  @Get(':id/academic-years/:yearId/terms')
  listTerms(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('yearId') yearId: string,
  ) {
    return this.colleges.listTerms(id, yearId);
  }

  @Post(':id/academic-years/:yearId/terms')
  createTerm(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('yearId') yearId: string,
    @Body()
    body: {
      name: string;
      startDate: string;
      endDate: string;
      isCurrent?: boolean;
      status?: string;
    },
  ) {
    return this.colleges.createTerm(user, id, yearId, body);
  }

  @Patch(':id/academic-years/:yearId/terms/:termId')
  updateTerm(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('yearId') yearId: string,
    @Param('termId') termId: string,
    @Body()
    body: {
      name?: string;
      startDate?: string;
      endDate?: string;
      isCurrent?: boolean;
      status?: string;
    },
  ) {
    return this.colleges.updateTerm(user, id, yearId, termId, body);
  }

  @Delete(':id/academic-years/:yearId/terms/:termId')
  deleteTerm(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('yearId') yearId: string,
    @Param('termId') termId: string,
  ) {
    return this.colleges.deleteTerm(user, id, yearId, termId);
  }

  // ════════════════════════════════════════════════════════
  // CURRENT YEAR / TERM + ROLLOVER
  // ════════════════════════════════════════════════════════
  @Get(':id/current-year-term')
  getCurrentYearAndTerm(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.getCurrentYearAndTerm(id);
  }

  @Post(':id/academic-years/:yearId/rollover')
  rolloverAcademicYear(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('yearId') yearId: string,
  ) {
    return this.colleges.rolloverAcademicYear(user, id, yearId);
  }

  // ════════════════════════════════════════════════════════
  // DEPARTMENT
  // ════════════════════════════════════════════════════════
  @Get(':id/departments')
  listDepartments(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.listDepartments(id);
  }

  @Post(':id/departments')
  createDepartment(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: { name: string; code: string; description?: string },
  ) {
    return this.colleges.createDepartment(user, id, body);
  }

  @Post(':id/departments/bulk')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  bulkImportDepartments(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() body: { rows: Array<{ name?: string; code?: string; description?: string }> },
  ) {
    return this.colleges.bulkImportDepartments(user, id, body?.rows ?? []);
  }

  @Patch(':id/departments/:deptId')
  updateDepartment(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('deptId') deptId: string,
    @Body()
    body: {
      name?: string;
      code?: string;
      description?: string;
      isActive?: boolean;
    },
  ) {
    return this.colleges.updateDepartment(user, id, deptId, body);
  }

  @Delete(':id/departments/:deptId')
  deleteDepartment(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('deptId') deptId: string,
  ) {
    return this.colleges.deleteDepartment(user, id, deptId);
  }

  // ════════════════════════════════════════════════════════
  // COURSE
  // ════════════════════════════════════════════════════════
  @Get(':id/courses')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  listCourses(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('departmentId') departmentId?: string,
  ) {
    return this.colleges.listCourses(id, departmentId);
  }

  @Post(':id/courses')
  createCourse(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      departmentId: string;
      name: string;
      code: string;
      category: string;
      durationYears: number;
      totalSemesters: number;
    },
  ) {
    return this.colleges.createCourse(user, id, body);
  }

  @Post(':id/courses/bulk')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
  bulkImportCourses(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      rows: Array<{
        departmentId?: string;
        name?: string;
        code?: string;
        category?: string;
        durationYears?: number | string;
        totalSemesters?: number | string;
      }>;
    },
  ) {
    return this.colleges.bulkImportCourses(user, id, body?.rows ?? []);
  }

  @Patch(':id/courses/:courseId')
  updateCourse(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('courseId') courseId: string,
    @Body()
    body: {
      name?: string;
      code?: string;
      category?: string;
      durationYears?: number;
      totalSemesters?: number;
      isActive?: boolean;
    },
  ) {
    return this.colleges.updateCourse(user, id, courseId, body);
  }

  @Delete(':id/courses/:courseId')
  deleteCourse(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('courseId') courseId: string,
  ) {
    return this.colleges.deleteCourse(user, id, courseId);
  }

  // ════════════════════════════════════════════════════════
  // COURSE OFFERING
  // ════════════════════════════════════════════════════════
  @Get(':id/course-offerings')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  listCourseOfferings(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.listCourseOfferings(id);
  }

  @Post(':id/course-offerings')
  createCourseOffering(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      courseId: string;
      academicYearId: string;
      yearOfStudy: number;
    },
  ) {
    return this.colleges.createCourseOffering(user, id, body);
  }

  @Patch(':id/course-offerings/:offeringId')
  updateCourseOffering(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('offeringId') offeringId: string,
    @Body() body: { yearOfStudy?: number; isActive?: boolean },
  ) {
    return this.colleges.updateCourseOffering(user, id, offeringId, body);
  }

  @Delete(':id/course-offerings/:offeringId')
  deleteCourseOffering(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('offeringId') offeringId: string,
  ) {
    return this.colleges.deleteCourseOffering(user, id, offeringId);
  }

  // ════════════════════════════════════════════════════════
  // SEMESTER
  // ════════════════════════════════════════════════════════
  @Get(':id/semesters')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  listSemesters(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('courseOfferingId') courseOfferingId?: string,
  ) {
    return this.colleges.listSemesters(id, courseOfferingId);
  }

  @Post(':id/semesters')
  createSemester(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      courseOfferingId: string;
      academicYearId: string;
      semesterNumber: number;
      name: string;
      startDate?: string;
      endDate?: string;
    },
  ) {
    return this.colleges.createSemester(user, id, body);
  }

  @Patch(':id/semesters/:semesterId')
  updateSemester(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('semesterId') semesterId: string,
    @Body()
    body: {
      name?: string;
      startDate?: string;
      endDate?: string;
      isCurrent?: boolean;
      status?: string;
    },
  ) {
    return this.colleges.updateSemester(user, id, semesterId, body);
  }

  @Delete(':id/semesters/:semesterId')
  deleteSemester(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('semesterId') semesterId: string,
  ) {
    return this.colleges.deleteSemester(user, id, semesterId);
  }

  // ════════════════════════════════════════════════════════
  // SUBJECT
  // ════════════════════════════════════════════════════════
  @Get(':id/subjects')
  listSubjects(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.listSubjects(id);
  }

  @Post(':id/subjects')
  createSubject(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: { name: string; code: string; type: string; credits?: number },
  ) {
    return this.colleges.createSubject(user, id, body);
  }

  @Patch(':id/subjects/:subjectId')
  updateSubject(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('subjectId') subjectId: string,
    @Body()
    body: {
      name?: string;
      code?: string;
      type?: string;
      credits?: number;
      isActive?: boolean;
    },
  ) {
    return this.colleges.updateSubject(user, id, subjectId, body);
  }

  @Delete(':id/subjects/:subjectId')
  deleteSubject(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('subjectId') subjectId: string,
  ) {
    return this.colleges.deleteSubject(user, id, subjectId);
  }

  // ════════════════════════════════════════════════════════
  // COURSE SUBJECT
  // ════════════════════════════════════════════════════════
  @Get(':id/course-subjects')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY')
  listCourseSubjects(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('courseOfferingId') courseOfferingId?: string,
    @Query('semesterId') semesterId?: string,
  ) {
    return this.colleges.listCourseSubjects(id, courseOfferingId, semesterId);
  }

  @Post(':id/course-subjects')
  createCourseSubject(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      courseOfferingId: string;
      semesterId: string;
      subjectId: string;
      isCompulsory?: boolean;
    },
  ) {
    return this.colleges.createCourseSubject(user, id, body);
  }

  @Delete(':id/course-subjects/:csId')
  deleteCourseSubject(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('csId') csId: string,
  ) {
    return this.colleges.deleteCourseSubject(user, id, csId);
  }

  // ════════════════════════════════════════════════════════
  // CURRICULUM (Syllabus Version Management)
  // ════════════════════════════════════════════════════════
  @Get(':id/curriculums')
  listCurriculums(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.listCurriculums(id);
  }

  @Post(':id/curriculums')
  createCurriculum(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body()
    body: {
      courseId: string;
      name: string;
      curriculumCode: string;
      regulation: string;
      effectiveFromBatch: string;
      effectiveToBatch?: string;
      numberOfYears: number;
      totalSemesters: number;
      version: string;
      status?: string;
    },
  ) {
    return this.colleges.createCurriculum(user, id, body);
  }

  @Get(':id/curriculums/:curriculumId/versions')
  listCurriculumVersions(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('curriculumId') curriculumId: string,
  ) {
    return this.colleges.listCurriculumVersions(id, curriculumId);
  }

  @Post(':id/curriculums/:curriculumId/versions')
  createCurriculumVersion(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('curriculumId') curriculumId: string,
    @Body()
    body: {
      version: string;
      yearOfStudy: number;
      semesterNumber: number;
      subjectId: string;
      theoryHours?: number;
      practicalHours?: number;
      electiveGroup?: string;
      displayOrder?: number;
      isCompulsory?: boolean;
    },
  ) {
    return this.colleges.createCurriculumVersion(user, id, curriculumId, body);
  }

  @Get(':id/curriculums/:curriculumId/versions/:versionId/subjects')
  listCurriculumSubjects(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('curriculumId') curriculumId: string,
    @Param('versionId') _versionId: string,
  ) {
    return this.colleges.listCurriculumVersions(id, curriculumId);
  }

  @Delete(':id/curriculums/:curriculumId')
  deleteCurriculum(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('curriculumId') curriculumId: string,
  ) {
    return this.colleges.deleteCurriculum(user, id, curriculumId);
  }

  @Patch(':id/curriculums/:curriculumId')
  updateCurriculum(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('curriculumId') curriculumId: string,
    @Body()
    body: {
      name?: string;
      version?: string;
      isActive?: boolean;
    },
  ) {
    return this.colleges.updateCurriculum(user, id, curriculumId, body);
  }

  @Patch(':id/curriculums/:curriculumId/versions/:versionId')
  updateCurriculumVersion(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('curriculumId') curriculumId: string,
    @Param('versionId') versionId: string,
    @Body()
    body: {
      yearOfStudy?: number;
      semesterNumber?: number;
      subjectId?: string;
      theoryHours?: number;
      practicalHours?: number;
      electiveGroup?: string;
      displayOrder?: number;
      isCompulsory?: boolean;
    },
  ) {
    return this.colleges.updateCurriculumVersion(
      user,
      id,
      curriculumId,
      versionId,
      body,
    );
  }

  @Delete(':id/curriculums/:curriculumId/versions/:versionId')
  deleteCurriculumVersion(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Param('curriculumId') curriculumId: string,
    @Param('versionId') versionId: string,
  ) {
    return this.colleges.deleteCurriculumVersion(
      user,
      id,
      curriculumId,
      versionId,
    );
  }

  // ═════════════════════════════════════════════════════════
  // ANALYTICS
  // ════════════════════════════════════════════════════════
  // ANALYTICS
  // ════════════════════════════════════════════════════
  @Get('analytics/overview')
  analyticsOverview(@CurrentUser() user: JwtUser) {
    return this.colleges.analyticsOverview(user);
  }

  @Get('analytics/top-colleges')
  topColleges(@CurrentUser() user: JwtUser) {
    return this.colleges.topColleges(user);
  }

  @Get('analytics/recent')
  recentRegistrations(@CurrentUser() user: JwtUser) {
    return this.colleges.recentRegistrations(user);
  }

  // ══════════════════════════════════════════════════════
  // DETAIL  (must be LAST so static routes above win)
  // ═══════════════════════════════════════════════════════
  @Get(':id')
  @Roles('SUPER_ADMIN', 'COLLEGE_ADMIN', 'COLLEGE_FACULTY', 'COLLEGE_STUDENT', 'STUDENT', 'PARENT')
  getById(@CurrentUser() user: JwtUser, @Param('id') id: string) {
    return this.colleges.getById(user, id);
  }
}
