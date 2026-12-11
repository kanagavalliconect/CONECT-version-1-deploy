class FeeHead {
  final String id;
  final String name;
  final String code;
  final bool recurring;
  final bool isActive;

  const FeeHead({
    required this.id,
    required this.name,
    required this.code,
    this.recurring = true,
    this.isActive = true,
  });

  factory FeeHead.fromJson(Map<String, dynamic> j) => FeeHead(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        code: j['code']?.toString() ?? '',
        recurring: j['recurring'] as bool? ?? true,
        isActive: j['isActive'] as bool? ?? true,
      );
}

class Scholarship {
  final String id;
  final String name;
  final String type;
  final double amount;
  final bool isActive;

  const Scholarship({
    required this.id,
    required this.name,
    required this.type,
    required this.amount,
    this.isActive = true,
  });

  factory Scholarship.fromJson(Map<String, dynamic> j) => Scholarship(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        type: j['type']?.toString() ?? 'MERIT',
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        isActive: j['isActive'] as bool? ?? true,
      );
}

class FeeInstallment {
  final String id;
  final double amount;
  final DateTime dueDate;
  final String status;

  const FeeInstallment({
    required this.id,
    required this.amount,
    required this.dueDate,
    required this.status,
  });

  factory FeeInstallment.fromJson(Map<String, dynamic> j) => FeeInstallment(
        id: j['id']?.toString() ?? '',
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        dueDate: DateTime.tryParse(j['dueDate']?.toString() ?? '') ??
            DateTime.now(),
        status: j['status']?.toString() ?? 'PENDING',
      );
}

class FeeRefund {
  final String id;
  final double amount;
  final String? reason;
  final String status;

  const FeeRefund({
    required this.id,
    required this.amount,
    this.reason,
    required this.status,
  });

  factory FeeRefund.fromJson(Map<String, dynamic> j) => FeeRefund(
        id: j['id']?.toString() ?? '',
        amount: (j['amount'] as num?)?.toDouble() ?? 0,
        reason: j['reason']?.toString(),
        status: j['status']?.toString() ?? 'PENDING',
      );
}

class ResultSummary {
  final String academicYear;
  final int semester;
  final double? sgpa;
  final double? cgpa;

  const ResultSummary({
    required this.academicYear,
    required this.semester,
    this.sgpa,
    this.cgpa,
  });

  factory ResultSummary.fromJson(Map<String, dynamic> j) => ResultSummary(
        academicYear: j['academicYear']?.toString() ?? '',
        semester: (j['semester'] as num?)?.toInt() ?? 0,
        sgpa: (j['sgpa'] as num?)?.toDouble(),
        cgpa: (j['cgpa'] as num?)?.toDouble(),
      );
}

class Transcript {
  final String name;
  final String studentCode;
  final String course;
  final List<ResultSummary> results;
  final double? cgpa;

  const Transcript({
    required this.name,
    required this.studentCode,
    required this.course,
    required this.results,
    this.cgpa,
  });

  factory Transcript.fromJson(Map<String, dynamic> j) {
    final s = (j['student'] as Map?) ?? {};
    final raw = (j['results'] as List?) ?? [];
    return Transcript(
      name: s['name']?.toString() ?? '',
      studentCode: s['studentId']?.toString() ?? '',
      course: s['course']?.toString() ?? '',
      results: raw
          .map((e) => ResultSummary.fromJson(e as Map<String, dynamic>))
          .toList(),
      cgpa: (j['cgpa'] as num?)?.toDouble(),
    );
  }
}

class ClinicalRotation {
  final String id;
  final String studentId;
  final String department;
  final String? hospital;
  final DateTime startDate;
  final DateTime endDate;
  final String status;

  const ClinicalRotation({
    required this.id,
    required this.studentId,
    required this.department,
    this.hospital,
    required this.startDate,
    required this.endDate,
    required this.status,
  });

  factory ClinicalRotation.fromJson(Map<String, dynamic> j) =>
      ClinicalRotation(
        id: j['id']?.toString() ?? '',
        studentId: j['studentId']?.toString() ?? '',
        department: j['department']?.toString() ?? '',
        hospital: j['hospital']?.toString(),
        startDate:
            DateTime.tryParse(j['startDate']?.toString() ?? '') ?? DateTime.now(),
        endDate:
            DateTime.tryParse(j['endDate']?.toString() ?? '') ?? DateTime.now(),
        status: j['status']?.toString() ?? 'ACTIVE',
      );
}

class LogbookEntry {
  final String id;
  final DateTime date;
  final String procedure;
  final String? notes;

  const LogbookEntry({
    required this.id,
    required this.date,
    required this.procedure,
    this.notes,
  });

  factory LogbookEntry.fromJson(Map<String, dynamic> j) => LogbookEntry(
        id: j['id']?.toString() ?? '',
        date: DateTime.tryParse(j['date']?.toString() ?? '') ?? DateTime.now(),
        procedure: j['procedure']?.toString() ?? '',
        notes: j['notes']?.toString(),
      );
}

class ClinicalAssessment {
  final String id;
  final String? rotationId;
  final double score;
  final double maxScore;
  final String? grade;

  const ClinicalAssessment({
    required this.id,
    this.rotationId,
    required this.score,
    required this.maxScore,
    this.grade,
  });

  factory ClinicalAssessment.fromJson(Map<String, dynamic> j) =>
      ClinicalAssessment(
        id: j['id']?.toString() ?? '',
        rotationId: j['rotationId']?.toString(),
        score: (j['score'] as num?)?.toDouble() ?? 0,
        maxScore: (j['maxScore'] as num?)?.toDouble() ?? 0,
        grade: j['grade']?.toString(),
      );
}