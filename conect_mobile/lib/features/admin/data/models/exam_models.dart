
class ExamModel {
  final String id;
  final String name;
  final String category;
  final String classRoomId;
  final String classLabel;
  final DateTime startDate;
  final DateTime endDate;
  final int maxMarks;
  final int passMarks;
  final bool published;

  ExamModel({
    required this.id,
    required this.name,
    required this.category,
    required this.classRoomId,
    required this.classLabel,
    required this.startDate,
    required this.endDate,
    required this.maxMarks,
    required this.passMarks,
    required this.published,
  });

  factory ExamModel.fromJson(Map<String, dynamic> j) => ExamModel(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        category: j['category']?.toString() ?? 'MID_TERM',
        classRoomId: j['classRoomId']?.toString() ?? '',
        classLabel: j['classLabel']?.toString() ?? '',
        startDate: DateTime.tryParse(j['startDate']?.toString() ?? '') ??
            DateTime.now(),
        endDate: DateTime.tryParse(j['endDate']?.toString() ?? '') ??
            DateTime.now(),
        maxMarks: (j['maxMarks'] as num?)?.toInt() ?? 100,
        passMarks: (j['passMarks'] as num?)?.toInt() ?? 33,
        published: j['published'] == true,
      );
}

class ExamDetailModel {
  final String id;
  final String name;
  final String category;
  final String classRoomId;
  final String classLabel;
  final DateTime startDate;
  final DateTime endDate;
  final int maxMarks;
  final int passMarks;
  final bool published;
  final String workflowStatus;
  final List<String> subjects;
  final List<ExamSubjectWorkflowModel> subjectDetails;
  final List<ExamStudentMarks> students;

  ExamDetailModel({
    required this.id,
    required this.name,
    required this.category,
    required this.classRoomId,
    required this.classLabel,
    required this.startDate,
    required this.endDate,
    required this.maxMarks,
    required this.passMarks,
    required this.published,
    required this.workflowStatus,
    required this.subjects,
    required this.subjectDetails,
    required this.students,
  });

  factory ExamDetailModel.fromJson(Map<String, dynamic> j) {
    final rawSubjects = (j['subjects'] as List?) ?? [];

    final subjectDetails = rawSubjects
        .whereType<Map>()
        .map(
          (e) => ExamSubjectWorkflowModel.fromJson(
            Map<String, dynamic>.from(e),
          ),
        )
        .toList();

    final subjectNames = (j['subjectNames'] as List?) ??
        rawSubjects.map((e) {
          if (e is Map) {
            return e['subjectName']?.toString() ?? '';
          }
          return e.toString();
        }).toList();

    return ExamDetailModel(
      id: j['id']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      category: j['category']?.toString() ?? 'MID_TERM',
      classRoomId: j['classRoomId']?.toString() ?? '',
      classLabel: j['classLabel']?.toString() ?? '',
      startDate: DateTime.tryParse(j['startDate']?.toString() ?? '') ??
          DateTime.now(),
      endDate: DateTime.tryParse(j['endDate']?.toString() ?? '') ??
          DateTime.now(),
      maxMarks: (j['maxMarks'] as num?)?.toInt() ?? 100,
      passMarks: (j['passMarks'] as num?)?.toInt() ?? 33,
      published: j['published'] == true,
      workflowStatus: j['workflowStatus']?.toString() ?? 'DRAFT',
      subjects: subjectNames.map((e) => e.toString()).toList(),
      subjectDetails: subjectDetails,
      students: ((j['students'] as List?) ?? [])
          .whereType<Map>()
          .map(
            (e) => ExamStudentMarks.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
    );
  }

  // Total students in this class.
  int get totalStudents => students.length;

  // Check whether every student has marks for every subject.
  bool get allMarksCompleted {
    if (students.isEmpty || subjectDetails.isEmpty) {
      return false;
    }

    return students.every((student) {
      return subjectDetails.every((subject) {
        final mark = student.marks[subject.subjectName];

        final absent = student.absentSubjects.contains(subject.subjectName);
        return absent ||
            (mark != null && mark >= 0 && mark <= subject.maxMarks);
      });
    });
  }

  // Calculate an individual student's result.
  // PASS only when every subject meets its pass mark.
  String studentResult(ExamStudentMarks student) {
    if (subjectDetails.isEmpty) {
      return 'PENDING';
    }

    for (final subject in subjectDetails) {
      if (student.absentSubjects.contains(subject.subjectName)) {
        return 'ABSENT';
      }
      final mark = student.marks[subject.subjectName];

      if (mark == null ||
          mark < 0 ||
          mark > subject.maxMarks) {
        return 'PENDING';
      }

      if (mark < subject.passMarks) {
        return 'FAIL';
      }
    }

    return 'PASS';
  }

  int get passedStudents {
    return students
        .where((student) => studentResult(student) == 'PASS')
        .length;
  }

  int get failedStudents {
    return students
        .where((student) => studentResult(student) == 'FAIL')
        .length;
  }

  int get pendingStudents {
    return students
        .where((student) => studentResult(student) == 'PENDING')
        .length;
  }

  // Class pass percentage.
  double get passPercentage {
    if (totalStudents == 0) {
      return 0;
    }

    return (passedStudents / totalStudents) * 100;
  }

  // Class fail percentage.
  double get failPercentage {
    if (totalStudents == 0) {
      return 0;
    }

    return (failedStudents / totalStudents) * 100;
  }

  // Allow publishing only after all marks are completed.
  bool get canPublishClass {
    return allMarksCompleted && !published;
  }

  // Check individual subject completion.
  bool isSubjectCompleted(String subjectName) {
    if (students.isEmpty) return false;

    return students.every((student) {
      final subject = subjectDetails.where(
        (item) => item.subjectName == subjectName,
      );

      if (subject.isEmpty) return false;

      final mark = student.marks[subjectName];
      if (student.absentSubjects.contains(subjectName)) return true;

      return mark != null &&
          mark >= 0 &&
          mark <= subject.first.maxMarks;
    });
  }
}

class ExamSubjectWorkflowModel {
  final String id;
  final String subjectName;
  final int maxMarks;
  final int passMarks;
  final DateTime? examDate;
  final String? startTime;
  final String? endTime;
  final String? teacherId;
  final String? teacherName;
  final String? teacherEmail;
  final String status;
  final DateTime? submittedAt;
  final String? verifiedBy;
  final String? verifierName;
  final DateTime? verifiedAt;

