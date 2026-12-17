import { IsString, IsOptional, IsEmail } from 'class-validator';

export class LinkChildDto {
  @IsString()
  studentId: string;

  @IsString()
  @IsEmail()
  parentEmail: string;

  @IsString()
  parentPassword: string;

  @IsString()
  @IsOptional()
  relation?: string;
}
