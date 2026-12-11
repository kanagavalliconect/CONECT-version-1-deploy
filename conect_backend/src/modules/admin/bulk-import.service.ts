
import { Injectable } from '@nestjs/common';
import { PrismaService } from '../../database/prisma.service';
import { SchoolScopeService } from '../../common/guards/school-scope.service';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';
import * as bcrypt from 'bcrypt';

// Convert Excel serial dates and common date formats.
function parseExcelDate(value: any): Date | null {
  if (value === null || value === undefined || value === '') {
    return null;
  }

  if (value instanceof Date) {
    if (isNaN(value.getTime())) {
      throw new Error('Invalid date value');
    }
    return value;
  }

  const text = String(value).trim();

  if (!text) return null;

  // Excel serial date.
  if (/^\d+(\.\d+)?$/.test(text)) {
    const serial = Number(text);

    if (serial >= 20000 && serial <= 80000) {
      const date = new Date(
        Date.UTC(1899, 11, 30) + Math.floor(serial) * 86400000,
      );

      if (!isNaN(date.getTime())) return date;
    }
  }

  const match = text.match(
  /^(\d{1,2})[/-](\d{1,2})[/-](\d{4})$/,
  );

 

  if (match) {
    const day = Number(match[1]);
    const month = Number(match[2]);
    const year = Number(match[3]);

    const date = new Date(Date.UTC(year, month - 1, day));

    if (
      date.getUTCFullYear() !== year ||
      date.getUTCMonth() !== month - 1 ||
      date.getUTCDate() !== day
    ) {
      throw new Error(`Invalid date: ${text}`);
    }

    return date;
  }

  // ISO and other supported date strings.
  const date = new Date(text);

  if (isNaN(date.getTime())) {
    throw new Error(`Invalid date: ${text}`);
  }

  return date;
}

function normalizeClassKey(value: any): string {
  return String(value ?? '').trim().toLowerCase().replace(/\s+/g, '');
}

function getClassName(row: any): string {
  const className = String(row.classSection ?? '').trim();
  const section = String(row.section ?? '').trim();

  if (!className) return '';

  // If classSection already contains a section, use it as-is.
  if (className.includes('-')) return className;

  return section ? `${className}-${section}` : className;
}

function splitValues(value: any): string[] {
  if (Array.isArray(value)) {
    return value
      .map((item) => String(item).trim())
      .filter(Boolean);
  }

  if (!value) return [];

  return String(value)
    .split(/[,;|]/)
    .map((item) => item.trim())
    .filter(Boolean);
}

function getText(value: any): string | null {
  if (value === null || value === undefined) return null;

  const text = String(value).trim();
  return text || null;
}

@Injectable()
export class BulkImportService {
  constructor(
    private prisma: PrismaService,
    private schoolScope: SchoolScopeService,
  ) {}

  // Build a class map for the current institution.
  private async getClassMap(schoolId: string) {
    const classes = await this.prisma.classRoom.findMany({
      where: { schoolId },
    });

    const classMap = new Map<string, string | null>();

    for (const classroom of classes) {
      const key = normalizeClassKey(
        `${classroom.name}-${classroom.section}`,
      );

      // Do not silently select the wrong academic-year classroom.
      if (classMap.has(key)) {
        classMap.set(key, null);
      } else {
        classMap.set(key, classroom.id);
      }
    }

    return classMap;
  }

  private resolveClass(
    classMap: Map<string, string | null>,
    className: string,
  ): string {
    const key = normalizeClassKey(className);

    if (!classMap.has(key)) {
      throw new Error(`Class not found: ${className}`);
    }

    const classRoomId = classMap.get(key);

    if (!classRoomId) {
      throw new Error(
        `Multiple classrooms match ${className}. Please verify the academic year.`,
      );
    }

    return classRoomId;
  }

  // ==========================================
  // STUDENT BULK IMPORT
  // ==========================================

