class SubjectModel {
  final String id;
  final String name;
  final String? code;
  final String? description;
  final bool isActive;
  final int classCount;

  const SubjectModel({
    required this.id,
    required this.name,
    this.code,
    this.description,
    this.isActive = true,
    this.classCount = 0,
  });

  factory SubjectModel.fromJson(Map<String, dynamic> json) {
    final count = json['_count'] as Map?;

    return SubjectModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      code: json['code']?.toString(),
      description: json['description']?.toString(),
      isActive: json['isActive'] == true,
      classCount: (count?['classSubjects'] as num?)?.toInt() ?? 0,
    );
  }
}

class EligibleTeacherModel {
  // TeacherProfile ID - use this when assigning a teacher.
  final String id;

  // User ID - used for identifying the login account.
  final String userId;

  final String name;
  final String? email;
  final String? employeeNo;

  const EligibleTeacherModel({
    required this.id,
    required this.userId,
    required this.name,
    this.email,
    this.employeeNo,
  });

  factory EligibleTeacherModel.fromJson(Map<String, dynamic> json) {
    final user = json['user'] is Map
        ? Map<String, dynamic>.from(json['user'] as Map)
        : <String, dynamic>{};

    return EligibleTeacherModel(
      id: (json['teacherProfileId'] ?? json['id'] ?? '').toString(),
      userId:
          (json['userId'] ?? json['teacherId'] ?? user['id'] ?? '').toString(),
      name: (json['name'] ?? user['name'] ?? 'Teacher').toString(),
      email: (json['email'] ?? user['email'])?.toString(),
      employeeNo: json['employeeNo']?.toString(),
    );
  }
}

class ClassSubjectModel {
  final String id;
  final String subjectId;
  final String subjectName;
  final String? subjectCode;
  final bool isActive;
  final String? teacherProfileId;
  final String? teacherName;
  final String? teacherEmail;
  final String? teacherDesignation;

  const ClassSubjectModel({
    required this.id,
    required this.subjectId,
    required this.subjectName,
    this.subjectCode,
    required this.isActive,
    this.teacherProfileId,
    this.teacherName,
    this.teacherEmail,
    this.teacherDesignation,
  });

  factory ClassSubjectModel.fromJson(Map<String, dynamic> json) {
    final subject = json['subject'] is Map
        ? Map<String, dynamic>.from(json['subject'] as Map)
        : <String, dynamic>{};

    final teacherProfile = json['teacherProfile'] is Map
        ? Map<String, dynamic>.from(json['teacherProfile'] as Map)
        : <String, dynamic>{};

    final teacherUser = teacherProfile['user'] is Map
        ? Map<String, dynamic>.from(teacherProfile['user'] as Map)
        : <String, dynamic>{};
    final staffProfile = teacherUser['staffProfile'] is Map
        ? Map<String, dynamic>.from(teacherUser['staffProfile'] as Map)
        : <String, dynamic>{};

    return ClassSubjectModel(
      id: json['id']?.toString() ?? '',

      subjectId: (json['subjectId'] ?? subject['id'] ?? '').toString(),

      // Supports both flattened and nested API responses.
      subjectName: (json['subjectName'] ?? subject['name'] ?? '').toString(),

      subjectCode:
          (json['code'] ?? json['subjectCode'] ?? subject['code'])?.toString(),

      isActive: json['isActive'] == true,

      teacherProfileId:
          (json['teacherProfileId'] ?? teacherProfile['id'])?.toString(),

      teacherName: (json['teacherName'] ?? teacherUser['name'])?.toString(),

      teacherEmail: (json['teacherEmail'] ?? teacherUser['email'])?.toString(),
      teacherDesignation: (json['teacherDesignation'] ??
              teacherProfile['designation'] ??
              staffProfile['designation'])
          ?.toString(),
    );
  }
}
