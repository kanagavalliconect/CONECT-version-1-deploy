import {
  CanActivate,
  ExecutionContext,
  Injectable,
  UnauthorizedException,
} from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import { PrismaService } from '../../database/prisma.service';
import * as jwt from 'jsonwebtoken';

export type CommunitySource = 'SCHOOL' | 'COLLEGE';
export interface CommunityActor {
  id: string;
  key: string;
  source: CommunitySource;
  institutionId?: string;
  email: string;
  name: string;
  role: string;
}

@Injectable()
export class CommunityAuthGuard implements CanActivate {
  constructor(
    private readonly config: ConfigService,
    private readonly prisma: PrismaService,
  ) {}

  async canActivate(context: ExecutionContext): Promise<boolean> {
    const request = context.switchToHttp().getRequest();
    const authorization = request.headers.authorization as string | undefined;
    const token = authorization?.startsWith('Bearer ')
      ? authorization.slice(7)
      : '';
    if (!token) throw new UnauthorizedException('Authentication required');

    let payload: any;
    let source: CommunitySource | undefined;
    for (const candidate of [
      ['SCHOOL', this.config.get<string>('JWT_SECRET')],
      ['COLLEGE', this.config.get<string>('COLLEGE_JWT_SECRET')],
    ] as const) {
      if (!candidate[1]) continue;
      try {
        payload = jwt.verify(token, candidate[1]);
        source = candidate[0];
        break;
      } catch {
        // A token signed by the other institution is checked with its key next.
      }
    }
    if (!payload?.sub || !source) {
      throw new UnauthorizedException('Invalid community session');
    }

    let actor: CommunityActor | null = null;
    if (source === 'SCHOOL') {
      const user = await this.prisma.user.findUnique({
        where: { id: String(payload.sub) },
        select: { id: true, name: true, email: true, role: true, status: true, schoolId: true },
      });
      if (user && user.status !== 'BLOCKED') {
        actor = {
          id: user.id,
          key: `SCHOOL:${user.id}`,
          source,
          institutionId: user.schoolId,
          email: user.email,
          name: user.name,
          role: user.role,
        };
      }
    } else {
      const rows = await this.prisma.queryCollege<any[]>(
        `SELECT id, name, email, role::text AS role, "collegeId" AS "institutionId" FROM "User"
         WHERE id = $1 AND "isActive" = true
         UNION ALL
         SELECT id, name, email, role::text AS role, "collegeId" AS "institutionId" FROM "CollegeAdmin"
         WHERE id = $1
         LIMIT 1`,
        String(payload.sub),
      );
      if (rows[0]) {
        actor = {
          id: String(rows[0].id),
          key: `COLLEGE:${rows[0].id}`,
          source,
          institutionId: rows[0].institutionId ? String(rows[0].institutionId) : undefined,
          email: String(rows[0].email),
          name: String(rows[0].name),
          role: String(rows[0].role),
        };
      }
    }

    if (!actor) throw new UnauthorizedException('Account not found or disabled');
    request.communityActor = actor;
    return true;
  }
}