  async importStudents(user: JwtUser, rows: any[]) {
    const { schoolId } = this.schoolScope.scope(user);

    const results = {
      success: 0,
      failed: 0,
      skipped: 0,
      errors: [] as any[],
    };

    if (!rows?.length) {
      throw new Error('No student rows received.');
    }

    const defaultPassword = await bcrypt.hash('Student@123', 10);
    const classMap = await this.getClassMap(schoolId);

    for (const row of rows) {
      try {
        const admissionNo = getText(row.admissionNo);

        if (!admissionNo) {
          throw new Error('Admission number is required.');
        }

        // Duplicate admission number.
        const existingStudent =
          await this.prisma.studentProfile.findFirst({
            where: {
              schoolId,
              admissionNo,
            },
          });

        if (existingStudent) {
          results.skipped++;
          results.errors.push({
            row: row._row,
            error: `Duplicate admission number: ${admissionNo}`,
          });
          continue;
        }

        const email =
          getText(row.email)?.toLowerCase() ||
          `${admissionNo}@temp.local`;

        // User email is globally unique.
        const existingEmail = await this.prisma.user.findUnique({
          where: { email },
        });

        if (existingEmail) {
          throw new Error(`Email already exists: ${email}`);
        }

        const firstName = getText(row.firstName);
        const lastName = getText(row.lastName);
        const fullName = getText(row.fullName);

        const name =
          [firstName, lastName].filter(Boolean).join(' ') ||
          fullName ||
          'Student';

        const className = getClassName(row);

        const classRoomId = className
          ? this.resolveClass(classMap, className)
          : null;

        const dob = parseExcelDate(row.dob);
        const admissionDate = parseExcelDate(row.admissionDate);

        await this.prisma.$transaction(async (tx) => {
          const newUser = await tx.user.create({
            data: {
              email,
              password: defaultPassword,
              name,
              role: 'STUDENT',
              schoolId,
              phone: getText(row.phone),
            },
          });

          await tx.studentProfile.create({
            data: {
              schoolId,
              userId: newUser.id,
              admissionNo,
              admissionDate: admissionDate ?? undefined,
              classRoomId,
              rollNo: getText(row.rollNo),
              dob,
              gender: getText(row.gender),
              bloodGroup: getText(row.bloodGroup),
              address: getText(row.address),
              guardianName: getText(row.guardianName),
              guardianPhone: getText(row.guardianPhone),
              guardianEmail: getText(row.guardianEmail)?.toLowerCase() ?? null,
              status: getText(row.status) ?? 'ACTIVE',
            },
          });
        });

        results.success++;
      } catch (error: any) {
        results.failed++;

        results.errors.push({
          row: row._row,
          error: error.message || 'Student import failed.',
        });
      }
    }

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'bulk_import.students',
        targetType: 'StudentProfile',
        targetId: 'bulk',
        metadata: {
          total: rows.length,
          success: results.success,
          skipped: results.skipped,
          failed: results.failed,
        },
      },
    });

    return results;
  }

  // ==========================================
  // TEACHER BULK IMPORT
  // ==========================================

  async importTeachers(user: JwtUser, rows: any[]) {
    const { schoolId } = this.schoolScope.scope(user);

    const results = {
      success: 0,
      failed: 0,
      skipped: 0,
      errors: [] as any[],
    };

    if (!rows?.length) {
      throw new Error('No teacher rows received.');
    }

    const defaultPassword = await bcrypt.hash('Teacher@123', 10);
    const classMap = await this.getClassMap(schoolId);

    for (const row of rows) {
      try {
        const employeeNo = getText(row.employeeNo);

        if (!employeeNo) {
          throw new Error('Employee number is required.');
        }

        // Duplicate employee number.
        const existingTeacher =
          await this.prisma.teacherProfile.findFirst({
            where: {
              schoolId,
              employeeNo,
            },
          });

        if (existingTeacher) {
          results.skipped++;
          results.errors.push({
            row: row._row,
            error: `Duplicate employee number: ${employeeNo}`,
          });
          continue;
        }

        const email =
          getText(row.email)?.toLowerCase() ||
          `${employeeNo}@temp.local`;

        const existingEmail = await this.prisma.user.findUnique({
          where: { email },
        });

        if (existingEmail) {
          throw new Error(`Email already exists: ${email}`);
        }

        const firstName = getText(row.firstName);
        const lastName = getText(row.lastName);
        const fullName = getText(row.fullName);

        const name =
          [firstName, lastName].filter(Boolean).join(' ') ||
          fullName ||
          'Teacher';

        const subjects = splitValues(row.subjects);

        // Accept multiple classes separated by commas, semicolons or |.
        const assignedClasses = splitValues(row.assignedClasses);

        if (assignedClasses.length === 0) {
          const singleClass = getClassName(row);
          if (singleClass) assignedClasses.push(singleClass);
        }

        const classRoomIds: string[] = [];

        for (const className of assignedClasses) {
          const classRoomId = this.resolveClass(classMap, className);

          if (!classRoomIds.includes(classRoomId)) {
            classRoomIds.push(classRoomId);
          }
        }

        const joiningDate = parseExcelDate(row.joiningDate);

        await this.prisma.$transaction(async (tx) => {
          const newUser = await tx.user.create({
            data: {
              email,
              password: defaultPassword,
              name,
              role: 'TEACHER',
              schoolId,
              phone: getText(row.phone),
            },
          });

          await tx.teacherProfile.create({
            data: {
              schoolId,
              userId: newUser.id,
              employeeNo,
              qualification: getText(row.qualification),
              specialization: getText(row.specialization),
              joiningDate,
              subjects,
              classRoomIds,
              status: getText(row.status) ?? 'ACTIVE',
            },
          });
        });

        results.success++;
      } catch (error: any) {
        results.failed++;

        results.errors.push({
          row: row._row,
          error: error.message || 'Teacher import failed.',
        });
      }
    }

    await this.prisma.auditLog.create({
      data: {
        actorId: user.id,
        action: 'bulk_import.teachers',
        targetType: 'TeacherProfile',
        targetId: 'bulk',
        metadata: {
          total: rows.length,
          success: results.success,
          skipped: results.skipped,
          failed: results.failed,
        },
      },
    });

    return results;
  }
}
