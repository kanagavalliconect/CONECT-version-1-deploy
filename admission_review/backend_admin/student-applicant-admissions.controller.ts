
import {
  Body,
  Controller,
  Get,
  Param,
  Patch,
  Post,
  UnauthorizedException,
  UseGuards,
} from '@nestjs/common';

import { AdmissionsApplicationsService } from './admissions-applications.service';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('student/admissions/applications')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('STUDENT')
export class StudentApplicantAdmissionsController {
  constructor(
    private readonly admissionsService: AdmissionsApplicationsService,
  ) {}

  private getStudentContext(user: JwtUser) {
    const userId = user.id || (user as any).sub;
    const schoolId = user.schoolId;

    if (!userId || !schoolId) {
      throw new UnauthorizedException(
        'Student authentication or institution context is missing.',
      );
    }

    return {
      userId,
      schoolId,
    };
  }

  /**
   * Save a new admission application as a draft.
   */
  @Post('draft')
  async createDraft(
    @CurrentUser() user: JwtUser,
    @Body() body: any,
  ) {
    const { userId, schoolId } = this.getStudentContext(user);

    const application = await this.admissionsService.createDraft(
      schoolId,
      userId,
      body,
    );

    return {
      success: true,
      message: 'Admission application saved as draft.',
      application,
    };
  }


@Patch(':id/draft')
async updateDraft(
  @CurrentUser() user: JwtUser,
  @Param('id') id: string,
  @Body() body: any,
) {
  const { userId, schoolId } = this.getStudentContext(user);

  const application = await this.admissionsService.updateDraft(
    schoolId,
    userId,
    id,
    body,
  );

  return {
    success: true,
    message: 'Application draft updated successfully.',
    application,
  };
}


  /**
   * Submit an existing draft application.
   */
  @Post(':id/submit')
  async submitApplication(
    @CurrentUser() user: JwtUser,
    @Param('id') applicationId: string,
  ) {
    const { userId, schoolId } = this.getStudentContext(user);

    return this.admissionsService.submitDraft(
      schoolId,
      userId,
      applicationId,
    );
  }

  /**
   * List applications belonging to the logged-in student.
   */
  @Get('mine')
  async getMyApplications(
    @CurrentUser() user: JwtUser,
  ) {
    const { userId, schoolId } = this.getStudentContext(user);

    const applications =
      await this.admissionsService.getMyApplications(
        schoolId,
        userId,
      );

    return {
      success: true,
      count: applications.length,
      applications,
    };
  }
}
