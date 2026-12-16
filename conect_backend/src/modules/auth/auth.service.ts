import {
  Injectable,
  UnauthorizedException,
  ConflictException,
} from '@nestjs/common';
import { JwtService } from '@nestjs/jwt';
import { PrismaService } from '../../database/prisma.service';
import { InstitutionContextService } from '../../database/institution-context.service';
import { RedisService } from '../../redis/redis.service';
import * as bcrypt from 'bcrypt';
import { Role } from '@prisma/client';
import { RegisterDto } from './dto/register.dto';
import { createHash, randomBytes } from 'crypto';
import { getFirebaseAdminApp } from '../../common/firebase-admin-app';
import { getAuth } from 'firebase-admin/auth';
import { SubscriptionsService } from '../subscriptions/subscriptions.service';

function getFirebaseAdminAuth() {
  return getAuth(getFirebaseAdminApp());
}

@Injectable()
export class AuthService {
  constructor(
    private prisma: PrismaService,
    private jwt: JwtService,
    private redis: RedisService,
    private institutionContext: InstitutionContextService,
    private readonly subscriptions: SubscriptionsService,
  ) {}


  private async getAssignedTheme(schoolId: string) {
    try {
      const theme = await this.prisma.theme.findUnique({ where: { schoolId } });
      if (!theme?.updatedBy) return null;

      const assignedBy = await this.prisma.user.findUnique({
        where: { id: theme.updatedBy },
        select: { role: true },
      });
      if (assignedBy?.role !== Role.SUPER_ADMIN) return null;

      return { ...theme, themeVersion: theme.updatedAt.getTime() };
    } catch {
      // Theme loading must never prevent authentication; Flutter applies default.
      return null;
    }
  }
async login(email: string, password: string, role: Role) {
  const institution = String(role).startsWith('COLLEGE_') ? 'COLLEGE' : 'SCHOOL';
  return this.institutionContext.run(institution, async () => {
  const normalizedEmail = email.trim().toLowerCase();

  const user = await this.prisma.user.findFirst({
    where: {
      email: {
        equals: normalizedEmail,
        mode: 'insensitive',
      },
    },
  });
  if (!user) {
    throw new UnauthorizedException('Invalid credentials');
  }

  if (user.status === 'BLOCKED') {
    throw new UnauthorizedException('Your account has been blocked. Contact support.');
  }
 
  console.log('Email found:', !!user);
  console.log('Requested role:', role);
  console.log('Database role:', user?.role);

 

  if (user.role !== role) {
    throw new UnauthorizedException('Invalid credentials');
  }

  const valid = await bcrypt.compare(
    password,
    user.password,
  );

  console.log('Password valid:', valid);

  if (!valid) {
    throw new UnauthorizedException('Invalid credentials');
  }

  return this.issueTokens(
    user.id,
    user.email,
    user.role,
    user.schoolId,
  );
  });
}

async loginWithGoogle(idToken: string) {
  let decodedToken;

  try {
    // Verify the token signature, issuer, audience and expiry. A revocation
    // check requires a Firebase Admin service credential, which is not needed
    // for validating this signed Firebase ID token.
    decodedToken = await getFirebaseAdminAuth().verifyIdToken(idToken);
  } 

  catch (error) {
    console.error('FIREBASE ADMIN TOKEN VERIFICATION FAILED:', error);
    throw new UnauthorizedException('Invalid or expired Google token');
  }
  
  

  if (!decodedToken.email || decodedToken.email_verified !== true) {
    throw new UnauthorizedException('Verified Google email is required');
  }

  const email = decodedToken.email.toLowerCase().trim();
  const googleUid = decodedToken.uid;

  // Google identity is resolved only to Public users. An institutional user
  // with the same email is never reused for Public login.
  const publicGoogleEmail = `google-${createHash('sha256').update(googleUid).digest('hex')}@public.conect.invalid`;
  const existingUser = await this.prisma.user.findFirst({
    where: {
      role: Role.PUBLIC,
      OR: [
        { email: { equals: email, mode: 'insensitive' } },
        { email: publicGoogleEmail },
      ],
    },
  });

  if (existingUser) {
    if (existingUser.status === 'BLOCKED') {
      throw new UnauthorizedException('Your account has been blocked');
    }

    return this.issueTokens(
      existingUser.id,
      email,
      Role.PUBLIC,
      existingUser.schoolId,
    );
  }

  // Ensure first-time Google users have the shared Public community school.
  const publicSchool = await this.prisma.school.upsert({
    where: {
      code: 'CONECT-PUBLIC-001',
    },
    create: {
      name: 'Conect Public Community',
      code: 'CONECT-PUBLIC-001',
      type: 'Public Community',
      status: 'ACTIVE',
    },
    update: {},
  });

  if (publicSchool.status !== 'ACTIVE') {
    throw new ConflictException(
      'Conect Public Community is currently unavailable.',
    );
  }

  // Generate an internal password; it is never shared with the user
  const randomPassword = randomBytes(32).toString('hex');
  const hashedPassword = await bcrypt.hash(randomPassword, 10);

  // Keep the institutional email unique. A Public account that shares that
  // address gets an internal database email; the verified Google email is
  // derived from the verified Google UID and returned to the Public client.
  const emailOwner = await this.prisma.user.findFirst({
    where: { email: { equals: email, mode: 'insensitive' } },
    select: { id: true },
  });
  const publicEmail = emailOwner ? publicGoogleEmail : email;

  const newUser = await this.prisma.user.create({
    data: {
      email: publicEmail,
      password: hashedPassword,
      name:
        decodedToken.name ||
        email.split('@')[0],
      role: Role.PUBLIC,
      schoolId: publicSchool.id,
      avatarUrl: decodedToken.picture || null,
    },
  });

  return this.issueTokens(
    newUser.id,
    email,
    newUser.role,
    newUser.schoolId,
  );
}


  
  async register(dto: RegisterDto) {
    if (dto.role !== Role.PUBLIC) {
      throw new UnauthorizedException('Self-registration is available for Public accounts only');
    }

    const normalizedEmail = dto.email.trim().toLowerCase();

    const exists = await this.prisma.user.findUnique({
      where: { email: normalizedEmail },
   });
   
   
    
    if (exists) throw new ConflictException('Email already registered');

    const hashed = await bcrypt.hash(dto.password, 10);
    const user = await this.prisma.user.create({
      data: {
        email: normalizedEmail,
        password: hashed,
        name: dto.name,
        role: dto.role,
        schoolId: dto.schoolId,
        parentOf: dto.parentOf,
      },
    });

    return this.issueTokens(user.id, user.email, user.role, user.schoolId);
  }

