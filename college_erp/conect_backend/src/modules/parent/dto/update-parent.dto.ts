import { IsEmail, IsOptional, IsString, MinLength } from 'class-validator';

export class UpdateParentDto {
  @IsOptional()
  @IsEmail({}, { message: 'Enter a valid email address' })
  email?: string;

  @IsOptional()
  @IsString()
  @MinLength(6, { message: 'Password must be at least 6 characters' })
  password?: string;
}
