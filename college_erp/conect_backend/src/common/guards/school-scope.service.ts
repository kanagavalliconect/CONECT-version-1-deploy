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

    // ✅ PUBLIC role — same school scope, no admin overrides allowed
    if (user.role === 'PUBLIC') {
      return { schoolId: user.schoolId, isPublic: true };
    }

    if (!user.schoolId)
      throw new ForbiddenException('No school context on token');

    // SUPER_ADMIN override
    if (user.role === 'SUPER_ADMIN' && override) {
      return { schoolId: override };
    }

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
