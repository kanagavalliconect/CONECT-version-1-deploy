import { IsArray, IsBoolean, IsDateString, IsInt, IsOptional, IsString, Max, MaxLength, Min } from 'class-validator';

export class AwardCreditsDto {
  @IsArray() @IsString({ each: true }) studentProfileIds!: string[];
  @IsString() @MaxLength(160) title!: string;
  @IsOptional() @IsString() categoryId?: string;
  @IsOptional() @IsString() description?: string;
  @IsString() @MaxLength(500) reason!: string;
  @IsInt() @Min(1) @Max(10000) points!: number;
  @IsOptional() @IsDateString() achievementDate?: string;
  @IsOptional() @IsString() evidenceUrl?: string;
}

export class CreditRequestDto {
  @IsString() studentProfileId!: string;
  @IsString() @MaxLength(160) title!: string;
  @IsOptional() @IsString() categoryId?: string;
  @IsOptional() @IsString() description?: string;
  @IsString() @MaxLength(500) reason!: string;
  @IsInt() @Min(1) @Max(10000) proposedPoints!: number;
  @IsOptional() @IsDateString() achievementDate?: string;
  @IsOptional() @IsString() evidenceUrl?: string;
}

export class ReviewCreditRequestDto {
  @IsOptional() @IsInt() @Min(1) @Max(10000) approvedPoints?: number;
  @IsOptional() @IsString() @MaxLength(500) reason?: string;
}

export class RejectCreditRequestDto {
  @IsString() @MaxLength(500) reason!: string;
}

export class RevokeCreditsDto {
  @IsString() @MaxLength(500) reason!: string;
}

export class SaveCategoryDto {
  @IsString() @MaxLength(80) name!: string;
  @IsOptional() @IsString() @MaxLength(300) description?: string;
  @IsOptional() @IsString() icon?: string;
  @IsOptional() @IsBoolean() isActive?: boolean;
}

export class SaveMilestoneDto {
  @IsString() @MaxLength(80) name!: string;
  @IsInt() @Min(1) @Max(1000000) threshold!: number;
  @IsOptional() @IsString() icon?: string;
  @IsOptional() @IsBoolean() isActive?: boolean;
}

export class SaveCreditSettingsDto {
  @IsOptional() @IsBoolean() teacherDirectAwards?: boolean;
  @IsOptional() @IsBoolean() studentLeaderboard?: boolean;
  @IsOptional() @IsBoolean() parentLeaderboard?: boolean;
}
