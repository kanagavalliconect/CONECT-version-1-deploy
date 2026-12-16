
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../parent/presentation/providers/parent_dashboard_provider.dart';

// ============================================================
// COMMON HELPERS
// ============================================================

DateTime _feeDate(dynamic value) {
  return DateTime.tryParse(value?.toString() ?? '') ?? DateTime.now();
}

Map<String, dynamic> _feeMap(dynamic value) {
  if (value is Map) {
    return Map<String, dynamic>.from(value);
  }
  return {};
}

int _feeInt(dynamic value) {
  return (value as num?)?.toInt() ?? 0;
}

// ============================================================
// HOMEWORK ATTACHMENT
// ============================================================

class HomeworkAttachment {
  final String id;
  final String fileName;
  final String fileUrl;
  final String? mimeType;
  final int? fileSize;

  const HomeworkAttachment({
    required this.id,
    required this.fileName,
    required this.fileUrl,
    this.mimeType,
    this.fileSize,
  });

  factory HomeworkAttachment.fromJson(Map<String, dynamic> json) {
    return HomeworkAttachment(
      id: json['id']?.toString() ?? '',
      fileName: json['fileName']?.toString() ?? 'Attachment',
      fileUrl: json['fileUrl']?.toString() ?? '',
      mimeType: json['mimeType']?.toString(),
      fileSize: (json['fileSize'] as num?)?.toInt(),
    );
  }
}

// ============================================================
// FEE INSTALLMENT MODEL
// ============================================================

class FeeInstallmentModel {
  final String id;
  final int amount;
  final int paidAmount;
  final int remainingAmount;
  final String status;
  final DateTime dueDate;
  final DateTime? paidAt;
  final String? remarks;

  const FeeInstallmentModel({
    required this.id,
    required this.amount,
    required this.paidAmount,
    required this.remainingAmount,
    required this.status,
    required this.dueDate,
    this.paidAt,
    this.remarks,
  });

  bool get isPaid => status.toUpperCase() == 'PAID';

  bool get isOverdue {
    return remainingAmount > 0 &&
        dueDate.isBefore(DateTime.now()) &&
        !isPaid;
  }

  factory FeeInstallmentModel.fromJson(Map<String, dynamic> json) {
    final amount = _feeInt(json['amount']);
    final paidAmount = _feeInt(json['paidAmount']);

    final remainingAmount = json['remainingAmount'] != null
        ? _feeInt(json['remainingAmount'])
        : (amount - paidAmount).clamp(0, amount).toInt();

    return FeeInstallmentModel(
      id: json['id']?.toString() ?? '',
      amount: amount,
      paidAmount: paidAmount,
      remainingAmount: remainingAmount,
      status: json['status']?.toString() ?? 'PENDING',
      dueDate: _feeDate(json['dueDate']),
      paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
      remarks: json['remarks']?.toString(),
    );
  }
}

// ============================================================
// FEE PAYMENT MODEL
// ============================================================

class FeePaymentModel {
  final String id;
  final int amount;
  final String status;
  final String? method;
  final String? reference;
  final DateTime? paidAt;
  final DateTime? createdAt;

  const FeePaymentModel({
    required this.id,
    required this.amount,
    required this.status,
    this.method,
    this.reference,
    this.paidAt,
    this.createdAt,
  });

  bool get isSuccessful => status.toUpperCase() == 'SUCCESS';

  factory FeePaymentModel.fromJson(Map<String, dynamic> json) {
    return FeePaymentModel(
      id: json['id']?.toString() ?? '',
      amount: _feeInt(json['amount']),
      status: json['status']?.toString() ?? 'PENDING',
      method: (json['paymentMode'] ?? json['method'])?.toString(),
      reference: (json['receiptNumber'] ?? json['reference'])?.toString(),
      paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
      createdAt: DateTime.tryParse(json['createdAt']?.toString() ?? ''),
    );
  }
}

