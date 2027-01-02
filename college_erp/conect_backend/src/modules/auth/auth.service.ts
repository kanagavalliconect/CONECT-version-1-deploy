import {
  Injectable,
  UnauthorizedException,
  ConflictException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { PrismaService } from '../../database/prisma.service';
import { RedisService } from '../../redis/redis.service';
import * as bcrypt from 'bcrypt';
import { Role } from '@prisma/client';
import { RegisterDto } from './dto/register.dto';

@Injectable()
export class AuthService {
  constructor(
    private prisma: PrismaService,
    private jwt: JwtService,
    private redis: RedisService,
  ) {}

  async login(email: string, password: string, role: Role) {
    const normalizedEmail = email.trim().toLowerCase();

    const user = await this.prisma.user.findUnique({
      where: { email: normalizedEmail },
    });

    if (user) {
      if (user.isActive === false) {
        throw new UnauthorizedException('Account disabled');
      }

      if (role === 'ADMIN') {
        if (
          ![
            'ADMIN',
            'COLLEGE_ADMIN',
            'COLLEGE_FACULTY',
            'SUPER_ADMIN',
          ].includes(user.role)
        ) {
          throw new UnauthorizedException('Role mismatch');
        }
      } else if (role === 'TEACHER') {
        // College teachers log in with role COLLEGE_FACULTY (school teachers use TEACHER).
        if (!['TEACHER', 'COLLEGE_FACULTY'].includes(user.role)) {
          throw new UnauthorizedException('Role mismatch');
        }
      } else if (role === 'STUDENT' || role === 'COLLEGE_STUDENT') {
        // College students are stored as COLLEGE_STUDENT; school students as STUDENT.
        if (!['STUDENT', 'COLLEGE_STUDENT'].includes(user.role)) {
          throw new UnauthorizedException('Role mismatch');
        }
      } else if (user.role !== role) {
        throw new UnauthorizedException('Role mismatch');
      }

      const valid = await bcrypt.compare(password, user.password);
      if (!valid) {
        throw new UnauthorizedException('Invalid credentials');
      }

      return this.issueTokens(
        user.id,
        user.email,
        user.role,
        user.collegeId,
        false,
      );
    }

    const collegeAdmin = await this.prisma.collegeAdmin.findUnique({
      where: { email: normalizedEmail },
    });

    if (!collegeAdmin) {
      throw new UnauthorizedException('Invalid credentials');
    }

    if (role === 'ADMIN') {
      if (
        !['COLLEGE_ADMIN', 'COLLEGE_FACULTY', 'COLLEGE_STUDENT'].includes(
          collegeAdmin.role,
        )
      ) {
        throw new UnauthorizedException('Role mismatch');
      }
    } else if (collegeAdmin.role !== role) {
      throw new UnauthorizedException('Role mismatch');
    }

    const valid = await bcrypt.compare(password, collegeAdmin.password);
    if (!valid) {
      throw new UnauthorizedException('Invalid credentials');
    }

    return this.issueTokens(
      collegeAdmin.id,
      collegeAdmin.email,
      collegeAdmin.role,
      collegeAdmin.collegeId,
      true,
    );
  }

  async register(dto: RegisterDto) {
    const exists = await this.prisma.user.findUnique({
      where: { email: dto.email },
    });
    if (exists) throw new ConflictException('Email already registered');

    const hashed = await bcrypt.hash(dto.password, 10);
    const user = await this.prisma.user.create({
      data: {
        email: dto.email,
        password: hashed,
        name: dto.name,
        role: dto.role,
        collegeId: dto.collegeId,
        parentOf: dto.parentOf,
      },
    });

    return this.issueTokens(
      user.id,
      user.email,
      user.role,
      user.collegeId,
      false,
    );
  }

  /**
   * Self-service public registration. Creates a PUBLIC user that is NOT linked
   * to any college (collegeId = null). Public content is anchored to a hidden
   * host college at write time, not on the user.
   */
  async registerPublic(dto: {
    name: string;
    email: string;
    password: string;
  }) {
    const email = dto.email.trim().toLowerCase();
    const exists = await this.prisma.user.findUnique({ where: { email } });
    if (exists) throw new ConflictException('Email already registered');

    const hashed = await bcrypt.hash(dto.password, 10);
    const user = await this.prisma.user.create({
      data: {
        email,
        password: hashed,
        name: dto.name.trim(),
        role: 'PUBLIC',
        collegeId: null,
      },
    });

    return this.issueTokens(user.id, user.email, user.role, user.collegeId, false);
  }

  /**
   * "Continue with Google". Verifies the Google ID token via Google's tokeninfo
   * endpoint (no extra dependency), then finds-or-creates a PUBLIC user by the
   * verified email and issues our own tokens.
   */
  async googleLogin(idToken: string) {
    const clientId = process.env.GOOGLE_CLIENT_ID;
    if (!clientId) {
      throw new UnauthorizedException(
        'Google sign-in is not configured on the server',
      );
    }

    let payload: any;
    try {
      const res = await fetch(
        `https://oauth2.googleapis.com/tokeninfo?id_token=${encodeURIComponent(
          idToken,
        )}`,
      );
      if (!res.ok) throw new Error('tokeninfo rejected');
      payload = await res.json();
    } catch {
      throw new UnauthorizedException('Invalid Google token');
    }

    // Reject tokens not minted for OUR OAuth client (prevents token replay
    // from any other Google app), wrong issuer, or unverified email.
    if (payload?.aud !== clientId) {
      throw new UnauthorizedException('Google token audience mismatch');
    }
    if (
      payload?.iss !== 'accounts.google.com' &&
      payload?.iss !== 'https://accounts.google.com'
    ) {
      throw new UnauthorizedException('Google token issuer mismatch');
    }
    if (payload?.email_verified !== 'true' || !payload?.email) {
      throw new UnauthorizedException('Google account email not verified');
    }

    const email = String(payload.email).trim().toLowerCase();
    let user = await this.prisma.user.findUnique({ where: { email } });

    if (user) {
      if (user.isActive === false) {
        throw new UnauthorizedException('Account disabled');
      }
      // The public "Continue with Google" flow must not grant access to a
      // privileged (non-public) account.
      if (user.role !== 'PUBLIC') {
        throw new UnauthorizedException(
          'This Google account is not a public account',
        );
      }
    } else {
      // First Google sign-in — provision a PUBLIC account (no usable password).
      const random = Math.random().toString(36).slice(2) + Date.now().toString();
      const hashed = await bcrypt.hash(random, 10);
      user = await this.prisma.user.create({
        data: {
          email,
          password: hashed,
          name: String(payload.name || email.split('@')[0]),
          role: 'PUBLIC',
          collegeId: null,
        },
      });
    }

    return this.issueTokens(
      user.id,
      user.email,
      user.role,
      user.collegeId,
      false,
    );
  }

  async issueTokens(
    userId: string,
    email: string,
    role: Role,
    collegeId: string | null,
    isCollegeAdmin: boolean = false,
  ) {
    const payload = { sub: userId, email, role, collegeId };
    const accessToken = await this.jwt.signAsync(payload, {
      expiresIn: process.env.JWT_EXPIRES_IN || '365d',
    });
    const refreshToken = await this.jwt.signAsync(payload, {
      expiresIn: process.env.JWT_REFRESH_EXPIRES_IN || '365d',
    });

    if (isCollegeAdmin) {
      await this.prisma.collegeAdmin.update({
        where: { id: userId },
        data: { refreshToken: await bcrypt.hash(refreshToken, 10) },
      });
    } else {
      await this.prisma.user.update({
        where: { id: userId },
        data: { refreshToken: await bcrypt.hash(refreshToken, 10) },
      });
    }

    return {
      accessToken,
      refreshToken,
      user: { id: userId, email, role, collegeId },
    };
  }

  async refresh(refreshToken: string) {
    let payload: any;
    try {
      payload = await this.jwt.verifyAsync(refreshToken);
    } catch {
      throw new UnauthorizedException('Invalid refresh token');
    }

    const lockKey = `refresh:lock:${payload.sub}`;
    const gotLock = await this.redis.setNx(lockKey, '1', 10);
    if (!gotLock) {
      await new Promise((r) => setTimeout(r, 300));
      const collegeAdmin = await this.prisma.collegeAdmin.findUnique({
        where: { id: payload.sub },
      });
      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
      });
      if (collegeAdmin) {
        if (!collegeAdmin.refreshToken) throw new UnauthorizedException();
        return this.issueTokens(
          collegeAdmin.id,
          collegeAdmin.email,
          collegeAdmin.role,
          collegeAdmin.collegeId,
          true,
        );
      }
      if (!user?.refreshToken) throw new UnauthorizedException();
      return this.issueTokens(
        user.id,
        user.email,
        user.role,
        user.collegeId,
        false,
      );
    }

    try {
      const collegeAdmin = await this.prisma.collegeAdmin.findUnique({
        where: { id: payload.sub },
      });
      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
      });

      if (collegeAdmin) {
        if (!collegeAdmin.refreshToken)
          throw new UnauthorizedException('Session revoked');
        const valid = await bcrypt.compare(
          refreshToken,
          collegeAdmin.refreshToken,
        );
        if (!valid)
          throw new UnauthorizedException('Refresh token reused or revoked');
        return await this.issueTokens(
          collegeAdmin.id,
          collegeAdmin.email,
          collegeAdmin.role,
          collegeAdmin.collegeId,
          true,
        );
      }

      if (!user?.refreshToken)
        throw new UnauthorizedException('Session revoked');
      const valid = await bcrypt.compare(refreshToken, user.refreshToken);
      if (!valid)
        throw new UnauthorizedException('Refresh token reused or revoked');
      return await this.issueTokens(
        user.id,
        user.email,
        user.role,
        user.collegeId,
        false,
      );
    } finally {
      await this.redis.del(lockKey);
    }
  }

  async logout(userId: string) {
    const collegeAdmin = await this.prisma.collegeAdmin.findUnique({
      where: { id: userId },
    });
    if (collegeAdmin) {
      await this.prisma.collegeAdmin.update({
        where: { id: userId },
        data: { refreshToken: null },
      });
      return { success: true };
    }

    await this.prisma.user.update({
      where: { id: userId },
      data: { refreshToken: null },
    });
    return { success: true };
  }

  async getMe(userId: string) {
    const collegeAdmin = await this.prisma.collegeAdmin.findUnique({
      where: { id: userId },
      select: {
        id: true,
        email: true,
        name: true,
        role: true,
        collegeId: true,
        avatarUrl: true,
        createdAt: true,
        college: {
          select: {
            id: true,
            name: true,
            code: true,
            logoUrl: true,
            status: true,
            subscriptionPlan: true,
          },
        },
      },
    });

    if (collegeAdmin) {
      const collegeModules = await this.prisma.collegeModule.findMany({
        where: { collegeId: collegeAdmin.collegeId, enabled: true },
        select: { moduleKey: true },
      });
      const modules = collegeModules.map((m) => m.moduleKey);
      return {
        ...collegeAdmin,
        modules,
        institutionType: 'COLLEGE',
        collegeId: collegeAdmin.collegeId,
        college: collegeAdmin.college,
      };
    }

    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: {
        id: true,
        email: true,
        name: true,
        role: true,
        collegeId: true,
        avatarUrl: true,
        parentOf: true,
        college: { select: { id: true, name: true, logoUrl: true } },
        staff: { select: { id: true } },
        student: { select: { id: true } },
      },
    });
    if (!user) throw new UnauthorizedException();

    let modules: string[] = [];
    if (user.role === 'SUPER_ADMIN') {
      modules = ['*'];
    } else if (user.collegeId) {
      const collegeModules = await this.prisma.collegeModule.findMany({
        where: { collegeId: user.collegeId, enabled: true },
        select: { moduleKey: true },
      });
      modules = collegeModules.map((m) => m.moduleKey);
    }

    return {
      ...user,
      modules,
      institutionType: 'COLLEGE',
      collegeId: user.collegeId,
      staffId: user.staff?.id ?? null,
      studentId: user.student?.id ?? null,
    };
  }

  async findByEmail(email: string) {
    const user = await this.prisma.user.findUnique({ where: { email } });
    if (user) return user;
    return this.prisma.collegeAdmin.findUnique({ where: { email } });
  }

  async resetPassword(email: string, newPassword: string) {
    const user = await this.prisma.user.findUnique({ where: { email } });
    if (user) {
      const hashed = await bcrypt.hash(newPassword, 10);
      await this.prisma.user.update({
        where: { id: user.id },
        data: { password: hashed, refreshToken: null },
      });
      return { success: true };
    }

    const collegeAdmin = await this.prisma.collegeAdmin.findUnique({
      where: { email },
    });
    if (!collegeAdmin) throw new UnauthorizedException('User not found');

    const hashed = await bcrypt.hash(newPassword, 10);
    await this.prisma.collegeAdmin.update({
      where: { id: collegeAdmin.id },
      data: { password: hashed, refreshToken: null },
    });
    return { success: true };
  }

  async changePassword(
    userId: string,
    currentPassword: string,
    newPassword: string,
  ) {
    const user = await this.prisma.user.findUnique({ where: { id: userId } });
    if (user) {
      const valid = await bcrypt.compare(currentPassword, user.password);
      if (!valid) throw new UnauthorizedException('Current password is incorrect');
      const hashed = await bcrypt.hash(newPassword, 10);
      await this.prisma.user.update({
        where: { id: userId },
        data: { password: hashed, refreshToken: null },
      });
      return { message: 'Password changed successfully' };
    }

    const collegeAdmin = await this.prisma.collegeAdmin.findUnique({
      where: { id: userId },
    });
    if (!collegeAdmin) throw new UnauthorizedException('User not found');

    const valid = await bcrypt.compare(currentPassword, collegeAdmin.password);
    if (!valid) throw new UnauthorizedException('Current password is incorrect');

    const hashed = await bcrypt.hash(newPassword, 10);
    await this.prisma.collegeAdmin.update({
      where: { id: collegeAdmin.id },
      data: { password: hashed, refreshToken: null },
    });
    return { message: 'Password changed successfully' };
  }
}
