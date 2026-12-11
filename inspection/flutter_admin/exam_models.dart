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
        id: j['id'].toString(),
        name: j['name'].toString(),
        category: j['category']?.toString() ?? 'MID_TERM',
        classRoomId: j['classRoomId']?.toString() ?? '',
        classLabel: j['classLabel']?.toString() ?? '',
        startDate: DateTime.parse(j['startDate'].toString()),
        endDate: DateTime.parse(j['endDate'].toString()),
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
  final List<String> subjects;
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
    required this.subjects,
    required this.students,
  });

  factory ExamDetailModel.fromJson(Map<String, dynamic> j) {
    return ExamDetailModel(
      id: j['id'].toString(),
      name: j['name'].toString(),
      category: j['category']?.toString() ?? 'MID_TERM',
      classRoomId: j['classRoomId']?.toString() ?? '',
      classLabel: j['classLabel']?.toString() ?? '',
      startDate: DateTime.parse(j['startDate'].toString()),
      endDate: DateTime.parse(j['endDate'].toString()),
      maxMarks: (j['maxMarks'] as num?)?.toInt() ?? 100,
      passMarks: (j['passMarks'] as num?)?.toInt() ?? 33,
      published: j['published'] == true,
      subjects:
          ((j['subjects'] as List?) ?? []).map((e) => e.toString()).toList(),
      students: ((j['students'] as List?) ?? [])
          .map((e) => ExamStudentMarks.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class ExamStudentMarks {
  final String studentProfileId;
  final String name;
  final String? rollNo;
  final String admissionNo;
  final Map<String, double> marks; // subject -> marks

  ExamStudentMarks({
    required this.studentProfileId,
    required this.name,
    this.rollNo,
    required this.admissionNo,
    required this.marks,
  });

  factory ExamStudentMarks.fromJson(Map<String, dynamic> j) {
    final marksRaw = (j['marks'] as Map?) ?? {};
    final marks = <String, double>{};
    for (final e in marksRaw.entries) {
      marks[e.key.toString()] = (e.value as num).toDouble();
    }
    return ExamStudentMarks(
      studentProfileId: j['studentProfileId'].toString(),
      name: j['name'].toString(),
      rollNo: j['rollNo']?.toString(),
      admissionNo: j['admissionNo']?.toString() ?? '',
      marks: marks,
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
    final exam = j['exam'] as Map<String, dynamic>? ?? {};
    final gradesRaw = (j['gradeDistribution'] as Map?) ?? {};
    final grades = <String, int>{};
    for (final e in gradesRaw.entries) {
      grades[e.key.toString()] = (e.value as num).toInt();
    }
    return ExamAnalyticsModel(
      examName: exam['name']?.toString() ?? '',
      classLabel: exam['classLabel']?.toString() ?? '',
      totalStudents: (j['totalStudents'] as num?)?.toInt() ?? 0,
      averagePercent: (j['averagePercent'] as num?)?.toInt() ?? 0,
      passPercent: (j['passPercent'] as num?)?.toInt() ?? 0,
      gradeDistribution: grades,
      subjectAverages: ((j['subjectAverages'] as List?) ?? [])
          .map((e) => SubjectAverage.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }
}

class SubjectAverage {
  final String subject;
  final int averagePercent;
  SubjectAverage({required this.subject, required this.averagePercent});
  factory SubjectAverage.fromJson(Map<String, dynamic> j) => SubjectAverage(
        subject: j['subject'].toString(),
        averagePercent: (j['averagePercent'] as num?)?.toInt() ?? 0,
      );
}

class ReportCardModel {
  final String examName;
  final String examCategory;
  final String classLabel;
  final DateTime startDate;
  final DateTime endDate;
  final int passMarks;
  final String studentName;
  final String admissionNo;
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
    required this.admissionNo,
    this.rollNo,
    required this.subjects,
    required this.totalObtained,
    required this.totalMax,
    required this.percent,
    required this.grade,
    required this.result,
  });

  factory ReportCardModel.fromJson(Map<String, dynamic> j) {
    final exam = j['exam'] as Map<String, dynamic>? ?? {};
    final student = j['student'] as Map<String, dynamic>? ?? {};
    return ReportCardModel(
      examName: exam['name']?.toString() ?? '',
      examCategory: exam['category']?.toString() ?? '',
      classLabel: exam['classLabel']?.toString() ?? '',
      startDate: DateTime.parse(exam['startDate'].toString()),
      endDate: DateTime.parse(exam['endDate'].toString()),
      passMarks: (exam['passMarks'] as num?)?.toInt() ?? 33,
      studentName: student['name']?.toString() ?? '',
      admissionNo: student['admissionNo']?.toString() ?? '',
      rollNo: student['rollNo']?.toString(),
      subjects: ((j['subjects'] as List?) ?? [])
          .map((e) => ReportSubject.fromJson(e as Map<String, dynamic>))
          .toList(),
      totalObtained: (j['totalObtained'] as num?)?.toDouble() ?? 0,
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

  factory ReportSubject.fromJson(Map<String, dynamic> j) => ReportSubject(
        subject: j['subject'].toString(),
        marksObtained: (j['marksObtained'] as num?)?.toDouble() ?? 0,
        maxMarks: (j['maxMarks'] as num?)?.toDouble() ?? 0,
        grade: j['grade']?.toString(),
        percent: (j['percent'] as num?)?.toInt() ?? 0,
      );
}
