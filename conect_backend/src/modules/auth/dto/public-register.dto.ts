import { IsEmail, IsEnum, IsString, MinLength, IsOptional } from 'class-validator';
import { Role } from '@prisma/client';

export class RegisterDto {
  @IsEmail()
  email: string;

  @IsString()
  @MinLength(6)
  password: string;

  @IsString()
  name: string;

  @IsOptional()              // ← ADD
  @IsString()                // ← ADD
  phone?: string;            // ← ADD

  @IsEnum(Role)
  role: Role;

  @IsString()
  schoolId: string;

  @IsOptional()
  @IsString()
  parentOf?: string;
}