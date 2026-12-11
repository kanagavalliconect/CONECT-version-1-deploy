import { IsOptional, IsIn, IsString, IsDateString } from 'class-validator';

export class DashboardV3QueryDto {
  @IsOptional()
  @IsIn(['today', 'yesterday', 'week', 'month', 'custom'])
  range?: 'today' | 'yesterday' | 'week' | 'month' | 'custom' = 'today';

  @IsOptional()
  @IsDateString()
  from?: string;

  @IsOptional()
  @IsDateString()
  to?: string;

  @IsOptional()
  @IsString()
  academicYear?: string;

  @IsOptional()
  @IsString()
  classRoomId?: string;

  @IsOptional()
  @IsString()
  section?: string;

  @IsOptional()
  @IsIn(['MALE', 'FEMALE'])
  gender?: 'MALE' | 'FEMALE';
}