// ============================================================
// FEE RECEIPT MODEL
// ============================================================

class FeeReceiptModel {
  final String receiptNumber;
  final String paymentId;
  final String paymentStatus;
  final String? paymentMode;
  final int amountPaid;
  final DateTime? paidAt;
  final Map<String, dynamic> fee;
  final Map<String, dynamic> student;
  final Map<String, dynamic> institution;

  const FeeReceiptModel({
    required this.receiptNumber,
    required this.paymentId,
    required this.paymentStatus,
    required this.paymentMode,
    required this.amountPaid,
    required this.paidAt,
    required this.fee,
    required this.student,
    required this.institution,
  });

  factory FeeReceiptModel.fromJson(Map<String, dynamic> json) {
    return FeeReceiptModel(
      receiptNumber: json['receiptNumber']?.toString() ?? '',
      paymentId: json['paymentId']?.toString() ?? '',
      paymentStatus: json['paymentStatus']?.toString() ?? 'UNKNOWN',
      paymentMode: json['paymentMode']?.toString(),
      amountPaid: _feeInt(json['amountPaid']),
      paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
      fee: _feeMap(json['fee']),
      student: _feeMap(json['student']),
      institution: _feeMap(json['institution']),
    );
  }

  String get feeTitle => fee['title']?.toString() ?? 'Fee';

  String get studentName => student['name']?.toString() ?? 'Student';

  String get institutionName =>
      institution['name']?.toString() ?? 'Institution';
}

// ============================================================
// FEE RECEIPT REQUEST
// ============================================================

class FeeReceiptRequest {
  final String feeId;
  final String paymentId;

  const FeeReceiptRequest({
    required this.feeId,
    required this.paymentId,
  });

  @override
  bool operator ==(Object other) {
    return other is FeeReceiptRequest &&
        other.feeId == feeId &&
        other.paymentId == paymentId;
  }

  @override
  int get hashCode => Object.hash(feeId, paymentId);
}

// ============================================================
// FEE MODEL
// ============================================================

class FeeModel {
  final String id;
  final String title;
  final int amount;
  final int paidAmount;
  final int remainingAmount;
  final String status;
  final DateTime dueDate;
  final DateTime? paidAt;
  final int daysUntilDue;
  final bool isOverdue;
  final List<FeeInstallmentModel> installments;
  final List<FeePaymentModel> payments;

  const FeeModel({
    required this.id,
    required this.title,
    required this.amount,
    required this.paidAmount,
    required this.remainingAmount,
    required this.status,
    required this.dueDate,
    this.paidAt,
    this.daysUntilDue = 0,
    this.isOverdue = false,
    this.installments = const [],
    this.payments = const [],
  });

  bool get isPaid => remainingAmount <= 0 || status.toUpperCase() == 'PAID';

  bool get isPartial => paidAmount > 0 && remainingAmount > 0;

  bool get hasSuccessfulPayment =>
      payments.any((payment) => payment.isSuccessful);

  factory FeeModel.fromJson(Map<String, dynamic> json) {
    final amount = _feeInt(json['amount']);
    final paidAmount = _feeInt(json['paidAmount']);

    final remainingAmount = json['remainingAmount'] != null
        ? _feeInt(json['remainingAmount'])
        : (amount - paidAmount).clamp(0, amount).toInt();

    final rawInstallments = json['installments'] as List? ?? [];
    final rawPayments = json['payments'] as List? ?? [];

    final installments = rawInstallments.map((item) {
      return FeeInstallmentModel.fromJson(
        Map<String, dynamic>.from(item as Map),
      );
    }).toList();

    final payments = rawPayments.map((item) {
      return FeePaymentModel.fromJson(
        Map<String, dynamic>.from(item as Map),
      );
    }).toList();

    final dueDate = _feeDate(json['dueDate']);
    final now = DateTime.now();

    final calculatedDays = dueDate.difference(now).inDays;

    return FeeModel(
      id: json['id']?.toString() ?? '',
      title: json['title']?.toString() ?? 'Fee',
      amount: amount,
      paidAmount: paidAmount,
      remainingAmount: remainingAmount,
      status: json['status']?.toString() ?? 'PENDING',
      dueDate: dueDate,
      paidAt: DateTime.tryParse(json['paidAt']?.toString() ?? ''),
      daysUntilDue:
          (json['daysUntilDue'] as num?)?.toInt() ?? calculatedDays,
      isOverdue: json['isOverdue'] == true ||
          (remainingAmount > 0 && dueDate.isBefore(now)),
      installments: installments,
      payments: payments,
    );
  }
}

