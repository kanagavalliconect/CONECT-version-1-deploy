import 'dart:typed_data';

import 'package:excel/excel.dart';
import 'package:flutter/foundation.dart';

class ExcelParserService {
  static List<Map<String, dynamic>> parse(Uint8List bytes) {
    if (bytes.isEmpty) {
      throw const FormatException('The selected Excel file is empty.');
    }

    try {
      debugPrint('========== EXCEL PARSING STARTED ==========');
      debugPrint('File size: ${bytes.length} bytes');

      // Decode Excel workbook.
      final Excel excel;

      try {
        excel = Excel.decodeBytes(bytes);
      } catch (e, stackTrace) {
        debugPrint('EXCEL DECODE ERROR: $e');
        debugPrint('$stackTrace');

        throw FormatException(
          'Unable to open Excel workbook. '
          'Please upload a valid, unprotected .xlsx file. Details: $e',
        );
      }

      if (excel.tables.isEmpty) {
        throw const FormatException(
          'No worksheets found in this Excel file.',
        );
      }

      debugPrint('Worksheets: ${excel.tables.keys.toList()}');

      // Find the first non-empty worksheet.
      final sheet = excel.tables.values.firstWhere(
        (table) => table.rows.any(
          (row) => row.any(
            (cell) => _cellText(cell).isNotEmpty,
          ),
        ),
        orElse: () => throw const FormatException(
          'All worksheets are empty.',
        ),
      );

      debugPrint('Worksheet rows: ${sheet.rows.length}');

      // Find the first non-empty row as the header row.
      final headerIndex = sheet.rows.indexWhere(
        (row) => row.any(
          (cell) => _cellText(cell).isNotEmpty,
        ),
      );

      if (headerIndex == -1) {
        throw const FormatException('No column headers found.');
      }

      final headers = sheet.rows[headerIndex].map((cell) {
        return _normalizeHeader(_cellText(cell));
      }).toList();

      if (headers.every((header) => header.isEmpty)) {
        throw const FormatException(
          'The first non-empty row must contain column headers.',
        );
      }

      debugPrint('Detected headers: $headers');

      // Detect duplicate mapped headers.
      final nonEmptyHeaders = headers.where((h) => h.isNotEmpty).toList();
      if (nonEmptyHeaders.toSet().length != nonEmptyHeaders.length) {
        throw const FormatException(
          'Duplicate column headers found. '
          'Please check your Excel header row.',
        );
      }

      final rows = <Map<String, dynamic>>[];

      for (var i = headerIndex + 1; i < sheet.rows.length; i++) {
        final cells = sheet.rows[i];

        final row = <String, dynamic>{
          '_row': i + 1,
        };

        var hasData = false;

        for (var j = 0; j < headers.length; j++) {
          final header = headers[j];

          if (header.isEmpty) continue;

          final value = j < cells.length ? _cellText(cells[j]) : '';

          row[header] = value;

          if (value.isNotEmpty) {
            hasData = true;
          }
        }

        // Ignore completely empty rows.
        if (!hasData) continue;

        // Split full name when first and last names are missing.
        final firstName = row['firstName']?.toString().trim() ?? '';
        final fullName = row['fullName']?.toString().trim() ?? '';

        if (firstName.isEmpty && fullName.isNotEmpty) {
          final parts = fullName.split(RegExp(r'\s+'));

          row['firstName'] = parts.first;
          row['lastName'] = parts.length > 1 ? parts.sublist(1).join(' ') : '';
        }

        rows.add(row);
      }

      if (rows.isEmpty) {
        throw const FormatException(
          'No student or teacher records found. '
          'Enter at least one record below the header row.',
        );
      }

      debugPrint('Successfully parsed ${rows.length} records.');
      debugPrint('First record: ${rows.first}');
      debugPrint('========== EXCEL PARSING COMPLETED ==========');

      return rows;
    } on FormatException {
      rethrow;
    } catch (e, stackTrace) {
      debugPrint('UNEXPECTED EXCEL ERROR: $e');
      debugPrint('$stackTrace');

      throw FormatException(
        'Excel parsing failed. Actual error: $e',
      );
    }
  }

  // Safely read Excel cell values, including null cells.
  static String _cellText(dynamic cell) {
    if (cell == null) return '';

    try {
      final value = cell.value;

      if (value == null) return '';

      return value.toString().trim();
    } catch (e) {
      debugPrint('Cell reading error: $e');
      return '';
    }
  }

  // Convert different Excel header names into backend field names.
  static String _normalizeHeader(String raw) {
    final h = raw
        .replaceAll('\uFEFF', '')
        .trim()
        .toLowerCase()
        .replaceAll(RegExp(r'[^a-z0-9]'), '');

    const aliases = {
      // Student
      'admissionno': 'admissionNo',
      'admissionnumber': 'admissionNo',
      'studentid': 'admissionNo',
      'rollno': 'rollNo',
      'rollnumber': 'rollNo',

      // Names
      'firstname': 'firstName',
      'lastname': 'lastName',
      'fullname': 'fullName',
      'studentname': 'fullName',
      'teachername': 'fullName',
      'name': 'fullName',

      // Personal details
      'dob': 'dob',
      'dateofbirth': 'dob',
      'gender': 'gender',
      'bloodgroup': 'bloodGroup',

      // Class details
      'class': 'classSection',
      'classname': 'classSection',
      'classsection': 'classSection',
      'section': 'section',

      // Contact details
      'email': 'email',
      'emailaddress': 'email',
      'phone': 'phone',
      'mobileno': 'phone',
      'mobile': 'phone',
      'phonenumber': 'phone',

      // Guardian details
      'guardianname': 'guardianName',
      'parentname': 'guardianName',
      'fathername': 'guardianName',
      'guardianphone': 'guardianPhone',
      'parentphone': 'guardianPhone',
      'guardianemail': 'guardianEmail',
      'parentemail': 'guardianEmail',

      // Address
      'address': 'address',
      'addressline': 'address',

      // Teacher details
      'employeeno': 'employeeNo',
      'employeeid': 'employeeNo',
      'qualification': 'qualification',
      'specialization': 'specialization',
      'joiningdate': 'joiningDate',
      'subjects': 'subjects',
      'subject': 'subjects',
      'assignedclasses': 'assignedClasses',
      'classroomids': 'classRoomIds',
      'classrooms': 'classRoomIds',

      // Dates and status
      'admissiondate': 'admissionDate',
      'status': 'status',
    };

    return aliases[h] ?? h;
  }
}
