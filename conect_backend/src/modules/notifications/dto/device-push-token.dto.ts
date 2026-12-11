import { IsOptional, IsString, MaxLength, MinLength } from 'class-validator';

export class DevicePushTokenDto {
  @IsString()
  @MinLength(20)
  @MaxLength(4096)
  token: string;

  @IsOptional()
  @IsString()
  @MaxLength(32)
  platform?: string;
}
