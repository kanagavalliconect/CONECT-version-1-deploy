
import {
  Body,
  Controller,
  Delete,
  Get,
  Param,
  Patch,
  Post,
  Query,
  Req,
  UnauthorizedException,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { AdmissionsSettingsService } from './admissions-settings.service';

@Controller('admin/admissions')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class AdmissionsSettingsController {
  constructor(
    private readonly settingsService: AdmissionsSettingsService,
  ) {}

  private getSchoolId(req: any): string {
    const schoolId = req.user?.schoolId;

    if (!schoolId) {
      throw new UnauthorizedException(
        'Institution context missing. Select an institution first.',
      );
    }

    return schoolId;
  }

  @Post('settings')
  saveSettings(@Req() req: any, @Body() body: any) {
    return this.settingsService.createOrUpdateSetting(
      this.getSchoolId(req),
      body,
    );
  }

  @Get('settings')
  getSettings(@Req() req: any) {
    return this.settingsService.getSettings(this.getSchoolId(req));
  }

  @Get('settings/:academicYear')
  getSetting(
    @Req() req: any,
    @Param('academicYear') academicYear: string,
  ) {
    return this.settingsService.getSetting(
      this.getSchoolId(req),
      academicYear,
    );
  }

  @Post('seats')
  saveSeat(@Req() req: any, @Body() body: any) {
    return this.settingsService.saveSeat(
      this.getSchoolId(req),
      body,
    );
  }

  @Patch('seats/:id')
  updateSeat(
    @Req() req: any,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    return this.settingsService.updateSeat(
      this.getSchoolId(req),
      id,
      body,
    );
  }

  @Get('seats')
  getSeats(
    @Req() req: any,
    @Query('academicYear') academicYear?: string,
  ) {
    return this.settingsService.getSeats(
      this.getSchoolId(req),
      academicYear,
    );
  }

  @Delete('seats/:id')
  deleteSeat(@Req() req: any, @Param('id') id: string) {
    return this.settingsService.deleteSeat(
      this.getSchoolId(req),
      id,
    );
  }
}
