/// Models for the Exam Management module.
///
/// An `Exam` is a semester-level exam EVENT (e.g. "Mid-Semester Exam") that
/// groups one or more subject `ExamPaper`s. Marks belong to a paper (per
/// subject, per student).

class Exam {
  final String id;
  final String collegeId;
  final String courseOfferingId;
  final String semesterId;
  final String? courseName;
  final String? semesterName;
  final String name;
  final String type;
  final String status;
  final String resultStatus;
  final String? publishedAt;
  final int papersCount;
  final List<ExamPaper> papers;

  const Exam({
    required this.id,
    required this.collegeId,
    required this.courseOfferingId,
    required this.semesterId,
    this.courseName,
    this.semesterName,
    required this.name,
    required this.type,
    required this.status,
    required this.resultStatus,
    this.publishedAt,
    this.papersCount = 0,
    this.papers = const [],
  });

  bool get isPublished => status == 'PUBLISHED';
  bool get isClosed => status == 'CLOSED';
  bool get resultsPublished => resultStatus == 'PUBLISHED';

  factory Exam.fromJson(Map<String, dynamic> j) => Exam(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        courseOfferingId: j['courseOfferingId']?.toString() ?? '',
        semesterId: j['semesterId']?.toString() ?? '',
        courseName: j['courseName']?.toString(),
        semesterName: j['semesterName']?.toString(),
        name: j['name']?.toString() ?? '',
        type: j['type']?.toString() ?? 'INTERNAL',
        status: j['status']?.toString() ?? 'DRAFT',
        resultStatus: j['resultStatus']?.toString() ?? 'NOT_STARTED',
        publishedAt: j['publishedAt']?.toString(),
        papersCount: (j['papersCount'] as num?)?.toInt() ?? 0,
        papers: (j['papers'] as List?)
                ?.map((e) => ExamPaper.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
      );
}

class ExamPaper {
  final String id;
  final String examId;
  final String? subjectId;
  final String? subjectName;
  final String? subjectCode;
  final String examDate;
  final String startTime;
  final int durationMins;
  final int totalMarks;
  final int passingMarks;
  final int internalMaxMarks;
  final int practicalMaxMarks;
  final int externalMaxMarks;
  final String? room;
  final int marksCount;
  final List<ExamMark> marks;
  final bool editable;

  const ExamPaper({
    required this.id,
    required this.examId,
    this.subjectId,
    this.subjectName,
    this.subjectCode,
    required this.examDate,
    required this.startTime,
    required this.durationMins,
    required this.totalMarks,
    required this.passingMarks,
    this.internalMaxMarks = 0,
    this.practicalMaxMarks = 0,
    this.externalMaxMarks = 0,
    this.room,
    this.marksCount = 0,
    this.marks = const [],
    this.editable = true,
  });

  factory ExamPaper.fromJson(Map<String, dynamic> j) => ExamPaper(
        id: j['id']?.toString() ?? '',
        examId: j['examId']?.toString() ?? '',
        subjectId: j['subjectId']?.toString(),
        subjectName: j['subjectName']?.toString(),
        subjectCode: j['subjectCode']?.toString(),
        examDate: j['examDate']?.toString() ?? '',
        startTime: j['startTime']?.toString() ?? '09:00',
        durationMins: (j['durationMins'] as num?)?.toInt() ?? 0,
        totalMarks: (j['totalMarks'] as num?)?.toInt() ?? 0,
        passingMarks: (j['passingMarks'] as num?)?.toInt() ?? 0,
        internalMaxMarks: (j['internalMaxMarks'] as num?)?.toInt() ?? 0,
        practicalMaxMarks: (j['practicalMaxMarks'] as num?)?.toInt() ?? 0,
        externalMaxMarks: (j['externalMaxMarks'] as num?)?.toInt() ?? 0,
        room: j['room']?.toString(),
        marksCount: (j['marksCount'] as num?)?.toInt() ?? 0,
        marks: (j['marks'] as List?)
                ?.map((e) => ExamMark.fromJson(e as Map<String, dynamic>))
                .toList() ??
            const [],
        editable: j['editable'] == null ? true : j['editable'] == true,
      );

  bool get hasComponents => internalMaxMarks > 0 || practicalMaxMarks > 0;
}

class ExamMark {
  final String id;
  final String studentId;
  final String? studentName;
  final int marksObtained;
  final int? internalMarks;
  final int? practicalMarks;
  final String? grade;
  final bool passed;

  const ExamMark({
    required this.id,
    required this.studentId,
    this.studentName,
    required this.marksObtained,
    this.internalMarks,
    this.practicalMarks,
    this.grade,
    required this.passed,
  });

  factory ExamMark.fromJson(Map<String, dynamic> j) => ExamMark(
        id: j['id']?.toString() ?? '',
        studentId: j['studentId']?.toString() ?? '',
        studentName: j['studentName']?.toString(),
        marksObtained: (j['marksObtained'] as num?)?.toInt() ?? 0,
        internalMarks: (j['internalMarks'] as num?)?.toInt(),
        practicalMarks: (j['practicalMarks'] as num?)?.toInt(),
        grade: j['grade']?.toString(),
        passed: j['passed'] == true,
      );
}

class RosterEntry {
  final String studentId;
  final String name;
  final String? rollNumber;
  final String? code;

  const RosterEntry({
    required this.studentId,
    required this.name,
    this.rollNumber,
    this.code,
  });