// ============================================================
// STUDENT FEE SUMMARY
// ============================================================

class StudentFeesSummary {
  final int totalFees;
  final int totalPaid;
  final int totalPending;
  final int totalOverdue;
  final int pendingCount;
  final int overdueCount;
  final int paidCount;
  final int partialCount;
  final int totalCount;

  const StudentFeesSummary({
    required this.totalFees,
    required this.totalPaid,
    required this.totalPending,
    required this.totalOverdue,
    required this.pendingCount,
    required this.overdueCount,
    required this.paidCount,
    required this.partialCount,
    required this.totalCount,
  });

  int get totalOutstanding => totalPending + totalOverdue;

  factory StudentFeesSummary.fromJson(Map<String, dynamic> json) {
    return StudentFeesSummary(
      totalFees: _feeInt(json['totalFees']),
      totalPaid: _feeInt(json['totalPaid']),
      totalPending: _feeInt(json['totalPending']),
      totalOverdue: _feeInt(json['totalOverdue']),
      pendingCount: _feeInt(json['pendingCount']),
      overdueCount: _feeInt(json['overdueCount']),
      paidCount: _feeInt(json['paidCount']),
      partialCount: _feeInt(json['partialCount']),
      totalCount: _feeInt(json['totalCount']),
    );
  }
}

// ============================================================
// SELECTED STUDENT
// ============================================================

final selectedFeeStudentIdProvider =
    StateProvider<String?>((ref) => null);

// ============================================================
// FEES PROVIDER
// ============================================================

final feesProvider = FutureProvider<Map<String, dynamic>>((ref) async {
  final user = ref.watch(authProvider).user;
  final selectedStudentId = user?.role == 'PARENT'
      ? ref.watch(selectedParentChildIdProvider)
      : ref.watch(selectedFeeStudentIdProvider);

  final response = await DioClient.instance.client.get(
    '/campus/fees',
    queryParameters: selectedStudentId != null
        ? {'studentId': selectedStudentId}
        : null,
  );

  if (response.data is! Map) {
    throw Exception('Invalid fees response from server');
  }

  final data = Map<String, dynamic>.from(response.data as Map);

  final summaryJson = _feeMap(data['summary']);
  final studentJson = _feeMap(data['student']);
  final institutionJson = _feeMap(data['institution']);

  final summary = StudentFeesSummary.fromJson(summaryJson);

  final rawFees = data['fees'] as List? ?? [];

  final fees = rawFees.map((item) {
    return FeeModel.fromJson(
      Map<String, dynamic>.from(item as Map),
    );
  }).toList();

  return {
    ...data,
    'fees': fees,
    'summary': summary,
    'student': studentJson,
    'institution': institutionJson,
    'totalFees': summary.totalFees,
    'totalPaid': summary.totalPaid,
    'totalPending': summary.totalPending,
    'totalOverdue': summary.totalOverdue,
  };
});

// ============================================================
// FEE RECEIPT PROVIDER
// ============================================================

