import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';

// ════════════════════════════════════════════════════════════════
//  MODELS
// ════════════════════════════════════════════════════════════════

class SubstituteAssignmentModel {
  final String id;
  final String date;
  final int period;
  final String status;
  final String subjectName;
  final String subjectCode;
  final String? subjectId;
  final String? courseOfferingId;
  final String? semesterId;
  final String originalTeacher;
  final String substituteTeacher;
  final String? reason;
  final String? createdAt;

  const SubstituteAssignmentModel({
    required this.id,
    required this.date,
    required this.period,
    required this.status,
    required this.subjectName,
    required this.subjectCode,
    this.subjectId,
    this.courseOfferingId,
    this.semesterId,
    required this.originalTeacher,
    required this.substituteTeacher,
    this.reason,
    this.createdAt,
  });

  factory SubstituteAssignmentModel.fromJson(Map<String, dynamic> json) {
    final subject = json['subject'] as Map<String, dynamic>? ?? const {};
    final original = json['originalStaff'] as Map<String, dynamic>? ?? const {};
    final substitute = json['substituteStaff'] as Map<String, dynamic>? ?? const {};
    return SubstituteAssignmentModel(
      id: json['id']?.toString() ?? '',
      date: json['date']?.toString().split('T').first ?? '',
      period: (json['period'] as num?)?.toInt() ?? 0,
      status: json['status']?.toString() ?? 'ASSIGNED',
      subjectName: subject['name']?.toString() ?? 'Subject',
      subjectCode: subject['code']?.toString() ?? '',
      subjectId: subject['id']?.toString(),
      courseOfferingId: json['courseOfferingId']?.toString(),
      semesterId: json['semesterId']?.toString(),
      originalTeacher: original['name']?.toString() ?? 'Scheduled teacher',
      substituteTeacher: substitute['name']?.toString() ?? 'Substitute teacher',
      reason: json['reason']?.toString(),
      createdAt: json['createdAt']?.toString(),
    );
  }

  bool get isAssigned => status == 'ASSIGNED';
  bool get isCancelled => status == 'CANCELLED';
  bool get isCompleted => status == 'COMPLETED';
}

class StaffOption {
  final String id;
  final String name;
  final String? employeeId;

  const StaffOption({required this.id, required this.name, this.employeeId});

  factory StaffOption.fromJson(Map<String, dynamic> json) => StaffOption(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    employeeId: json['employeeId']?.toString(),
  );

  String get displayLabel => employeeId != null && employeeId!.isNotEmpty
      ? '$name ($employeeId)'
      : name;
}

class SubjectOption {
  final String id;
  final String name;
  final String code;

  const SubjectOption({required this.id, required this.name, required this.code});

  factory SubjectOption.fromJson(Map<String, dynamic> json) => SubjectOption(
    id: json['id']?.toString() ?? '',
    name: json['name']?.toString() ?? '',
    code: json['code']?.toString() ?? '',
  );

  String get displayLabel => '$name ($code)';
}

class TimetableSlot {
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final String staffId;
  final String staffName;
  final int period;
  final String dayOfWeek;
  final String? courseOfferingId;
  final String? courseName;
  final String? courseCode;
  final String? departmentId;
  final String? semesterId;

  const TimetableSlot({
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.staffId,
    required this.staffName,
    required this.period,
    required this.dayOfWeek,
    this.courseOfferingId,
    this.courseName,
    this.courseCode,
    this.departmentId,
    this.semesterId,
  });

  factory TimetableSlot.fromJson(Map<String, dynamic> json) => TimetableSlot(
    subjectId: json['subjectId']?.toString() ?? '',
    subjectName: json['subjectName']?.toString() ?? '',
    subjectCode: json['subjectCode']?.toString() ?? '',
    staffId: json['staffId']?.toString() ?? '',
    staffName: json['staffName']?.toString() ?? '',
    period: (json['period'] as num?)?.toInt() ?? 0,
    dayOfWeek: json['dayOfWeek']?.toString() ?? '',
    courseOfferingId: json['courseOfferingId']?.toString(),
    courseName: json['courseName']?.toString(),
    courseCode: json['courseCode']?.toString(),
    departmentId: json['departmentId']?.toString(),
    semesterId: json['semesterId']?.toString(),
  );

  String get label => 'P$period • $subjectName • $staffName';
}

class SubstitutionsPageResponse {
  final List<SubstituteAssignmentModel> items;
  final int total;
  final int page;
  final int limit;
  final int totalPages;

  const SubstitutionsPageResponse({
    required this.items,
    required this.total,
    required this.page,
    required this.limit,
    required this.totalPages,
  });

