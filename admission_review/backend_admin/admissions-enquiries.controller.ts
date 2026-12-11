
import {
  Body,
  Controller,
  Get,
  Param,
  Post,
  Patch,
  Query,
  Req,
  UnauthorizedException,
  UseGuards,
} from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { AdmissionsEnquiriesService } from './admissions-enquiries.service';

@Controller('admin/admissions/enquiries')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class AdmissionsEnquiriesController {
  constructor(
    private readonly enquiriesService: AdmissionsEnquiriesService,
  ) {}

  private getUser(req: any) {
    const schoolId = req.user?.schoolId;
    const userId = req.user?.id || req.user?.sub;

    if (!schoolId || !userId) {
      throw new UnauthorizedException(
        'Institution context or user ID missing',
      );
    }

    return { schoolId, userId };
  }

  @Post()
  create(@Req() req: any, @Body() body: any) {
    const { schoolId } = this.getUser(req);
    return this.enquiriesService.create(schoolId, body);
  }

  @Get()
  findAll(@Req() req: any, @Query() query: any) {
    const { schoolId } = this.getUser(req);
    return this.enquiriesService.findAll(schoolId, query);
  }

  @Patch(':id')
  update(
    @Req() req: any,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    const { schoolId } = this.getUser(req);
    return this.enquiriesService.update(schoolId, id, body);
  }

  @Patch(':id/assign')
  assign(
    @Req() req: any,
    @Param('id') id: string,
    @Body() body: any,
  ) {
    const { schoolId } = this.getUser(req);
    return this.enquiriesService.assign(schoolId, id, body);
  }

  @Post(':id/convert')
  convert(@Req() req: any, @Param('id') id: string) {
    const { schoolId, userId } = this.getUser(req);
    return this.enquiriesService.convertToApplication(
      schoolId,
      userId,
      id,
    );
  }
}
