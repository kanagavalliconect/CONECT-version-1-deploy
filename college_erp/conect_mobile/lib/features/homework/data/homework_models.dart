/// Models for the Homework module.

class Homework {
  final String id;
  final String collegeId;
  final String courseOfferingId;
  final String semesterId;
  final String subjectId;
  final String? subjectName;
  final String? subjectCode;
  final String? teacherName;
  final String? studentStatus;
  final HomeworkSubmission? mySubmission;
  final String teacherId;
  final String title;
  final String description;
  final String? instructions;
  final String assignedAt;
  final String dueDate;
  final String? closeAt;
  final bool allowLate;
  final int latePenaltyPercent;
  final int maxResubmits;
  final String status;
  final List<String> attachmentUrls;
  final String createdAt;

  const Homework({
    required this.id,
    required this.collegeId,
    required this.courseOfferingId,
    required this.semesterId,
    required this.subjectId,
    this.subjectName,
    this.subjectCode,
    this.teacherName,
    this.studentStatus,
    this.mySubmission,
    required this.teacherId,
    required this.title,
    required this.description,
    this.instructions,
    required this.assignedAt,
    required this.dueDate,
    this.closeAt,
    this.allowLate = true,
    this.latePenaltyPercent = 10,
    this.maxResubmits = 1,
    this.status = 'PUBLISHED',
    this.attachmentUrls = const [],
    required this.createdAt,
  });

  bool get isPublished => status == 'PUBLISHED';
  bool get isClosed => status == 'CLOSED';
  bool get isOpen =>
      status == 'PUBLISHED' || status == 'CLOSED';
  bool get hasSubmission => mySubmission != null;
  bool get isEvaluated => studentStatus == 'EVALUATED';
  bool get isOverdue => studentStatus == 'OVERDUE';

  factory Homework.fromJson(Map<String, dynamic> j) => Homework(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        courseOfferingId: j['courseOfferingId']?.toString() ?? '',
        semesterId: j['semesterId']?.toString() ?? '',
        subjectId: j['subjectId']?.toString() ?? '',
        subjectName: j['subjectName']?.toString(),
        subjectCode: j['subjectCode']?.toString(),
        teacherName: j['teacherName']?.toString(),
        studentStatus: j['studentStatus']?.toString(),
        mySubmission: j['mySubmission'] is Map
            ? HomeworkSubmission.fromJson(
                j['mySubmission'] as Map<String, dynamic>)
            : null,
        teacherId: j['teacherId']?.toString() ?? '',
        title: j['title']?.toString() ?? '',
        description: j['description']?.toString() ?? '',
        instructions: j['instructions']?.toString(),
        assignedAt: j['assignedAt']?.toString() ?? '',
        dueDate: j['dueDate']?.toString() ?? '',
        closeAt: j['closeAt']?.toString(),
        allowLate: j['allowLate'] as bool? ?? true,
        latePenaltyPercent: (j['latePenaltyPercent'] as num?)?.toInt() ?? 10,
        maxResubmits: (j['maxResubmits'] as num?)?.toInt() ?? 1,
        status: j['status']?.toString() ?? 'PUBLISHED',
        attachmentUrls: (j['attachmentUrls'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        createdAt: j['createdAt']?.toString() ?? '',
      );
}

class HomeworkSubmission {
  final String id;
  final String homeworkId;
  final String studentId;
  final String? studentName;
  final int attempt;
  final String? content;
  final List<String> attachmentUrls;
  final String submittedAt;
  final String status;
  final String? grade;
  final String? feedback;
  final String? gradedById;
  final String? gradedAt;

  const HomeworkSubmission({
    required this.id,
    required this.homeworkId,
    required this.studentId,
    this.studentName,
    required this.attempt,
    this.content,
    this.attachmentUrls = const [],
    required this.submittedAt,
    required this.status,
    this.grade,
    this.feedback,
    this.gradedById,
    this.gradedAt,
  });

  bool get isGraded => status == 'GRADED';

  factory HomeworkSubmission.fromJson(Map<String, dynamic> j) =>
      HomeworkSubmission(
        id: j['id']?.toString() ?? '',
        homeworkId: j['homeworkId']?.toString() ?? '',
        studentId: j['studentId']?.toString() ?? '',
        studentName: j['studentName']?.toString(),
        attempt: (j['attempt'] as num?)?.toInt() ?? 1,
        content: j['content']?.toString(),
        attachmentUrls: (j['attachmentUrls'] as List?)
                ?.map((e) => e.toString())
                .toList() ??
            const [],
        submittedAt: j['submittedAt']?.toString() ?? '',
        status: j['status']?.toString() ?? 'SUBMITTED',
        grade: j['grade']?.toString(),
        feedback: j['feedback']?.toString(),
        gradedById: j['gradedById']?.toString(),
        gradedAt: j['gradedAt']?.toString(),
      );
}

class HomeworkStats {
  final int total;
  final int published;
  final int closed;
  final int submissions;
  final int pendingGrading;
  const HomeworkStats({
    required this.total,
    required this.published,
    required this.closed,
    required this.submissions,
    required this.pendingGrading,
  });
  factory HomeworkStats.fromJson(Map<String, dynamic> j) => HomeworkStats(
        total: (j['total'] as num?)?.toInt() ?? 0,
        published: (j['published'] as num?)?.toInt() ?? 0,
        closed: (j['closed'] as num?)?.toInt() ?? 0,
        submissions: (j['submissions'] as num?)?.toInt() ?? 0,
        pendingGrading: (j['pendingGrading'] as num?)?.toInt() ?? 0,
      );
}

class TeachingAssignmentItem {
  final String courseOfferingId;
  final String semesterId;
  final String subjectId;
  final String courseName;
  final String semesterName;
  final String subjectName;
  const TeachingAssignmentItem({
    required this.courseOfferingId,
    required this.semesterId,
    required this.subjectId,
    required this.courseName,
    required this.semesterName,
    required this.subjectName,
  });

  String get label =>
      '$courseName · $semesterName · $subjectName';

  factory TeachingAssignmentItem.fromJson(Map<String, dynamic> j) =>
      TeachingAssignmentItem(
        courseOfferingId: j['courseOfferingId']?.toString() ?? '',
        semesterId: j['semesterId']?.toString() ?? '',
        subjectId: j['subjectId']?.toString() ?? '',
        courseName: j['courseName']?.toString() ?? '',
        semesterName: j['semesterName']?.toString() ?? '',
        subjectName: j['subjectName']?.toString() ?? '',
      );
}