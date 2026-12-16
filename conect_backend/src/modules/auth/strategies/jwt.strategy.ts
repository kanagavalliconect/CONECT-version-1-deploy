import { Injectable, UnauthorizedException } from '@nestjs/common';
import { PassportStrategy } from '@nestjs/passport';
import { ExtractJwt, Strategy } from 'passport-jwt';
import { ConfigService } from '@nestjs/config';
import { PrismaService } from '../../../database/prisma.service';
import { JwtUser } from '../../../common/interfaces/jwt-user.interface';
import { SubscriptionsService } from '../../subscriptions/subscriptions.service';

@Injectable()
export class JwtStrategy extends PassportStrategy(Strategy) {
  constructor(
    private prisma: PrismaService,
    config: ConfigService,
    private readonly subscriptions: SubscriptionsService,
  ) {
    super({
      jwtFromRequest: ExtractJwt.fromAuthHeaderAsBearerToken(),
      ignoreExpiration: false,
      secretOrKey: config.getOrThrow<string>('JWT_SECRET'),
    });
  }

  async validate(payload: any): Promise<JwtUser> {
    const user = await this.prisma.user.findUnique({
      where: { id: payload.sub },
      select: {
        id: true,
        email: true,
        name: true,
        role: true,
        schoolId: true,
        status: true,
      },
    });

    if (!user) {
      throw new UnauthorizedException('User not found');
    }

    if (user.status === 'BLOCKED') {
      throw new UnauthorizedException('Your account has been blocked. Contact support.');
    }

    await this.subscriptions.assertInstitutionAccess(user.schoolId, user.role);

    return {
      id: user.id,
      sub: user.id,
      email: user.role === 'PUBLIC' && payload.email ? payload.email : user.email,
      name: user.name,
      role: user.role,
      schoolId: user.schoolId,
      status: user.status,
    };
  }
}
