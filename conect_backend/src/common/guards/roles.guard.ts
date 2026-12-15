import {
  CanActivate,
  ExecutionContext,
  ForbiddenException,
  Injectable,
} from '@nestjs/common';
import { Reflector } from '@nestjs/core';
import { Role } from '@prisma/client';
import { ROLES_KEY } from '../decorators/roles.decorator';

@Injectable()
export class RolesGuard implements CanActivate {
  constructor(private reflector: Reflector) {}

  canActivate(context: ExecutionContext): boolean {
    const requiredRoles = this.reflector.getAllAndOverride<Role[]>(ROLES_KEY, [
      context.getHandler(),
      context.getClass(),
    ]);

    // If no roles are required, allow access
    if (!requiredRoles || requiredRoles.length === 0) return true;

    const { user } = context.switchToHttp().getRequest();

    if (!user) {
      throw new ForbiddenException('No user context found in request');
    }

    // Platform administrators may use explicitly admin-scoped endpoints, but
    // must not inherit teacher, student, parent, or public permissions.
    const explicitAdminAccess =
      user.role === 'SUPER_ADMIN' && requiredRoles.includes('ADMIN' as Role);
    if (explicitAdminAccess) {
      return true;
    }

    if (!requiredRoles.includes(user.role)) {
      throw new ForbiddenException(`Insufficient permissions. Required: ${requiredRoles}, Got: ${user.role}`);
    }

    return true;
  }
}