  ExamSubjectWorkflowModel({
    required this.id,
    required this.subjectName,
    required this.maxMarks,
    required this.passMarks,
    this.examDate,
    this.startTime,
    this.endTime,
    this.teacherId,
    this.teacherName,
    this.teacherEmail,
    required this.status,
    this.submittedAt,
    this.verifiedBy,
    this.verifierName,
    this.verifiedAt,
  });

  factory ExamSubjectWorkflowModel.fromJson(
    Map<String, dynamic> j,
  ) {
    final teacher = j['teacher'] as Map?;
    final verifier = j['verifier'] as Map?;

    return ExamSubjectWorkflowModel(
      id: j['id']?.toString() ?? '',
      subjectName: j['subjectName']?.toString() ?? '',
      maxMarks: (j['maxMarks'] as num?)?.toInt() ?? 100,
      passMarks: (j['passMarks'] as num?)?.toInt() ?? 33,
      examDate: DateTime.tryParse(j['examDate']?.toString() ?? ''),
      startTime: j['startTime']?.toString(),
      endTime: j['endTime']?.toString(),
      teacherId: j['teacherId']?.toString(),
      teacherName: teacher?['name']?.toString(),
      teacherEmail: teacher?['email']?.toString(),
      status: j['status']?.toString() ?? 'DRAFT',
      submittedAt: DateTime.tryParse(
        j['submittedAt']?.toString() ?? '',
      ),
      verifiedBy: j['verifiedBy']?.toString(),
      verifierName: verifier?['name']?.toString(),
      verifiedAt: DateTime.tryParse(
        j['verifiedAt']?.toString() ?? '',
      ),
    );
  }
}

class ExamStudentMarks {
  final String studentProfileId;
  final String name;
  final String? rollNo;
  final String? admissionNo;
  final String? section;
  final Map<String, double> marks;
  final List<String> absentSubjects;

  ExamStudentMarks({
    required this.studentProfileId,
    required this.name,
    this.rollNo,
    this.admissionNo,
    this.section,
    required this.marks,
    this.absentSubjects = const [],
  });

  factory ExamStudentMarks.fromJson(Map<String, dynamic> j) {
    final marksRaw = j['marks'] is Map ? j['marks'] as Map : {};

    final marks = <String, double>{};

    for (final entry in marksRaw.entries) {
      final value = entry.value;

      if (value is num) {
        marks[entry.key.toString()] = value.toDouble();
      }
    }

    return ExamStudentMarks(
      studentProfileId: j['studentProfileId']?.toString() ?? '',
      name: j['name']?.toString() ?? '',
      rollNo: _optionalText(j['rollNo']),
      admissionNo: _optionalText(j['admissionNo']),
      section: _optionalText(j['section']),
      marks: marks,
      absentSubjects: (j['absentSubjects'] as List? ?? const [])
          .map((value) => value.toString())
          .toList(),
    );
  }
}

class ExamAnalyticsModel {
  final String examName;
  final String classLabel;
  final int totalStudents;
  final int averagePercent;
  final int passPercent;
  final Map<String, int> gradeDistribution;
  final List<SubjectAverage> subjectAverages;