final feeReceiptProvider =
    FutureProvider.family<FeeReceiptModel, FeeReceiptRequest>(
  (ref, request) async {
    final user = ref.watch(authProvider).user;
    final selectedStudentId = user?.role == 'PARENT'
        ? ref.watch(selectedParentChildIdProvider)
        : ref.watch(selectedFeeStudentIdProvider);

    final response = await DioClient.instance.client.get(
      '/campus/fees/${request.feeId}/payments/'
      '${request.paymentId}/receipt',
      queryParameters: selectedStudentId != null
          ? {'studentId': selectedStudentId}
          : null,
    );

    if (response.data is! Map) {
      throw Exception('Invalid fee receipt response from server');
    }

    return FeeReceiptModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  },
);

// ============================================================
// ATTENDANCE MODEL
// ============================================================

class AttendanceModel {
  final String id;
  final DateTime date;
  final String session;
  final String status;
  final String? gate;
  final DateTime? checkIn;
  final DateTime? checkOut;

  const AttendanceModel({
    required this.id,
    required this.date,
    this.session = 'MORNING',
    required this.status,
    this.gate,
    this.checkIn,
    this.checkOut,
  });

  factory AttendanceModel.fromJson(Map<String, dynamic> json) {
    return AttendanceModel(
      id: json['id']?.toString() ?? '',
      date: DateTime.tryParse(json['date']?.toString() ?? '') ??
          DateTime.now(),
      session: json['session']?.toString().toUpperCase() ?? 'MORNING',
      status: json['status']?.toString() ?? 'ABSENT',
      gate: json['gate']?.toString(),
      checkIn: DateTime.tryParse(json['checkIn']?.toString() ?? ''),
      checkOut: DateTime.tryParse(json['checkOut']?.toString() ?? ''),
    );
  }
}

class AttendanceData {
  final List<AttendanceModel> records;
  final int total;
  final int present;
  final int percent;

  const AttendanceData({
    required this.records,
    required this.total,
    required this.present,
    required this.percent,
  });
}

// ============================================================
// ATTENDANCE PROVIDER
// ============================================================

final attendanceProvider = FutureProvider<AttendanceData>((ref) async {
  final user = ref.watch(authProvider).user;
  final selectedStudentId = user?.role == 'PARENT'
      ? ref.watch(selectedParentChildIdProvider)
      : null;
  final response = await DioClient.instance.client.get(
    '/campus/attendance',
    queryParameters: selectedStudentId != null
        ? {'studentId': selectedStudentId}
        : null,
  );

  final data = Map<String, dynamic>.from(response.data as Map);
  final raw = data['records'] as List? ?? [];

  final records = raw.map((item) {
    return AttendanceModel.fromJson(
      Map<String, dynamic>.from(item as Map),
    );
  }).toList();

  return AttendanceData(
    records: records,
    total: (data['total'] as num?)?.toInt() ?? records.length,
    present: (data['present'] as num?)?.toInt() ?? 0,
    percent: (data['percent'] as num?)?.toInt() ?? 0,
  );
});

// ============================================================
// HOMEWORK MODEL
// ============================================================

class HomeworkModel {
  final String id;
  final String subject;
  final String title;
  final String description;
  final DateTime dueDate;
  final bool submitted;
  final String? teacherName;
  final String? className;
  final String? section;
  final String? submissionStatus;
  final String? answer;
  final DateTime? submittedAt;
  final double? marks;
  final String? feedback;
  final List<HomeworkAttachment> attachments;

  HomeworkModel({
    required this.id,
    required this.subject,
    required this.title,
    required this.description,
    required this.dueDate,
    required this.submitted,
    this.teacherName,
    this.className,
    this.section,
    this.submissionStatus,
    this.answer,
    this.submittedAt,
    this.marks,
    this.feedback,
    this.attachments = const [],
  });

