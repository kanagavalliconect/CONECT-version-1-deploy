import { IsString, IsNotEmpty, IsInt, IsBoolean, IsIn } from 'class-validator';

export class CreateSubjectDto {
  @IsString()
  @IsNotEmpty()
  collegeId: string;

  @IsString()
  @IsNotEmpty()
  name: string;

  @IsString()
  @IsNotEmpty()
  code: string;

  @IsString()
  @IsIn(['CORE', 'LANGUAGE', 'ELECTIVE'])
  type: string;

  @IsInt()
  credits: number;

  @IsBoolean()
  isActive: boolean;
}
