import { Injectable, ForbiddenException } from '@nestjs/common';
import { JwtUser } from '../interfaces/jwt-user.interface';

@Injectable()
export class SchoolScopeService {
  /**
   * Returns `{ schoolId }` for use in Prisma `where` clauses.
   * SUPER_ADMIN can pass `override` to inspect other schools.
   * PUBLIC role can only see public content (same school).
   */
  scope(user: JwtUser, override?: string) {
    if (!user) throw new ForbiddenException('No user context');

    // Platform administrators may work with an explicitly selected school
    // even when their account is not attached to one institution.
    if (user.role === 'SUPER_ADMIN' && override) {
      return { schoolId: override };
    }

    // Public accounts use their own institution context and cannot override it.
    if (user.role === 'PUBLIC') {
      return { schoolId: user.schoolId, isPublic: true };
    }

    if (!user.schoolId) throw new ForbiddenException('No school context on token');

    // Non-SUPER_ADMIN cannot access other schools
    if (user.role !== 'SUPER_ADMIN' && override && override !== user.schoolId) {
      throw new ForbiddenException('Cross-school access denied');
    }

    return { schoolId: user.schoolId };
  }

  /** For queries where the row itself must belong to the caller's school. */
  assertSameSchool(user: JwtUser, rowSchoolId: string | null | undefined) {
    if (!rowSchoolId || rowSchoolId !== user.schoolId) {
      throw new ForbiddenException('Resource not in your school');
    }
  }
}
