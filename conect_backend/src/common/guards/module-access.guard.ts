
import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
  SetMetadata,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { SchoolsService } from '../../modules/schools/schools.service';

export const REQUIRE_MODULE_KEY = 'requireModule';

export const RequireModule = (moduleKey: string) =>
  SetMetadata(REQUIRE_MODULE_KEY, moduleKey);

@Injectable()
export class ModuleAccessGuard implements CanActivate {
  constructor(
    private reflector: Reflector,
    private schoolsService: SchoolsService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const requiredModule = this.reflector.getAllAndOverride<string>(
      REQUIRE_MODULE_KEY,
      [context.getHandler(), context.getClass()],
    );

    if (!requiredModule) return true;

    const req = context.switchToHttp().getRequest();
    const user = req.user;

    if (!user) {
      throw new ForbiddenException('No user context');
    }

    console.log('========== MODULE ACCESS CHECK ==========');
    console.log('User ID:', user.id);
    console.log('User Role:', user.role);
    console.log('School ID:', user.schoolId);
    console.log('Required Module:', requiredModule);

    // Platform administrators bypass tenant modules. Institution admins
    // follow the same module switches as the rest of their institution.
    if (user.role === 'SUPER_ADMIN') {
      console.log('Admin access granted');
      return true;
    }

    // Public accounts share the campus feed and are not attached to a paid
    // School module subscription, so let them post and upload feed media.
    if (user.role === 'PUBLIC' && ['feed', 'careers'].includes(requiredModule)) {
      return true;
    }

    // Check institution association.
    if (!user.schoolId) {
      console.error('MODULE ACCESS DENIED: Missing schoolId');

      throw new ForbiddenException(
        'Your account is not linked to an institution.',
      );
    }

    const hasAccess = await this.schoolsService.hasModule(
      user.schoolId,
      requiredModule,
    );

    console.log('Module Access Result:', hasAccess);
    console.log('=========================================');

    if (!hasAccess) {
      throw new ForbiddenException(
        `Module "${requiredModule}" is not enabled for your institution.`,
      );
    }

    return true;
  }
}
