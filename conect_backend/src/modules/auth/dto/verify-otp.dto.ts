import { IsEmail, IsEnum, IsString, Length } from 'class-validator';
import { Role } from '@prisma/client';

export class VerifyOtpDto {
  @IsEmail()
  email: string;

  @IsString()
  @Length(6, 6, { message: 'OTP must be exactly 6 digits' })
  otp: string;

  @IsEnum(Role)
  role: Role;
}
