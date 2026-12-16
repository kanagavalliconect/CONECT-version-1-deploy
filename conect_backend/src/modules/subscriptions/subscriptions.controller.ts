import { Body, Controller, Delete, Get, Param, Patch, Post, Put, Query, UseGuards } from '@nestjs/common';
import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { SubscriptionsService } from './subscriptions.service';

@Controller('schools/subscriptions')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('SUPER_ADMIN')
export class SubscriptionsController {
  constructor(private readonly subscriptions: SubscriptionsService) {}

  @Get('plans')
  plans(@Query('active') active?: string) {
    return this.subscriptions.listPlans(active === 'true');
  }

  @Post('plans')
  createPlan(@Body() body: { name?: string; description?: string | null; price?: number; active?: boolean }) {
    return this.subscriptions.createPlan(body);
  }

  @Put('plans/:id')
  updatePlan(@Param('id') id: string, @Body() body: { name?: string; description?: string | null; price?: number; active?: boolean }) {
    return this.subscriptions.updatePlan(id, body);
  }

  @Delete('plans/:id')
  deletePlan(@Param('id') id: string) {
    return this.subscriptions.deletePlan(id);
  }

  @Put('plans/:id/modules')
  updatePlanModules(@Param('id') id: string, @Body() body: { moduleKeys: string[] }) {
    return this.subscriptions.updatePlanModules(id, body.moduleKeys);
  }

  @Post('institutions/:schoolId/assign')
  assignInstitution(
    @Param('schoolId') schoolId: string,
    @Body() body: { planId: string; startsAt: string; expiresAt: string },
  ) {
    return this.subscriptions.assignInstitution(schoolId, body);
  }

  @Get('institutions/:schoolId')
  institution(@Param('schoolId') schoolId: string) {
    return this.subscriptions.getInstitutionSubscription(schoolId);
  }

  @Get('dashboard')
  dashboard(@Query('status') status?: string, @Query('plan') plan?: string, @Query('search') search?: string) {
    return this.subscriptions.getDashboard({ status, plan, search });
  }

  @Get('notifications')
  notifications() {
    return this.subscriptions.listNotifications();
  }

  @Post('notifications/run')
  runReminders() {
    return this.subscriptions.generateExpiryReminders();
  }
}