  async issueTokens(
    userId: string,
    email: string,
    role: Role,
    schoolId: string,
  ) {
    await this.subscriptions.assertInstitutionAccess(schoolId, role);
    const payload = { sub: userId, email, role, schoolId };
    const accessToken = await this.jwt.signAsync(payload, {
      expiresIn: '15m',
    });
    const refreshToken = await this.jwt.signAsync(payload, {
      expiresIn: '30d',
    });

    await this.prisma.user.update({
      where: { id: userId },
      data: { refreshToken: await bcrypt.hash(refreshToken, 10) },
    });

    const fullUser = await this.prisma.user.findUnique({
      where: { id: userId },
      select: {
        id: true,
        email: true,
        name: true,
        role: true,
        schoolId: true,
        avatarUrl: true,
        parentOf: true,
        school: {
          select: {
            id: true,
            name: true,
            logoUrl: true,
            bannerUrl: true,
            institutionType: true,
          },
        },
      },
    });

    const theme = schoolId ? await this.getAssignedTheme(schoolId) : null;

    let modules: string[] = [];
    let disabledModules: string[] = [];
    if (role === 'SUPER_ADMIN') {
      modules = ['*'];
    } else if (schoolId) {
      const moduleStates = await this.prisma.schoolModule.findMany({
        where: { schoolId },
        select: { moduleKey: true, enabled: true },
      });
      modules = moduleStates
        .filter((m) => m.enabled)
        .map((m) => m.moduleKey);
      disabledModules = moduleStates
        .filter((m) => !m.enabled)
        .map((m) => m.moduleKey);
    }

    return {
      accessToken,
      refreshToken,
      user: {
        ...fullUser,
        email,
        modules,
        disabledModules,
        theme,
        institutionType: fullUser?.school?.institutionType ?? 'SCHOOL',
      },
    };
  }