  factory HomeworkModel.fromJson(Map<String, dynamic> json) {
    final rawAttachments = json['attachments'] as List? ?? [];

    return HomeworkModel(
      id: json['id']?.toString() ?? '',
      subject: json['subject']?.toString() ?? 'General',
      title: json['title']?.toString() ?? 'Untitled Homework',
      description: json['description']?.toString() ?? '',
      dueDate: DateTime.tryParse(
            json['dueDate']?.toString() ?? '',
          ) ??
          DateTime.now(),
      submitted: json['submitted'] == true,
      teacherName: json['teacherName']?.toString(),
      className: json['className']?.toString(),
      section: json['section']?.toString(),
      submissionStatus: json['submissionStatus']?.toString(),
      answer: json['answer']?.toString(),
      submittedAt: DateTime.tryParse(
        json['submittedAt']?.toString() ?? '',
      ),
      marks: (json['marks'] as num?)?.toDouble(),
      feedback: json['feedback']?.toString(),
      attachments: rawAttachments
          .map(
            (item) => HomeworkAttachment.fromJson(
              Map<String, dynamic>.from(item as Map),
            ),
          )
          .toList(),
    );
  }
}

// ============================================================
// HOMEWORK PROVIDER
// ============================================================

final homeworkProvider = FutureProvider<List<HomeworkModel>>((ref) async {
  final user = ref.watch(authProvider).user;

  final isParent = user?.role == 'PARENT';
  final selectedStudentId = isParent
      ? ref.watch(selectedParentChildIdProvider)
      : null;

  final endpoint = isParent
      ? '/campus/parent/homework'
      : '/campus/homework';

  final response = await DioClient.instance.client.get(
    endpoint,
    queryParameters: selectedStudentId != null
        ? {'studentId': selectedStudentId}
        : null,
  );

  final responseData = response.data;
  final List<dynamic> raw;

  if (responseData is List) {
    raw = responseData;
  } else if (responseData is Map) {
    final data = responseData['data'];

    if (data is List) {
      raw = data;
    } else {
      raw = [];
    }
  } else {
    raw = [];
  }

  return raw.map((item) {
    return HomeworkModel.fromJson(
      Map<String, dynamic>.from(item as Map),
    );
  }).toList();
});

// ============================================================
// SUBMIT STUDENT HOMEWORK
// ============================================================

Future<void> submitStudentHomework({
  required String assignmentId,
  String? answer,
  List<Map<String, dynamic>> attachments = const [],
}) async {
  await DioClient.instance.client.post(
    '/campus/homework/$assignmentId/submit',
    data: {
      'answer': answer,
      'attachments': attachments,
    },
  );
}

// ============================================================
// REPORT CARD SUBJECT
// ============================================================

class ReportCardSubject {
  final String subject;
  final double marksObtained;
  final double maxMarks;
  final double percentage;
  final String grade;
  final String? remarks;
  final bool? passed;

  const ReportCardSubject({
    required this.subject,
    required this.marksObtained,
    required this.maxMarks,
    required this.percentage,
    required this.grade,
    this.remarks,
    this.passed,
  });

  factory ReportCardSubject.fromJson(Map<String, dynamic> json) {
    final marks = (json['marksObtained'] as num?)?.toDouble() ?? 0;
    final max = (json['maxMarks'] as num?)?.toDouble() ?? 0;

    return ReportCardSubject(
      subject: json['subject']?.toString() ?? 'Subject',
      marksObtained: marks,
      maxMarks: max,
      percentage: (json['percentage'] as num?)?.toDouble() ??
          (max > 0 ? marks / max * 100 : 0),
      grade: json['grade']?.toString() ?? '-',
      remarks: json['remarks']?.toString(),
      passed: json['passed'] as bool?,
    );
  }
}

// ============================================================
// REPORT CARD EXAM
// ============================================================

class ReportCardExam {
  final String id;
  final String name;
  final String category;
  final List<ReportCardSubject> subjects;
  final double totalObtained;
  final double totalMax;
  final double percentage;
  final String grade;
  final String result;
  final bool? passed;
  final int subjectsPassed;
  final int subjectsFailed;

