
import {
  BadRequestException,
  Body,
  Controller,
  Post,
  UploadedFile,
  UseGuards,
  UseInterceptors,
} from '@nestjs/common';

import { FileInterceptor } from '@nestjs/platform-express';
import { memoryStorage } from 'multer';
import { read, utils } from 'xlsx';

import { BulkImportService } from './bulk-import.service';

import { JwtAuthGuard } from '../../common/guards/jwt-auth.guard';
import { RolesGuard } from '../../common/guards/roles.guard';
import { Roles } from '../../common/decorators/roles.decorator';
import { CurrentUser } from '../../common/decorators/current-user.decorator';
import { JwtUser } from '../../common/interfaces/jwt-user.interface';

@Controller('admin/bulk-import')
@UseGuards(JwtAuthGuard, RolesGuard)
@Roles('ADMIN', 'SUPER_ADMIN')
export class BulkImportController {
  constructor(private readonly bulkImport: BulkImportService) {}

  // ============================================
  // STUDENT JSON IMPORT
  // Saves students after preview confirmation
  // ============================================

  @Post('students')
  importStudents(
    @CurrentUser() user: JwtUser,
    @Body() body: { rows: any[] },
  ) {
    if (!Array.isArray(body?.rows)) {
      throw new BadRequestException('Rows must be an array');
    }

    return this.bulkImport.importStudents(user, body.rows);
  }

  // ============================================
  // TEACHER JSON IMPORT
  // Saves teachers after preview confirmation
  // ============================================

  @Post('teachers')
  importTeachers(
    @CurrentUser() user: JwtUser,
    @Body() body: { rows: any[] },
  ) {
    if (!Array.isArray(body?.rows)) {
      throw new BadRequestException('Rows must be an array');
    }

    return this.bulkImport.importTeachers(user, body.rows);
  }

  // ============================================
  // STUDENT EXCEL PREVIEW
  // Does NOT save data to database
  // ============================================

  @Post('students/preview')
  @UseInterceptors(
    FileInterceptor('file', {
      storage: memoryStorage(),
      limits: {
        fileSize: 10 * 1024 * 1024,
      },
    }),
  )
  previewStudents(
    @UploadedFile() file: Express.Multer.File,
  ) {
    const rows = this.parseExcelFile(file);

    return {
      total: rows.length,
      rows,
    };
  }

  // ============================================
  // TEACHER EXCEL PREVIEW
  // Does NOT save data to database
  // ============================================

  @Post('teachers/preview')
  @UseInterceptors(
    FileInterceptor('file', {
      storage: memoryStorage(),
      limits: {
        fileSize: 10 * 1024 * 1024,
      },
    }),
  )
  previewTeachers(
    @UploadedFile() file: Express.Multer.File,
  ) {
    const rows = this.parseExcelFile(file);

    return {
      total: rows.length,
      rows,
    };
  }

  // ============================================
  // EXCEL FILE PARSER
  // Supports .xlsx files
  // ============================================

  private parseExcelFile(file?: Express.Multer.File): any[] {
    if (!file?.buffer?.length) {
      throw new BadRequestException(
        'Please upload an Excel file',
      );
    }

    const extension = file.originalname
      .split('.')
      .pop()
      ?.toLowerCase();

    if (extension !== 'xlsx') {
      throw new BadRequestException(
        'Only .xlsx files are supported',
      );
    }

    try {
      const workbook = read(file.buffer, {
        type: 'buffer',
        cellDates: true,
      });

      // Find the first worksheet containing data
      const sheetName = workbook.SheetNames.find((name) => {
        const sheet = workbook.Sheets[name];

        return (
          sheet &&
          utils.sheet_to_json(sheet, {
            header: 1,
          }).length > 0
        );
      });

      if (!sheetName) {
        throw new BadRequestException(
          'Excel workbook contains no data',
        );
      }

      const sheet = workbook.Sheets[sheetName];

      const rawRows: any[][] = utils.sheet_to_json(sheet, {
        header: 1,
        defval: '',
        raw: false,
        blankrows: false,
      });

      if (rawRows.length < 2) {
        throw new BadRequestException(
          'Excel file must contain a header row and at least one data row',
        );
      }

      // Normalize headers:
      // Admission Number -> admissionnumber
      // First Name -> firstname
      // Employee No -> employeeno

      const normalize = (value: any): string =>
        String(value ?? '')
          .replace(/^\uFEFF/, '')
          .trim()
          .toLowerCase()
          .replace(/[^a-z0-9]/g, '');

      const headers = rawRows[0].map(normalize);

      if (headers.every((header) => !header)) {
        throw new BadRequestException(
          'Excel header row is empty',
        );
      }

      // Detect duplicate column names
      const duplicateHeaders = headers.filter(
        (header, index) =>
          header && headers.indexOf(header) !== index,
      );

      if (duplicateHeaders.length) {
        throw new BadRequestException(
          `Duplicate column headers: ${[
            ...new Set(duplicateHeaders),
          ].join(', ')}`,
        );
      }

      // Excel column aliases
      const aliases: Record<string, string> = {
        // Student fields
        admissionnumber: 'admissionNo',
        admissionno: 'admissionNo',
        rollnumber: 'rollNo',
        rollno: 'rollNo',

        firstname: 'firstName',
        lastname: 'lastName',
        fullname: 'fullName',

        dateofbirth: 'dob',
        dob: 'dob',

        admissiondate: 'admissionDate',

        class: 'classSection',
        classname: 'classSection',
        classsection: 'classSection',
        section: 'section',

        bloodgroup: 'bloodGroup',

        guardianname: 'guardianName',
        guardianphone: 'guardianPhone',
        guardianemail: 'guardianEmail',

        // Teacher fields
        employeenumber: 'employeeNo',
        employeeno: 'employeeNo',

        dateofjoining: 'joiningDate',
        joiningdate: 'joiningDate',

        assignedclasses: 'assignedClasses',
        assignedclass: 'assignedClasses',

        qualification: 'qualification',
        specialization: 'specialization',
        subjects: 'subjects',

        // Common fields
        email: 'email',
        phonenumber: 'phone',
        phone: 'phone',
        address: 'address',
        gender: 'gender',
        status: 'status',
      };

      const rows: any[] = [];

      // Convert Excel rows into JSON
      for (
        let rowIndex = 1;
        rowIndex < rawRows.length;
        rowIndex++
      ) {
        const values = rawRows[rowIndex];

        // Ignore completely empty rows
        if (
          !values ||
          values.every(
            (value) =>
              String(value ?? '').trim() === '',
          )
        ) {
          continue;
        }

        // Excel row number:
        // Header = row 1
        // First data row = row 2
        const row: Record<string, any> = {
          _row: rowIndex + 1,
        };

        headers.forEach((header, columnIndex) => {
          if (!header) return;

          const key = aliases[header] ?? header;

          row[key] = String(
            values[columnIndex] ?? '',
          ).trim();
        });

        // Convert Full Name into First Name + Last Name
        if (
          row.fullName &&
          !row.firstName &&
          !row.lastName
        ) {
          const nameParts = row.fullName
            .trim()
            .split(/\s+/);

          row.firstName = nameParts.shift() ?? '';
          row.lastName = nameParts.join(' ');
        }

        rows.push(row);
      }

      if (!rows.length) {
        throw new BadRequestException(
          'No valid data rows found in Excel file',
        );
      }

      return rows;
    } catch (error) {
      if (error instanceof BadRequestException) {
        throw error;
      }

      throw new BadRequestException(
        `Unable to parse Excel file: ${
          error instanceof Error
            ? error.message
            : 'Unknown error'
        }`,
      );
    }
  }
}