  async refresh(refreshToken: string) {
    let payload: any;
    try {
      payload = await this.jwt.verifyAsync(refreshToken);
    } catch (error) {
      console.error('FIREBASE TOKEN VERIFICATION ERROR:', error);
      throw new UnauthorizedException('Invalid or expired Google token');
    }

    const institution =
      typeof payload.role === 'string' && payload.role.startsWith('COLLEGE_')
        ? 'COLLEGE'
        : 'SCHOOL';
    return this.institutionContext.run(institution, async () => {

    const lockKey = `refresh:lock:${payload.sub}`;
    const gotLock = await this.redis.setNx(lockKey, '1', 10);
    if (!gotLock) {
      await new Promise((r) => setTimeout(r, 300));
      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
      });
      if (!user?.refreshToken) throw new UnauthorizedException();
      return this.issueTokens(user.id, payload.email ?? user.email, user.role, user.schoolId);
    }

    try {
      const user = await this.prisma.user.findUnique({
        where: { id: payload.sub },
      });
      if (!user?.refreshToken)
        throw new UnauthorizedException('Session revoked');

      const valid = await bcrypt.compare(refreshToken, user.refreshToken);
      if (!valid)
        throw new UnauthorizedException('Refresh token reused or revoked');

      return await this.issueTokens(
        user.id,
        payload.email ?? user.email,
        user.role,
        user.schoolId,
      );
    } finally {
      await this.redis.del(lockKey);
    }
    });
  }

  async logout(userId: string) {
    await this.prisma.user.update({
      where: { id: userId },
      data: { refreshToken: null },
    });
    return { success: true };
  }

  async getMe(userId: string, tokenEmail?: string) {
    const user = await this.prisma.user.findUnique({
      where: { id: userId },
      select: {
        id: true,
        email: true,
        name: true,
        role: true,
        schoolId: true,
        avatarUrl: true,
        parentOf: true,
        school: {
          select: {
            id: true,
            name: true,
            logoUrl: true,
            bannerUrl: true,
            institutionType: true,
          },
        },
      },
    });

    if (!user) throw new UnauthorizedException('User not found');

    const theme = user.schoolId ? await this.getAssignedTheme(user.schoolId) : null;

    let modules: string[] = [];
    let disabledModules: string[] = [];
    if (user.role === 'SUPER_ADMIN') {
      modules = ['*'];
    } else {
      const moduleStates = await this.prisma.schoolModule.findMany({
        where: { schoolId: user.schoolId },
        select: { moduleKey: true, enabled: true },
      });
      modules = moduleStates
        .filter((m) => m.enabled)
        .map((m) => m.moduleKey);
      disabledModules = moduleStates
        .filter((m) => !m.enabled)
        .map((m) => m.moduleKey);
    }

    return {
      ...user,
      email: user.role === Role.PUBLIC ? tokenEmail ?? user.email : user.email,
      modules,
      disabledModules,
      theme,
      institutionType: user.school?.institutionType ?? 'SCHOOL',
    };
  }

  async findByEmail(email: string) {
    return this.prisma.user.findFirst({
      where: { email: { equals: email.trim(), mode: 'insensitive' } },
    });
  }

  async findByEmailAndRole(email: string, role: Role) {
    const institution = String(role).startsWith('COLLEGE_') ? 'COLLEGE' : 'SCHOOL';
    return this.institutionContext.run(institution, () =>
      this.prisma.user.findFirst({
        where: {
          email: { equals: email.trim(), mode: 'insensitive' },
          role,
        },
      }),
    );
  }

  async registerPublic(dto: {
    email: string;
    password: string;
    name: string;
  }) {
    const email = dto.email.trim().toLowerCase();
    const exists = await this.prisma.user.findFirst({
      where: { email: { equals: email, mode: 'insensitive' } },
    });
    if (exists) throw new ConflictException('Email already registered');

    // Public accounts belong to a shared community institution. Users should
    // not need an institution-specific ID to join the public experience.
    const publicSchool = await this.prisma.school.upsert({
      where: { code: 'CONECT-PUBLIC-001' },
      create: {
        name: 'Conect Public Community',
        code: 'CONECT-PUBLIC-001',
        type: 'Public Community',
        status: 'ACTIVE',
      },
      update: {},
    });
    if (publicSchool.status !== 'ACTIVE') {
      throw new ConflictException('Conect Public Community is currently unavailable.');
    }

    const hashed = await bcrypt.hash(dto.password, 10);
    const user = await this.prisma.user.create({
      data: {
        email,
        password: hashed,
        name: dto.name.trim(),
        role: 'PUBLIC',
        schoolId: publicSchool.id,
      },
    });

    return this.issueTokens(user.id, user.email, user.role, user.schoolId);
  }

  async resetPassword(
    email: string,
    newPassword: string,
    role: Role,
    userId?: string,
  ) {
    const institution = String(role).startsWith('COLLEGE_') ? 'COLLEGE' : 'SCHOOL';
    return this.institutionContext.run(institution, async () => {
    const user = await this.prisma.user.findFirst({
      where: {
        ...(userId ? { id: userId } : {}),
        email: { equals: email.trim(), mode: 'insensitive' },
        role,
      },
    });
    if (!user) throw new UnauthorizedException('Account does not match the selected role');

    const hashed = await bcrypt.hash(newPassword, 10);
    await this.prisma.user.update({
      where: { id: user.id },
      data: { password: hashed, refreshToken: null },
    });
    return { success: true };
    });
  }
}