  const ReportCardExam({
    required this.id,
    required this.name,
    required this.category,
    required this.subjects,
    required this.totalObtained,
    required this.totalMax,
    required this.percentage,
    required this.grade,
    required this.result,
    this.passed,
    required this.subjectsPassed,
    required this.subjectsFailed,
  });

  factory ReportCardExam.fromJson(Map<String, dynamic> json) {
    final summary = Map<String, dynamic>.from(
      json['summary'] is Map ? json['summary'] as Map : {},
    );

    final rawSubjects = json['subjects'] as List? ?? [];

    final subjects = rawSubjects.map((item) {
      return ReportCardSubject.fromJson(
        Map<String, dynamic>.from(item as Map),
      );
    }).toList();

    final totalObtained =
        (summary['totalObtained'] as num?)?.toDouble() ??
            (summary['totalMarks'] as num?)?.toDouble() ??
            subjects.fold<double>(
              0,
              (total, subject) => total + subject.marksObtained,
            );

    final totalMax =
        (summary['totalMax'] as num?)?.toDouble() ??
            (summary['maxMarks'] as num?)?.toDouble() ??
            subjects.fold<double>(
              0,
              (total, subject) => total + subject.maxMarks,
            );

    final percentage =
        (summary['percentage'] as num?)?.toDouble() ??
            (totalMax > 0 ? totalObtained / totalMax * 100 : 0);

    return ReportCardExam(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Exam',
      category: json['category']?.toString() ?? '',
      subjects: subjects,
      totalObtained: totalObtained,
      totalMax: totalMax,
      percentage: percentage,
      grade: summary['grade']?.toString() ?? '-',
      result: summary['result']?.toString() ??
          (summary['passed'] == true ? 'PASS' : 'RESULT'),
      passed: summary['passed'] as bool?,
      subjectsPassed: (summary['subjectsPassed'] as num?)?.toInt() ??
          subjects.where((subject) => subject.passed == true).length,
      subjectsFailed: (summary['subjectsFailed'] as num?)?.toInt() ??
          subjects.where((subject) => subject.passed == false).length,
    );
  }
}

// ============================================================
// CAMPUS EXAM SUBJECT
// ============================================================

class CampusExamSubject {
  final String id;
  final String subjectName;
  final double maxMarks;
  final double passMarks;
  final double? marksObtained;
  final String? grade;
  final String? remarks;
  final bool? resultAvailable;

  const CampusExamSubject({
    required this.id,
    required this.subjectName,
    required this.maxMarks,
    required this.passMarks,
    this.marksObtained,
    this.grade,
    this.remarks,
    this.resultAvailable,
  });

  factory CampusExamSubject.fromJson(Map<String, dynamic> json) {
    return CampusExamSubject(
      id: json['id']?.toString() ?? '',
      subjectName: json['subjectName']?.toString() ?? 'Subject',
      maxMarks: (json['maxMarks'] as num?)?.toDouble() ?? 0,
      passMarks: (json['passMarks'] as num?)?.toDouble() ?? 0,
      marksObtained: (json['marksObtained'] as num?)?.toDouble(),
      grade: json['grade']?.toString(),
      remarks: json['remarks']?.toString(),
      resultAvailable: json['resultAvailable'] as bool?,
    );
  }
}

// ============================================================
// CAMPUS EXAM MODEL
// ============================================================

class CampusExamModel {
  final String id;
  final String name;
  final String category;
  final String academicYear;
  final DateTime startDate;
  final DateTime endDate;
  final bool published;
  final List<CampusExamSubject> subjects;

  const CampusExamModel({
    required this.id,
    required this.name,
    required this.category,
    required this.academicYear,
    required this.startDate,
    required this.endDate,
    required this.published,
    required this.subjects,
  });

  bool get resultAvailable => published;

