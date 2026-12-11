import { Role } from '@prisma/client';

export interface JwtUser {
  id: string;
  sub: string;
  email: string;
  name: string;
  role: Role;
  schoolId: string;
  collegeId: string;
}
