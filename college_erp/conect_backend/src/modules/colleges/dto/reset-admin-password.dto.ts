import { IsString, MinLength } from 'class-validator';

export class ResetAdminPasswordDto {
  @IsString()
  adminId: string;

  @IsString()
  @MinLength(6, { message: 'Password must be at least 6 characters' })
  newPassword: string;
}