  factory CampusExamModel.fromJson(Map<String, dynamic> json) {
    final rawSubjects = json['subjects'] as List? ?? [];

    return CampusExamModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? 'Examination',
      category: json['category']?.toString() ?? '',
      academicYear: json['academicYear']?.toString() ?? '',
      startDate: DateTime.tryParse(
            json['startDate']?.toString() ?? '',
          ) ??
          DateTime.now(),
      endDate: DateTime.tryParse(
            json['endDate']?.toString() ?? '',
          ) ??
          DateTime.now(),
      published: json['published'] == true,
      subjects: rawSubjects.map((item) {
        return CampusExamSubject.fromJson(
          Map<String, dynamic>.from(item as Map),
        );
      }).toList(),
    );
  }
}

// ============================================================
// STUDENT EXAMS
// ============================================================

final studentExamsProvider =
    FutureProvider<List<CampusExamModel>>((ref) async {
  final user = ref.watch(authProvider).user;

  if (user?.role != 'STUDENT') {
    throw Exception('Student access only');
  }

  final response = await DioClient.instance.client.get(
    '/campus/student/exams',
  );

  final data = response.data;
  final List<dynamic> raw;

  if (data is List) {
    raw = data;
  } else if (data is Map && data['data'] is List) {
    raw = data['data'] as List;
  } else {
    raw = [];
  }

  return raw.map((item) {
    return CampusExamModel.fromJson(
      Map<String, dynamic>.from(item as Map),
    );
  }).toList();
});

// ============================================================
// STUDENT EXAM DETAIL
// ============================================================

final studentExamDetailProvider =
    FutureProvider.family<CampusExamModel, String>(
  (ref, examId) async {
    final user = ref.watch(authProvider).user;

    if (user?.role != 'STUDENT') {
      throw Exception('Student access only');
    }

    final response = await DioClient.instance.client.get(
      '/campus/student/exams/$examId',
    );

    if (response.data is! Map) {
      throw Exception('Invalid exam detail response');
    }

    return CampusExamModel.fromJson(
      Map<String, dynamic>.from(response.data as Map),
    );
  },
);

// ============================================================
// REPORT CARD MODEL
// ============================================================

class ReportCardModel {
  final Map<String, dynamic> institution;
  final Map<String, dynamic> student;
  final Map<String, dynamic> attendance;
  final List<ReportCardExam> exams;
  final DateTime? generatedAt;

  const ReportCardModel({
    required this.institution,
    required this.student,
    required this.attendance,
    required this.exams,
    this.generatedAt,
  });

  factory ReportCardModel.fromJson(Map<String, dynamic> json) {
    final rawExams = json['exams'] as List? ?? [];

    return ReportCardModel(
      institution: Map<String, dynamic>.from(
        json['institution'] is Map ? json['institution'] as Map : {},
      ),
      student: Map<String, dynamic>.from(
        json['student'] is Map ? json['student'] as Map : {},
      ),
      attendance: Map<String, dynamic>.from(
        json['attendance'] is Map ? json['attendance'] as Map : {},
      ),
      exams: rawExams.map((item) {
        return ReportCardExam.fromJson(
          Map<String, dynamic>.from(item as Map),
        );
      }).toList(),
      generatedAt: DateTime.tryParse(
        json['generatedAt']?.toString() ?? '',
      ),
    );
  }
}

// ============================================================
// REPORT CARD PROVIDER
// ============================================================

final reportCardProvider = FutureProvider<ReportCardModel>((ref) async {
  final user = ref.watch(authProvider).user;

  final isParent = user?.role == 'PARENT';
  final selectedStudentId = isParent
      ? ref.watch(selectedParentChildIdProvider)
      : null;

  final endpoint = isParent
      ? '/campus/parent/report-card'
      : '/campus/report-card';

  final response = await DioClient.instance.client.get(
    endpoint,
    queryParameters: selectedStudentId != null
        ? {'studentId': selectedStudentId}
        : null,
  );

  final responseData = response.data;

  if (responseData is! Map) {
    throw Exception('Invalid report card response from server');
  }

  return ReportCardModel.fromJson(
    Map<String, dynamic>.from(responseData),
  );
});
