import { IsArray, IsEmail, IsInt, IsObject, IsOptional, IsString, Min, MinLength, ValidateNested } from 'class-validator';
import { Type } from 'class-transformer';

class AdminAccountDto {
  @IsString()
  @MinLength(2)
  name: string;

  @IsOptional()
  @IsObject()
  theme?: {
    themeName?: string;
    primaryColor?: string;
    secondaryColor?: string;
    accentColor?: string;
    sidebarColor?: string;
    backgroundColor?: string;
    surfaceColor?: string;
    textColor?: string;
    themeMode?: string;
  };

  @IsEmail()
  email: string;

  @IsString()
  @MinLength(6)
  password: string;

  @IsString()
  @MinLength(3)
  username: string;
}

class ModuleConfigDto {
  @IsString()
  moduleKey: string;

  @IsString()
  enabled: string; // "true" | "false"
}

export class CreateSchoolDto {
  // Step 1
  @IsString()
  @MinLength(2)
  name: string;

  @IsString()
  code: string;

  @IsString()
  type: string;

  @IsOptional()
  @IsString()
  board?: string;

  @IsOptional()
  @IsInt()
  @Min(1800)
  establishedYear?: number;

  @IsOptional()
  @IsString()
  logoUrl?: string;

  @IsOptional()
  @IsString()
  description?: string;

  @IsOptional()
  @IsString()
  website?: string;

  // Step 2
  @IsOptional()
  @IsEmail()
  email?: string;

  @IsOptional()
  @IsString()
  phone?: string;

  @IsOptional()
  @IsString()
  altPhone?: string;

  @IsOptional()
  @IsString()
  addressLine1?: string;

  @IsOptional()
  @IsString()
  addressLine2?: string;

  @IsOptional()
  @IsString()
  city?: string;

  @IsOptional()
  @IsString()
  district?: string;

  @IsOptional()
  @IsString()
  state?: string;

  @IsOptional()
  @IsString()
  country?: string;

  @IsOptional()
  @IsString()
  pincode?: string;

  // Step 3 — Admin account
  @ValidateNested()
  @Type(() => AdminAccountDto)
  admin: AdminAccountDto;

  // Step 4
  @IsOptional()
  @IsString()
  academicYear?: string;

  @IsOptional()
  @IsArray()
  classesOffered?: string[];

  @IsOptional()
  @IsArray()
  sections?: string[];

  @IsOptional()
  @IsString()
  medium?: string;

  @IsOptional()
  @IsInt()
  studentCapacity?: number;

  @IsOptional()
  @IsInt()
  staffCapacity?: number;

  @IsOptional()
  @IsArray()
  workingDays?: string[];

  @IsOptional()
  @IsString()
  sessionStartDate?: string;

  @IsOptional()
  @IsString()
  sessionEndDate?: string;

  // Step 5
  @IsOptional()
  @IsString()
  subscriptionPlan?: string;

  @IsOptional()
  @IsString()
  subscriptionStart?: string;

  @IsOptional()
  @IsString()
  subscriptionEnd?: string;

  @IsOptional()
  @IsString()
  status?: string;

  @IsOptional()
  @IsString()
  bannerUrl?: string; // ✅ ADD THIS

  // Step 6 — Modules
  @IsOptional()
  @IsArray()
  @ValidateNested({ each: true })
  @Type(() => ModuleConfigDto)
  modules?: ModuleConfigDto[];
}