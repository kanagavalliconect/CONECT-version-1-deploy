import {
  ArrayNotEmpty,
  IsArray,
  IsBoolean,
  IsIn,
  IsInt,
  IsNotEmpty,
  IsOptional,
  IsString,
  Max,
  Min,
  ValidateNested,
} from 'class-validator';
import { Type } from 'class-transformer';

export const FEE_TYPES = [
  'TUITION',
  'HOSTEL',
  'LIBRARY',
  'EXAM',
  'TRANSPORT',
  'OTHER',
] as const;

export const PAYMENT_MODES = [
  'UPI',
  'CASH',
  'CARD',
  'BANK',
  'CHEQUE',
  'OTHER',
] as const;

// ── Assign / create student fees ───────────────────────────────
export class AssignFeeItemDto {
  @IsString()
  @IsNotEmpty()
  studentId: string;

  @IsInt()
  @Min(0)
  amount: number;

  @IsOptional()
  @IsInt()
  @Min(0)
  discount?: number;

  @IsOptional()
  @IsString()
  scholarshipId?: string;
}

export class AssignFeesDto {
  @IsString()
  @IsIn(FEE_TYPES as unknown as string[])
  feeType: string;

  @IsString()
  @IsNotEmpty()
  academicYear: string;

  @IsInt()
  @Min(1)
  semester: number;

  @IsString()
  @IsNotEmpty()
  dueDate: string;

  @IsArray()
  @ArrayNotEmpty()
  @ValidateNested({ each: true })
  @Type(() => AssignFeeItemDto)
  students: AssignFeeItemDto[];
}

// ── Collect a payment ──────────────────────────────────────────
export class CollectPaymentItemDto {
  @IsString()
  @IsNotEmpty()
  studentFeeId: string;

  @IsInt()
  @Min(1)
  amount: number;

  @IsOptional()
  @IsString()
  reference?: string;

  @IsOptional()
  @IsString()
  note?: string;
}

export class CollectPaymentDto {
  @IsString()
  @IsIn(PAYMENT_MODES as unknown as string[])
  mode: string;

  @IsOptional()
  @IsString()
  reference?: string;

  @IsOptional()
  @IsString()
  note?: string;

  @IsArray()
  @ArrayNotEmpty()
  @ValidateNested({ each: true })
  @Type(() => CollectPaymentItemDto)
  payments: CollectPaymentItemDto[];
}

// ── Refund a payment ───────────────────────────────────────────
export class RefundPaymentDto {
  @IsString()
  @IsNotEmpty()
  receiptId: string;

  @IsInt()
  @Min(1)
  amount: number;

  @IsOptional()
  @IsString()
  reason?: string;
}

// ── Settings ───────────────────────────────────────────────────
export class SaveFeeSettingsDto {
  @IsString()
  @IsNotEmpty()
  currency: string;

  @IsString()
  @IsNotEmpty()
  receiptPrefix: string;

  @IsString()
  @IsIn(PAYMENT_MODES as unknown as string[])
  defaultPaymentMode: string;

  @IsInt()
  @Min(0)
  lateFeeAmount: number;

  @IsInt()
  @Min(0)
  graceDays: number;

  @IsBoolean()
  requireReceiptNo: boolean;

  @IsBoolean()
  smsOnDue: boolean;

  @IsBoolean()
  emailOnDue: boolean;

  @IsBoolean()
  whatsappOnPayment: boolean;

  @IsBoolean()
  allowPartial: boolean;

  @IsBoolean()
  lockAfterDue: boolean;

  @IsBoolean()
  refundApproval: boolean;
}

// ── Installments ───────────────────────────────────────────────
export class CreateInstallmentsDto {
  @IsInt()
  @Min(2)
  @Max(24)
  count: number;

  @IsString()
  @IsNotEmpty()
  startDate: string;

  @IsOptional()
  @IsInt()
  @Min(1)
  @Max(365)
  intervalDays?: number;
}

// ── Bulk assign ────────────────────────────────────────────────
export class BulkAssignRowDto {
  @IsString()
  @IsNotEmpty()
  studentId: string;

  @IsInt()
  @Min(0)
  amount: number;

  @IsOptional()
  @IsInt()
  @Min(0)
  discount?: number;

  @IsOptional()
  @IsString()
  scholarshipId?: string;
}

export class BulkAssignFeesDto {
  @IsString()
  @IsNotEmpty()
  feeType: string;

  @IsString()
  @IsNotEmpty()
  academicYear: string;

  @IsInt()
  @Min(1)
  semester: number;

  @IsString()
  @IsNotEmpty()
  dueDate: string;

  @IsArray()
  @ArrayNotEmpty()
  @ValidateNested({ each: true })
  @Type(() => BulkAssignRowDto)
  rows: BulkAssignRowDto[];
}

// ── Reminders ──────────────────────────────────────────────────
export class SendRemindersDto {
  @IsOptional()
  @IsArray()
  @IsString({ each: true })
  studentIds?: string[];

  @IsOptional()
  @IsString()
  message?: string;
}
