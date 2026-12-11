import { IsEmail, IsEnum, IsString, MinLength } from 'class-validator';
import { Role } from '@prisma/client';

export class LoginDto {
  @IsEmail()
  email: string;

  @IsString()
  @MinLength(6)
  password: string;

  @IsEnum(Role, {
    message: 'role must be STUDENT, PARENT, TEACHER, ADMIN, or SUPER_ADMIN',
  })
  role: Role;
}