  factory RosterEntry.fromJson(Map<String, dynamic> j) => RosterEntry(
        studentId: j['studentId']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        rollNumber: j['rollNumber']?.toString(),
        code: j['code']?.toString(),
      );
}

class ExamResultRow {
  final Exam exam;
  final int appeared;
  final int passed;
  final int failed;
  final int passPercent;
  final int average;

  const ExamResultRow({
    required this.exam,
    required this.appeared,
    required this.passed,
    required this.failed,
    required this.passPercent,
    required this.average,
  });

  factory ExamResultRow.fromJson(Map<String, dynamic> j) {
    const stats = <String, dynamic>{};
    final raw = j['stats'];
    if (raw is Map) {
      raw.forEach((k, v) => stats[k.toString()] = v);
    }
    return ExamResultRow(
      exam: Exam.fromJson(j),
      appeared: (stats['appeared'] as num?)?.toInt() ?? 0,
      passed: (stats['passed'] as num?)?.toInt() ?? 0,
      failed: (stats['failed'] as num?)?.toInt() ?? 0,
      passPercent: (stats['passPercent'] as num?)?.toInt() ?? 0,
      average: (stats['average'] as num?)?.toInt() ?? 0,
    );
  }
}

class GradeScale {
  final String id;
  final String name;
  final int minMarks;
  final int maxMarks;
  final String grade;
  final double points;

  const GradeScale({
    required this.id,
    required this.name,
    required this.minMarks,
    required this.maxMarks,
    required this.grade,
    required this.points,
  });

  factory GradeScale.fromJson(Map<String, dynamic> j) => GradeScale(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        minMarks: (j['minMarks'] as num?)?.toInt() ?? 0,
        maxMarks: (j['maxMarks'] as num?)?.toInt() ?? 0,
        grade: j['grade']?.toString() ?? '',
        points: (j['points'] as num?)?.toDouble() ?? 0,
      );
}

/// Student self-service exam (one per subject paper, from /me/exams).
class StudentExam {
  final String id;
  final String examId;
  final String name;
  final String type;
  final String? subjectName;
  final String? subjectCode;
  final String examDate;
  final String startTime;
  final String endTime;
  final int durationMins;
  final String session;
  final int totalMarks;
  final String? room;
  final String status;
  final String resultStatus;
  final String? academicYear;
  final int? semester;

  const StudentExam({
    required this.id,
    required this.examId,
    required this.name,
    required this.type,
    this.subjectName,
    this.subjectCode,
    required this.examDate,
    required this.startTime,
    this.endTime = '',
    required this.durationMins,
    this.session = '',
    required this.totalMarks,
    this.room,
    required this.status,
    required this.resultStatus,
    this.academicYear,
    this.semester,
  });

  factory StudentExam.fromJson(Map<String, dynamic> j) => StudentExam(
        id: j['id']?.toString() ?? '',
        examId: j['examId']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        type: j['type']?.toString() ?? '',
        subjectName: j['subjectName']?.toString(),
        subjectCode: j['subjectCode']?.toString(),
        examDate: j['examDate']?.toString() ?? '',
        startTime: j['startTime']?.toString() ?? '',
        endTime: j['endTime']?.toString() ?? '',
        durationMins: (j['durationMins'] as num?)?.toInt() ?? 0,
        session: j['session']?.toString() ?? '',
        totalMarks: (j['totalMarks'] as num?)?.toInt() ?? 0,
        room: j['room']?.toString(),
        status: j['status']?.toString() ?? '',
        resultStatus: j['resultStatus']?.toString() ?? '',
        academicYear: j['academicYear']?.toString(),
        semester: (j['semester'] as num?)?.toInt(),
      );
}

/// Student self-service result (from /me/results).
class StudentResult {
  final String id;
  final String examId;
  final String examName;
  final String type;
  final String? subjectName;
  final String? subjectCode;
  final String examDate;
  final int? internalMarks;
  final int? practicalMarks;
  final int externalMarks;
  final int marksObtained;
  final int totalMarks;
  final int passingMarks;
  final String? grade;
  final bool passed;

  const StudentResult({
    required this.id,
    required this.examId,
    required this.examName,
    required this.type,
    this.subjectName,
    this.subjectCode,
    required this.examDate,
    this.internalMarks,
    this.practicalMarks,
    this.externalMarks = 0,
    required this.marksObtained,
    required this.totalMarks,
    required this.passingMarks,
    this.grade,
    required this.passed,
  });

  factory StudentResult.fromJson(Map<String, dynamic> j) => StudentResult(
        id: j['id']?.toString() ?? '',
        examId: j['examId']?.toString() ?? '',
        examName: j['examName']?.toString() ?? '',
        type: j['type']?.toString() ?? '',
        subjectName: j['subjectName']?.toString(),
        subjectCode: j['subjectCode']?.toString(),
        examDate: j['examDate']?.toString() ?? '',
        internalMarks: (j['internalMarks'] as num?)?.toInt(),
        practicalMarks: (j['practicalMarks'] as num?)?.toInt(),
        externalMarks: (j['externalMarks'] as num?)?.toInt() ?? 0,
        marksObtained: (j['marksObtained'] as num?)?.toInt() ?? 0,
        totalMarks: (j['totalMarks'] as num?)?.toInt() ?? 0,
        passingMarks: (j['passingMarks'] as num?)?.toInt() ?? 0,
        grade: j['grade']?.toString(),
        passed: j['passed'] == true,
      );
}