  factory SubstitutionsPageResponse.fromJson(Map<String, dynamic> json) {
    return SubstitutionsPageResponse(
      items: ((json['items'] as List?) ?? [])
          .map((e) => SubstituteAssignmentModel.fromJson(e as Map<String, dynamic>))
          .toList(),
      total: (json['total'] as num?)?.toInt() ?? 0,
      page: (json['page'] as num?)?.toInt() ?? 1,
      limit: (json['limit'] as num?)?.toInt() ?? 20,
      totalPages: (json['totalPages'] as num?)?.toInt() ?? 1,
    );
  }

  bool get hasMore => page < totalPages;
}

// ════════════════════════════════════════════════════════════════
//  REPOSITORY
// ════════════════════════════════════════════════════════════════

class SubstitutionRepository {
  final Dio _dio = DioClient.instance.client;

  // ────────────────────────────────────────────────────────────────
  //  LIST — paginated with filters (admin view)
  // ────────────────────────────────────────────────────────────────
  Future<SubstitutionsPageResponse> list({
    required String collegeId,
    String? fromDate,
    String? toDate,
    String? date,
    String? status,
    String? staffId,
    String? courseOfferingId,
    String? semesterId,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _dio.get(
        '/colleges/$collegeId/substitutions',
        queryParameters: {
          if (fromDate != null && fromDate.isNotEmpty) 'fromDate': fromDate,
          if (toDate != null && toDate.isNotEmpty) 'toDate': toDate,
          if (date != null && date.isNotEmpty) 'date': date,
          if (status != null && status.isNotEmpty) 'status': status,
          if (staffId != null && staffId.isNotEmpty) 'staffId': staffId,
          if (courseOfferingId != null && courseOfferingId.isNotEmpty) 'courseOfferingId': courseOfferingId,
          if (semesterId != null && semesterId.isNotEmpty) 'semesterId': semesterId,
          'page': page,
          'limit': limit,
        },
      );
      return SubstitutionsPageResponse.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // ────────────────────────────────────────────────────────────────
  //  MINE — faculty view of own substitutions
  // ────────────────────────────────────────────────────────────────
  Future<SubstitutionsPageResponse> mine({
    required String collegeId,
    String? fromDate,
    String? toDate,
    String? date,
    String? status,
    int page = 1,
    int limit = 20,
  }) async {
    try {
      final response = await _dio.get(
        '/colleges/$collegeId/substitutions/mine',
        queryParameters: {
          if (fromDate != null && fromDate.isNotEmpty) 'fromDate': fromDate,
          if (toDate != null && toDate.isNotEmpty) 'toDate': toDate,
          if (date != null && date.isNotEmpty) 'date': date,
          if (status != null && status.isNotEmpty) 'status': status,
          'page': page,
          'limit': limit,
        },
      );
      return SubstitutionsPageResponse.fromJson(response.data as Map<String, dynamic>);
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // ────────────────────────────────────────────────────────────────
  //  Dropdown: staff options
  // ────────────────────────────────────────────────────────────────
  Future<List<StaffOption>> getStaffOptions({required String collegeId}) async {
    try {
      final response = await _dio.get('/colleges/$collegeId/substitutions/staff');
      final rows = response.data as List? ?? const [];
      return rows.map((e) => StaffOption.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // ────────────────────────────────────────────────────────────────
  //  Dropdown: subject options for offering + semester
  // ────────────────────────────────────────────────────────────────
  Future<List<SubjectOption>> getSubjectOptions({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
  }) async {
    try {
      final response = await _dio.get(
        '/colleges/$collegeId/substitutions/subjects',
        queryParameters: {
          'courseOfferingId': courseOfferingId,
          'semesterId': semesterId,
        },
      );
      final rows = response.data as List? ?? const [];
      return rows.map((e) => SubjectOption.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // ────────────────────────────────────────────────────────────────
  //  Timetable slots scheduled for a date
  // ────────────────────────────────────────────────────────────────
  Future<List<TimetableSlot>> getTimetableSlots({
    required String collegeId,
    required String date,
  }) async {
    try {
      final response = await _dio.get(
        '/colleges/$collegeId/substitutions/timetable-slots',
        queryParameters: {'date': date},
      );
      final rows = response.data as List? ?? const [];
      return rows.map((e) => TimetableSlot.fromJson(e as Map<String, dynamic>)).toList();
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // ────────────────────────────────────────────────────────────────
  //  CREATE — assign a substitute
  // ────────────────────────────────────────────────────────────────
  Future<void> create({
    required String collegeId,
    required String courseOfferingId,
    required String semesterId,
    required String subjectId,
    required String date,
    required int period,
    required String originalStaffId,
    required String substituteStaffId,
    String? reason,
  }) async {
    try {
      await _dio.post(
        '/colleges/$collegeId/substitutions',
        data: {
          'courseOfferingId': courseOfferingId,
          'semesterId': semesterId,
          'subjectId': subjectId,
          'date': date,
          'period': period,
          'originalStaffId': originalStaffId,
          'substituteStaffId': substituteStaffId,
          if (reason != null && reason.isNotEmpty) 'reason': reason,
        },
      );
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // ────────────────────────────────────────────────────────────────
  //  CANCEL
  // ────────────────────────────────────────────────────────────────
  Future<void> cancel({required String collegeId, required String id}) async {
    try {
      await _dio.delete('/colleges/$collegeId/substitutions/$id');
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }

  // ────────────────────────────────────────────────────────────────
  //  REPORT — substitute coverage vs attendance marked
  // ────────────────────────────────────────────────────────────────
  Future<List<SubstituteCoverageReportItem>> getSubstituteCoverageReport({
    required String collegeId,
    String? fromDate,
    String? toDate,
    String? date,
    String? courseOfferingId,
    String? semesterId,
    String? subjectId,
    String? staffId,
  }) async {
    try {
      final response = await _dio.get(
        '/colleges/$collegeId/substitutions/report',
        queryParameters: {
          if (fromDate != null && fromDate.isNotEmpty) 'fromDate': fromDate,
          if (toDate != null && toDate.isNotEmpty) 'toDate': toDate,
          if (date != null && date.isNotEmpty) 'date': date,
          if (courseOfferingId != null && courseOfferingId.isNotEmpty) 'courseOfferingId': courseOfferingId,
          if (semesterId != null && semesterId.isNotEmpty) 'semesterId': semesterId,
          if (subjectId != null && subjectId.isNotEmpty) 'subjectId': subjectId,
          if (staffId != null && staffId.isNotEmpty) 'staffId': staffId,
        },
      );
      final items = ((response.data['items'] as List?) ?? [])
          .map((e) => SubstituteCoverageReportItem.fromJson(e as Map<String, dynamic>))
          .toList();
      return items;
    } on DioException catch (error) {
      throw DioClient.handleError(error);
    }
  }
}

// ════════════════════════════════════════════════════════════════
//  REPORT MODELS
// ════════════════════════════════════════════════════════════════

class SubstituteCoverageReportItem {
  final String date;
  final String courseOfferingId;
  final String courseOfferingName;
  final String semesterId;
  final String semesterName;
  final int period;
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final String scheduledTeacherId;
  final String scheduledTeacherName;
  final String coverTeacherId;
  final String coverTeacherName;
  final String attendanceMarkedBy;
  final String attendanceMarkedByName;
  final int totalStudents;
  final int presentCount;
  final int absentCount;
  final int lateCount;

  const SubstituteCoverageReportItem({
    required this.date,
    required this.courseOfferingId,
    required this.courseOfferingName,
    required this.semesterId,
    required this.semesterName,
    required this.period,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.scheduledTeacherId,
    required this.scheduledTeacherName,
    required this.coverTeacherId,
    required this.coverTeacherName,
    required this.attendanceMarkedBy,
    required this.attendanceMarkedByName,
    required this.totalStudents,
    required this.presentCount,
    required this.absentCount,
    required this.lateCount,
  });

  factory SubstituteCoverageReportItem.fromJson(Map<String, dynamic> json) {
    return SubstituteCoverageReportItem(
      date: json['date']?.toString() ?? '',
      courseOfferingId: json['courseOfferingId']?.toString() ?? '',
      courseOfferingName: json['courseOfferingName']?.toString() ?? '',
      semesterId: json['semesterId']?.toString() ?? '',
      semesterName: json['semesterName']?.toString() ?? '',
      period: (json['period'] as num?)?.toInt() ?? 0,
      subjectId: json['subjectId']?.toString() ?? '',
      subjectName: json['subjectName']?.toString() ?? '',
      subjectCode: json['subjectCode']?.toString() ?? '',
      scheduledTeacherId: json['scheduledTeacherId']?.toString() ?? '',
      scheduledTeacherName: json['scheduledTeacherName']?.toString() ?? '',
      coverTeacherId: json['coverTeacherId']?.toString() ?? '',
      coverTeacherName: json['coverTeacherName']?.toString() ?? '',
      attendanceMarkedBy: json['attendanceMarkedBy']?.toString() ?? '',
      attendanceMarkedByName: json['attendanceMarkedByName']?.toString() ?? '',
      totalStudents: (json['totalStudents'] as num?)?.toInt() ?? 0,
      presentCount: (json['presentCount'] as num?)?.toInt() ?? 0,
      absentCount: (json['absentCount'] as num?)?.toInt() ?? 0,
      lateCount: (json['lateCount'] as num?)?.toInt() ?? 0,
    );
  }

  String get classLabel => '$courseOfferingName • $semesterName';
  String get statusSummary => 'P:$presentCount A:$absentCount L:$lateCount';
}

