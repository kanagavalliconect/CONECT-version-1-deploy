import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class FeeModel {
  final String id;
  final String title;
  final int amount;
  final String status;
  final DateTime dueDate;

  FeeModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.status,
    required this.dueDate,
  });

  factory FeeModel.fromJson(Map<String, dynamic> json) => FeeModel(
        id: json['id']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        amount: (json['amount'] as num?)?.toInt() ?? 0,
        status: json['status']?.toString() ?? 'PENDING',
        dueDate: json['dueDate'] != null
            ? DateTime.parse(json['dueDate'].toString())
            : DateTime.now(),
      );
}

class AttendanceModel {
  final String id;
  final DateTime date;
  final String status;
  final String? gate;

  AttendanceModel({
    required this.id,
    required this.date,
    required this.status,
    this.gate,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> json) => AttendanceModel(
        id: json['id']?.toString() ?? '',
        date: json['date'] != null
            ? DateTime.parse(json['date'].toString())
            : DateTime.now(),
        status: json['status']?.toString() ?? 'ABSENT',
        gate: json['gate']?.toString(),
      );
}

final feesProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final cid = ref.watch(authProvider).user?.collegeId ?? '';
  final res =
      await DioClient.instance.client.get('/colleges/$cid/fees/dashboard');
  final data = res.data as Map<String, dynamic>;
  final summary = (data['summary'] as Map?)?.cast<String, dynamic>() ?? {};
  final rawTx = (data['transactions'] as List?) ?? [];
  final fees = rawTx
      .map((e) => FeeModel.fromJson((e as Map).cast<String, dynamic>()))
      .toList();
  return {
    'pending': (summary['pending'] as num?)?.toInt() ?? 0,
    'overdue': (summary['overdue'] as num?)?.toInt() ?? 0,
    'fees': fees,
  };
});

final attendanceProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final cid = ref.watch(authProvider).user?.collegeId ?? '';
  final res = await DioClient.instance.client.get('/colleges/$cid/stats');
  final data = res.data as Map<String, dynamic>;
  final percent = (data['attendancePercent'] ?? '0%').toString();
  return {'percent': percent};
});

// ─────────────────────────────────────────────────────────────
// HOMEWORK
// ─────────────────────────────────────────────────────────────

class HomeworkModel {
  final String id;
  final String subject;
  final String title;
  final String description;
  final DateTime dueDate;
  final bool submitted;

  HomeworkModel({
    required this.id,
    required this.subject,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.submitted,
  });

  factory HomeworkModel.fromJson(Map<String, dynamic> json) => HomeworkModel(
        id: json['id']?.toString() ?? '',
        subject: json['subject']?.toString() ?? '',
        title: json['title']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        dueDate: json['dueDate'] != null ? DateTime.parse(json['dueDate'].toString()) : DateTime.now(),
        submitted: json['submitted'] ?? false,
      );
}

final homeworkProvider = FutureProvider<List<HomeworkModel>>((ref) async {
  final res = await DioClient.instance.client.get('/campus/homework');
  final List<dynamic> raw = (res.data as List?) ?? [];
  return raw.map((e) => HomeworkModel.fromJson(e as Map<String, dynamic>)).toList();
});

// ─────────────────────────────────────────────────────────────
// REPORT CARD
// ─────────────────────────────────────────────────────────────

class SubjectGrade {
  final String subject;
  final String grade;
  final int percentage;
  final double gpa;

  SubjectGrade({required this.subject, required this.grade, required this.percentage, required this.gpa});

  factory SubjectGrade.fromJson(Map<String, dynamic> json) => SubjectGrade(
        subject: json['subject']?.toString() ?? '',
        grade: json['grade']?.toString() ?? '',
        percentage: (json['percentage'] as num?)?.toInt() ?? 0,
        gpa: (json['gpa'] as num?)?.toDouble() ?? 0.0,
      );
}

final reportCardProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final res = await DioClient.instance.client.get('/campus/report-card');
  final data = res.data as Map<String, dynamic>;
  
  final List<dynamic> rawSubjects = (data['subjects'] as List?) ?? [];
  final subjects = rawSubjects.map((e) => SubjectGrade.fromJson(e as Map<String, dynamic>)).toList();

  return {
    'gpa': (data['gpa'] as num?)?.toDouble() ?? 0.0,
    'subjects': subjects,
  };
});