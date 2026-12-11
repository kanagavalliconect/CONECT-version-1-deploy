import { IsBoolean, IsInt, IsOptional, IsString, Min } from 'class-validator';

export class CreateJobDto {
  @IsString() title: string;
  @IsString() description: string;
  @IsInt() @Min(0) salaryMin: number;
  @IsInt() @Min(0) salaryMax: number;
  @IsString() salaryRange: string;
  @IsString() experience: string;
  @IsString() type: string;
  @IsOptional() @IsBoolean() urgent?: boolean;
  @IsOptional() @IsString({ each: true }) requirements?: string[];
}
