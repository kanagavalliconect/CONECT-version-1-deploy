class HomeworkAssignment {
  final String id;
  final String title;
  final String subject;
  final String description;
  final String classRoomId;
  final String className;
  final String section;
  final String teacherId;
  final String teacherName;
  final DateTime dueDate;
  final String? attachmentUrl;
  final String? attachmentName;
  final DateTime? createdAt;
  final int totalStudents;
  final int submittedCount;
  final int reviewedCount;

  const HomeworkAssignment({
    required this.id,
    required this.title,
    required this.subject,
    required this.description,
    required this.classRoomId,
    required this.className,
    required this.section,
    required this.teacherId,
    required this.teacherName,
    required this.dueDate,
    this.attachmentUrl,
    this.attachmentName,
    this.createdAt,
    this.totalStudents = 0,
    this.submittedCount = 0,
    this.reviewedCount = 0,
  });

  factory HomeworkAssignment.fromJson(Map<String, dynamic> json) {
    return HomeworkAssignment(
      id: (json['id'] ?? '').toString(),
      title: (json['title'] ?? '').toString(),
      subject: (json['subject'] ?? '').toString(),
      description: (json['description'] ?? '').toString(),
      classRoomId: (json['classRoomId'] ?? '').toString(),
      className:
          (json['className'] ?? json['classRoom']?['name'] ?? '').toString(),
      section:
          (json['section'] ?? json['classRoom']?['section'] ?? '').toString(),
      teacherId: (json['teacherId'] ?? '').toString(),
      teacherName:
          (json['teacherName'] ?? json['teacher']?['name'] ?? '').toString(),
      dueDate: DateTime.tryParse(
            (json['dueDate'] ?? '').toString(),
          ) ??
          DateTime.now(),
      attachmentUrl: json['attachmentUrl']?.toString(),
      attachmentName: json['attachmentName']?.toString(),
      createdAt: DateTime.tryParse(
        (json['createdAt'] ?? '').toString(),
      ),
      totalStudents: _toInt(json['totalStudents']),
      submittedCount: _toInt(
        json['submittedCount'] ?? json['_count']?['submissions'],
      ),
      reviewedCount: _toInt(json['reviewedCount']),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'title': title,
      'subject': subject,
      'description': description,
      'classRoomId': classRoomId,
      'dueDate': dueDate.toIso8601String(),
      'attachmentUrl': attachmentUrl,
      'attachmentName': attachmentName,
    };
  }
}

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
      id: (json['id'] ?? '').toString(),
      fileName: (json['fileName'] ?? json['attachmentName'] ?? 'Attachment')
          .toString(),
      fileUrl: (json['fileUrl'] ?? json['url'] ?? json['attachmentUrl'] ?? '')
          .toString(),
      mimeType: json['mimeType']?.toString(),
      fileSize: _toInt(json['fileSize'] ?? json['size']),
    );
  }
}

class HomeworkSubmission {
  final String id;
  final String assignmentId;
  final String studentId;
  final String studentName;
  final String admissionNo;
  final String? answer;

  // Legacy single-attachment fields.
  final String? attachmentUrl;
  final String? attachmentName;

  // New multiple-attachment field.
  final List<HomeworkAttachment> attachments;

  final DateTime? submittedAt;
  final String status;
  final double? marks;
  final String? feedback;

  const HomeworkSubmission({
    required this.id,
    required this.assignmentId,
    required this.studentId,
    required this.studentName,
    required this.admissionNo,
    this.answer,
    this.attachmentUrl,
    this.attachmentName,
    this.attachments = const [],
    this.submittedAt,
    this.status = 'PENDING',
    this.marks,
    this.feedback,
  });

  factory HomeworkSubmission.fromJson(Map<String, dynamic> json) {
    final rawAttachments = json['attachments'];

    return HomeworkSubmission(
      id: (json['id'] ?? '').toString(),
      assignmentId: (json['assignmentId'] ?? '').toString(),
      studentId: (json['studentId'] ?? '').toString(),
      studentName:
          (json['studentName'] ?? json['student']?['name'] ?? '').toString(),
      admissionNo: (
        json['admissionNo'] ??
        json['student']?['studentProfile']?['admissionNo'] ??
        ''
      ).toString(),
      answer: json['answer']?.toString(),
      attachmentUrl: json['attachmentUrl']?.toString(),
      attachmentName: json['attachmentName']?.toString(),
      attachments: rawAttachments is List
          ? rawAttachments
              .whereType<Map>()
              .map(
                (item) => HomeworkAttachment.fromJson(
                  Map<String, dynamic>.from(item),
                ),
              )
              .toList()
          : const [],
      submittedAt: DateTime.tryParse(
        (json['submittedAt'] ?? '').toString(),
      ),
      status: (json['status'] ?? 'PENDING').toString(),
      marks: _toDouble(json['marks']),
      feedback: json['feedback']?.toString(),
    );
  }
}


class HomeworkOverview {
  final int totalAssignments;
  final int totalStudents;
  final int submitted;
  final int pending;
  final int reviewed;
  final int overdue;

  const HomeworkOverview({
    this.totalAssignments = 0,
    this.totalStudents = 0,
    this.submitted = 0,
    this.pending = 0,
    this.reviewed = 0,
    this.overdue = 0,
  });

  factory HomeworkOverview.fromJson(Map<String, dynamic> json) {
    return HomeworkOverview(
      totalAssignments: _toInt(json['totalAssignments']),
      totalStudents: _toInt(json['totalStudents']),
      submitted: _toInt(json['submitted']),
      pending: _toInt(json['pending']),
      reviewed: _toInt(json['reviewed']),
      overdue: _toInt(json['overdue']),
    );
  }
}

int _toInt(dynamic value) {
  if (value is num) return value.toInt();
  return int.tryParse(value?.toString() ?? '') ?? 0;
}

double? _toDouble(dynamic value) {
  if (value is num) return value.toDouble();
  return double.tryParse(value?.toString() ?? '');
}
