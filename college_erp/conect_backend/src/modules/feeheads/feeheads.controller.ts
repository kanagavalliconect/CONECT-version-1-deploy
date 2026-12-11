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
import { FeeHeadsService } from './feeheads.service';

@Controller('fee-heads')
@UseGuards(JwtAuthGuard, RolesGuard, ModuleAccessGuard)
@RequireModule('fee_heads')
@Roles('SUPER_ADMIN', 'COLLEGE_ADMIN')
export class FeeHeadsController {
  constructor(private service: FeeHeadsService) {}

  @Get()
  list(
    @CurrentUser() user: JwtUser,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.list(user, override);
  }

  @Post('heads')
  createHead(
    @CurrentUser() user: JwtUser,
    @Body() dto: any,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.createHead(user, dto, override);
  }

  @Patch('heads/:id')
  updateHead(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Body() dto: any,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.updateHead(user, id, dto, override);
  }

  @Delete('heads/:id')
  removeHead(
    @CurrentUser() user: JwtUser,
    @Param('id') id: string,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.removeHead(user, id, override);
  }

  @Post('scholarships')
  createScholarship(
    @CurrentUser() user: JwtUser,
    @Body() dto: any,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.createScholarship(user, dto, override);
  }

  @Get('installments/:studentFeeId')
  installments(
    @CurrentUser() user: JwtUser,
    @Param('studentFeeId') studentFeeId: string,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.installments(user, studentFeeId, override);
  }

  @Post('installments')
  createInstallment(
    @CurrentUser() user: JwtUser,
    @Body() dto: any,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.createInstallment(user, dto, override);
  }

  @Get('refunds/:studentFeeId')
  refunds(
    @CurrentUser() user: JwtUser,
    @Param('studentFeeId') studentFeeId: string,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.refunds(user, studentFeeId, override);
  }

  @Post('refunds')
  createRefund(
    @CurrentUser() user: JwtUser,
    @Body() dto: any,
    @Query('overrideCollegeId') override?: string,
  ) {
    return this.service.createRefund(user, dto, override);
  }
}