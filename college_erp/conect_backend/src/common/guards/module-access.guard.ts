import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { CollegesService } from '../../modules/colleges/colleges.service';

export const REQUIRE_MODULE_KEY = 'requireModule';

import { SetMetadata } from '@nestjs/common';
export const RequireModule = (moduleKey: string) =>
  SetMetadata(REQUIRE_MODULE_KEY, moduleKey);

@Injectable()
export class ModuleAccessGuard implements CanActivate {
  constructor(
    private reflector: Reflector,
    private collegesService: CollegesService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const requiredModule = this.reflector.getAllAndOverride<string>(
      REQUIRE_MODULE_KEY,
      [context.getHandler(), context.getClass()],
    );

    if (!requiredModule) return true;

    const req = context.switchToHttp().getRequest();
    const user = req.user;

    if (!user) throw new ForbiddenException('No user context');

    if (user.role === 'SUPER_ADMIN') return true;

    // PUBLIC users are not linked to any college, so per-college module gating
    // does not apply to them. Endpoint @Roles still restrict what they can do.
    if (user.role === 'PUBLIC') return true;

    const hasAccess = await this.collegesService.hasModule(
      user.collegeId,
      requiredModule,
    );

    if (!hasAccess) {
      throw new ForbiddenException(
        `Module "${requiredModule}" is not enabled for your institution. Contact your administrator to upgrade.`,
      );
    }

    return true;
  }
}