  ExamAnalyticsModel({
    required this.examName,
    required this.classLabel,
    required this.totalStudents,
    required this.averagePercent,
    required this.passPercent,
    required this.gradeDistribution,
    required this.subjectAverages,
  });

  factory ExamAnalyticsModel.fromJson(Map<String, dynamic> j) {
    final exam = j['exam'] as Map? ?? {};
    final gradesRaw = j['gradeDistribution'] as Map? ?? {};

    final grades = <String, int>{};

    for (final entry in gradesRaw.entries) {
      if (entry.value is num) {
        grades[entry.key.toString()] =
            (entry.value as num).toInt();
      }
    }

    return ExamAnalyticsModel(
      examName: exam['name']?.toString() ?? '',
      classLabel: exam['classLabel']?.toString() ?? '',
      totalStudents: (j['totalStudents'] as num?)?.toInt() ?? 0,
      averagePercent: (j['averagePercent'] as num?)?.toInt() ?? 0,
      passPercent: (j['passPercent'] as num?)?.toInt() ?? 0,
      gradeDistribution: grades,
      subjectAverages: ((j['subjectAverages'] as List?) ?? [])
          .whereType<Map>()
          .map(
            (e) => SubjectAverage.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
    );
  }
}

class SubjectAverage {
  final String subject;
  final int averagePercent;

  SubjectAverage({
    required this.subject,
    required this.averagePercent,
  });

  factory SubjectAverage.fromJson(Map<String, dynamic> j) {
    return SubjectAverage(
      subject: j['subject']?.toString() ?? '',
      averagePercent:
          (j['averagePercent'] as num?)?.toInt() ?? 0,
    );
  }
}

class ReportCardModel {
  final String examName;
  final String examCategory;
  final String classLabel;
  final DateTime startDate;
  final DateTime endDate;
  final int passMarks;
  final String studentName;
  final String? admissionNo;
  final String? rollNo;
  final List<ReportSubject> subjects;
  final double totalObtained;
  final double totalMax;
  final int percent;
  final String grade;
  final String result;

  ReportCardModel({
    required this.examName,
    required this.examCategory,
    required this.classLabel,
    required this.startDate,
    required this.endDate,
    required this.passMarks,
    required this.studentName,
    this.admissionNo,
    this.rollNo,
    required this.subjects,
    required this.totalObtained,
    required this.totalMax,
    required this.percent,
    required this.grade,
    required this.result,
  });

  factory ReportCardModel.fromJson(Map<String, dynamic> j) {
    final exam = j['exam'] as Map? ?? {};
    final student = j['student'] as Map? ?? {};

    return ReportCardModel(
      examName: exam['name']?.toString() ?? '',
      examCategory: exam['category']?.toString() ?? '',
      classLabel: exam['classLabel']?.toString() ?? '',
      startDate: DateTime.tryParse(
            exam['startDate']?.toString() ?? '',
          ) ??
          DateTime.now(),
      endDate: DateTime.tryParse(
            exam['endDate']?.toString() ?? '',
          ) ??
          DateTime.now(),
      passMarks: (exam['passMarks'] as num?)?.toInt() ?? 33,
      studentName: student['name']?.toString() ?? '',
      admissionNo: _optionalText(student['admissionNo']),
      rollNo: _optionalText(student['rollNo']),
      subjects: ((j['subjects'] as List?) ?? [])
          .whereType<Map>()
          .map(
            (e) => ReportSubject.fromJson(
              Map<String, dynamic>.from(e),
            ),
          )
          .toList(),
      totalObtained:
          (j['totalObtained'] as num?)?.toDouble() ?? 0,
      totalMax: (j['totalMax'] as num?)?.toDouble() ?? 0,
      percent: (j['percent'] as num?)?.toInt() ?? 0,
      grade: j['grade']?.toString() ?? '-',
      result: j['result']?.toString() ?? '-',
    );
  }
}

class ReportSubject {
  final String subject;
  final double marksObtained;
  final double maxMarks;
  final String? grade;
  final int percent;

  ReportSubject({
    required this.subject,
    required this.marksObtained,
    required this.maxMarks,
    this.grade,
    required this.percent,
  });

  factory ReportSubject.fromJson(Map<String, dynamic> j) {
    return ReportSubject(
      subject: j['subject']?.toString() ?? '',
      marksObtained:
          (j['marksObtained'] as num?)?.toDouble() ?? 0,
      maxMarks: (j['maxMarks'] as num?)?.toDouble() ?? 0,
      grade: j['grade']?.toString(),
      percent: (j['percent'] as num?)?.toInt() ?? 0,
    );
  }
}

String? _optionalText(dynamic value) {
  final text = value?.toString().trim();

  return text == null || text.isEmpty ? null : text;
}
