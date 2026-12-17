import 'package:meta/meta.dart';

/// ──────────────────────────────────────────────────────────────
///  DEPARTMENT
/// ──────────────────────────────────────────────────────────────
class Department {
  final String id;
  final String collegeId;
  final String name;
  final String code;
  final String? description;
  final bool isActive;
  final DateTime createdAt;

  Department({
    required this.id,
    required this.collegeId,
    required this.name,
    required this.code,
    this.description,
    required this.isActive,
    required this.createdAt,
  });

  factory Department.fromJson(Map<String, dynamic> j) => Department(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Unnamed Department',
        code: j['code']?.toString() ?? '',
        description: j['description']?.toString(),
        isActive: j['isActive'] == true,
        createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'collegeId': collegeId,
        'name': name,
        'code': code,
        'description': description,
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
      };
}

/// ──────────────────────────────────────────────────────────────
///  COURSE
/// ──────────────────────────────────────────────────────────────
class Course {
  final String id;
  final String collegeId;
  final String departmentId;
  final String departmentName;
  final String name;
  final String code;
  final String category; // UG | PG | PHD
  final int durationYears;
  final int totalSemesters;
  final bool isActive;
  final DateTime createdAt;

  Course({
    required this.id,
    required this.collegeId,
    required this.departmentId,
    required this.departmentName,
    required this.name,
    required this.code,
    required this.category,
    required this.durationYears,
    required this.totalSemesters,
    required this.isActive,
    required this.createdAt,
  });

  factory Course.fromJson(Map<String, dynamic> j) => Course(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        departmentId: j['departmentId']?.toString() ?? '',
        departmentName: j['departmentName']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Unnamed Course',
        code: j['code']?.toString() ?? '',
        category: j['category']?.toString() ?? 'UG',
        durationYears: (j['durationYears'] as num?)?.toInt() ?? 3,
        totalSemesters: (j['totalSemesters'] as num?)?.toInt() ?? 6,
        isActive: j['isActive'] == true,
        createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'collegeId': collegeId,
        'departmentId': departmentId,
        'departmentName': departmentName,
        'name': name,
        'code': code,
        'category': category,
        'durationYears': durationYears,
        'totalSemesters': totalSemesters,
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
      };

  String get categoryLabel {
    switch (category.toUpperCase()) {
      case 'UG': return 'Undergraduate';
      case 'PG': return 'Postgraduate';
      case 'PHD': return 'Doctorate';
      default: return category;
    }
  }
}

/// ──────────────────────────────────────────────────────────────
///  COURSE OFFERING
/// ──────────────────────────────────────────────────────────────
class CourseOffering {
  final String id;
  final String collegeId;
  final String courseId;
  final String courseName;
  final String courseCode;
  final String academicYearId;
  final String academicYearName;
  final int yearOfStudy;
  final bool isActive;
  final DateTime createdAt;

  CourseOffering({
    required this.id,
    required this.collegeId,
    required this.courseId,
    required this.courseName,
    required this.courseCode,
    required this.academicYearId,
    required this.academicYearName,
    required this.yearOfStudy,
    required this.isActive,
    required this.createdAt,
  });

  factory CourseOffering.fromJson(Map<String, dynamic> j) {
    final course = (j['course'] as Map?) ?? const {};
    final year = (j['academicYear'] as Map?) ?? const {};
    return CourseOffering(
      id: j['id']?.toString() ?? '',
      collegeId: j['collegeId']?.toString() ?? '',
      courseId: j['courseId']?.toString() ?? '',
      courseName: j['courseName']?.toString() ??
          j['name']?.toString() ??
          course['name']?.toString() ??
          '',
      courseCode: j['courseCode']?.toString() ??
          course['code']?.toString() ??
          '',
      academicYearId: j['academicYearId']?.toString() ?? '',
      academicYearName: j['academicYearName']?.toString() ??
          year['name']?.toString() ??
          '',
      yearOfStudy: (j['yearOfStudy'] as num?)?.toInt() ?? 1,
      isActive: j['isActive'] == true,
      createdAt:
          DateTime.tryParse(j['createdAt']?.toString() ?? '') ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'collegeId': collegeId,
        'courseId': courseId,
        'courseName': courseName,
        'courseCode': courseCode,
        'academicYearId': academicYearId,
        'academicYearName': academicYearName,
        'yearOfStudy': yearOfStudy,
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
      };

  String get yearLabel {
    switch (yearOfStudy) {
      case 1: return 'First Year';
      case 2: return 'Second Year';
      case 3: return 'Third Year';
      case 4: return 'Fourth Year';
      default: return 'Year $yearOfStudy';
    }
  }
}

/// ──────────────────────────────────────────────────────────────
///  SEMESTER
/// ──────────────────────────────────────────────────────────────
class Semester {
  final String id;
  final String collegeId;
  final String courseOfferingId;
  final String academicYearId;
  final int semesterNumber;
  final String name;
  final DateTime? startDate;
  final DateTime? endDate;
  final DateTime? registrationStartDate;
  final DateTime? registrationEndDate;
  final bool isCurrent;
  final String status;
  final DateTime createdAt;

  Semester({
    required this.id,
    required this.collegeId,
    required this.courseOfferingId,
    required this.academicYearId,
    required this.semesterNumber,
    required this.name,
    this.startDate,
    this.endDate,
    this.registrationStartDate,
    this.registrationEndDate,
    required this.isCurrent,
    required this.status,
    required this.createdAt,
  });

  factory Semester.fromJson(Map<String, dynamic> j) => Semester(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        courseOfferingId: j['courseOfferingId']?.toString() ?? '',
        academicYearId: j['academicYearId']?.toString() ?? '',
        semesterNumber: (j['semesterNumber'] as num?)?.toInt() ?? 1,
        name: j['name']?.toString() ?? 'Semester',
        startDate: DateTime.tryParse(j['startDate']?.toString() ?? ''),
        endDate: DateTime.tryParse(j['endDate']?.toString() ?? ''),
        registrationStartDate:
            DateTime.tryParse(j['registrationStartDate']?.toString() ?? ''),
        registrationEndDate:
            DateTime.tryParse(j['registrationEndDate']?.toString() ?? ''),
        isCurrent: j['isCurrent'] == true,
        status: j['status']?.toString() ?? 'ACTIVE',
        createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'collegeId': collegeId,
        'courseOfferingId': courseOfferingId,
        'academicYearId': academicYearId,
        'semesterNumber': semesterNumber,
        'name': name,
        'startDate': startDate?.toIso8601String(),
        'endDate': endDate?.toIso8601String(),
        'registrationStartDate': registrationStartDate?.toIso8601String(),
        'registrationEndDate': registrationEndDate?.toIso8601String(),
        'isCurrent': isCurrent,
        'status': status,
        'createdAt': createdAt.toIso8601String(),
      };

  String get statusColorKey => status.toUpperCase();
  String get semesterLabel => 'Semester $semesterNumber';
}

/// ──────────────────────────────────────────────────────────────
///  SUBJECT
/// ──────────────────────────────────────────────────────────────
class Subject {
  final String id;
  final String collegeId;
  final String name;
  final String code;
  final String type; // CORE | LANGUAGE | ELECTIVE
  final int credits;
  final bool isActive;
  final DateTime createdAt;

  Subject({
    required this.id,
    required this.collegeId,
    required this.name,
    required this.code,
    required this.type,
    required this.credits,
    required this.isActive,
    required this.createdAt,
  });

  factory Subject.fromJson(Map<String, dynamic> j) => Subject(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Unnamed Subject',
        code: j['code']?.toString() ?? '',
        type: j['type']?.toString() ?? 'CORE',
        credits: (j['credits'] as num?)?.toInt() ?? 3,
        isActive: j['isActive'] == true,
        createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'collegeId': collegeId,
        'name': name,
        'code': code,
        'type': type,
        'credits': credits,
        'isActive': isActive,
        'createdAt': createdAt.toIso8601String(),
      };

  String get typeLabel {
    switch (type.toUpperCase()) {
      case 'CORE': return 'Core';
      case 'LANGUAGE': return 'Language';
      case 'ELECTIVE': return 'Elective';
      default: return type;
    }
  }
}

/// ──────────────────────────────────────────────────────────────
///  COURSE SUBJECT (assignment)
/// ──────────────────────────────────────────────────────────────
class CourseSubject {
  final String id;
  final String collegeId;
  final String courseOfferingId;
  final String semesterId;
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final String subjectType;
  final int semesterNumber;
  final bool isCompulsory;
  final DateTime createdAt;

  CourseSubject({
    required this.id,
    required this.collegeId,
    required this.courseOfferingId,
    required this.semesterId,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.subjectType,
    required this.semesterNumber,
    required this.isCompulsory,
    required this.createdAt,
  });

  factory CourseSubject.fromJson(Map<String, dynamic> j) {
    final subj = (j['subject'] as Map?) ?? const {};
    final sem = (j['semester'] as Map?) ?? const {};
    return CourseSubject(
      id: j['id']?.toString() ?? '',
      collegeId: j['collegeId']?.toString() ?? '',
      courseOfferingId: j['courseOfferingId']?.toString() ?? '',
      semesterId: j['semesterId']?.toString() ?? '',
      subjectId:
          j['subjectId']?.toString() ?? subj['id']?.toString() ?? '',
      subjectName:
          j['subjectName']?.toString() ?? subj['name']?.toString() ?? '',
      subjectCode:
          j['subjectCode']?.toString() ?? subj['code']?.toString() ?? '',
      subjectType: j['subjectType']?.toString() ??
          subj['type']?.toString() ??
          'CORE',
      semesterNumber: (j['semesterNumber'] as num?)?.toInt() ??
          (sem['semesterNumber'] as num?)?.toInt() ??
          1,
      isCompulsory: j['isCompulsory'] == true,
      createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
          DateTime.now(),
    );
  }

  Map<String, dynamic> toJson() => {
        'id': id,
        'collegeId': collegeId,
        'courseOfferingId': courseOfferingId,
        'semesterId': semesterId,
        'subjectId': subjectId,
        'subjectName': subjectName,
        'subjectCode': subjectCode,
        'subjectType': subjectType,
        'semesterNumber': semesterNumber,
        'isCompulsory': isCompulsory,
        'createdAt': createdAt.toIso8601String(),
      };
}

/// ──────────────────────────────────────────────────────────────
///  ACADEMIC YEAR (lightweight for dropdowns)
/// ──────────────────────────────────────────────────────────────
class AcademicYearItem {
  final String id;
  final String name;
  final DateTime startDate;
  final DateTime endDate;
  final bool isCurrent;
  final String status;

  AcademicYearItem({
    required this.id,
    required this.name,
    required this.startDate,
    required this.endDate,
    required this.isCurrent,
    required this.status,
  });

  factory AcademicYearItem.fromJson(Map<String, dynamic> j) => AcademicYearItem(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Unknown Year',
        startDate: DateTime.tryParse(j['startDate']?.toString() ?? '') ??
            DateTime.now(),
        endDate: DateTime.tryParse(j['endDate']?.toString() ?? '') ??
            DateTime.now(),
        isCurrent: j['isCurrent'] == true,
        status: j['status']?.toString() ?? 'ACTIVE',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'startDate': startDate.toIso8601String(),
        'endDate': endDate.toIso8601String(),
        'isCurrent': isCurrent,
        'status': status,
      };

  AcademicYearItem copyWith({
    String? id,
    String? name,
    DateTime? startDate,
    DateTime? endDate,
    bool? isCurrent,
    String? status,
  }) {
    return AcademicYearItem(
      id: id ?? this.id,
      name: name ?? this.name,
      startDate: startDate ?? this.startDate,
      endDate: endDate ?? this.endDate,
      isCurrent: isCurrent ?? this.isCurrent,
      status: status ?? this.status,
    );
  }
}

/// ──────────────────────────────────────────────────────────────
///  TERM (lightweight for dropdowns)
/// ──────────────────────────────────────────────────────────────
class TermItem {
  final String id;
  final String name;
  final bool isCurrent;
  final String status;

  TermItem({
    required this.id,
    required this.name,
    required this.isCurrent,
    required this.status,
  });

  factory TermItem.fromJson(Map<String, dynamic> j) => TermItem(
        id: j['id']?.toString() ?? '',
        name: j['name']?.toString() ?? 'Unknown Term',
        isCurrent: j['isCurrent'] == true,
        status: j['status']?.toString() ?? 'ACTIVE',
      );

  Map<String, dynamic> toJson() => {
        'id': id,
        'name': name,
        'isCurrent': isCurrent,
        'status': status,
      };
}

/// ──────────────────────────────────────────────────────────────
///  CURRICULUM (Syllabus Version Management)
/// ──────────────────────────────────────────────────────────────
class CurriculumItem {
  final String id;
  final String collegeId;
  final String courseId;
  final String courseName;
  final String courseCode;
  final String name;
  final String curriculumCode;
  final String regulation;
  final String effectiveFromBatch;
  final String? effectiveToBatch;
  final int numberOfYears;
  final int totalSemesters;
  final String version;
  final bool isActive;
  final String status;
  final DateTime createdAt;

  CurriculumItem({
    required this.id,
    required this.collegeId,
    required this.courseId,
    required this.courseName,
    required this.courseCode,
    required this.name,
    required this.curriculumCode,
    required this.regulation,
    required this.effectiveFromBatch,
    this.effectiveToBatch,
    required this.numberOfYears,
    required this.totalSemesters,
    required this.version,
    required this.isActive,
    required this.status,
    required this.createdAt,
  });

  factory CurriculumItem.fromJson(Map<String, dynamic> j) => CurriculumItem(
        id: j['id']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        courseId: j['courseId']?.toString() ?? '',
        courseName: j['courseName']?.toString() ?? j['course']?['name']?.toString() ?? '',
        courseCode: j['courseCode']?.toString() ?? j['course']?['code']?.toString() ?? '',
        name: j['name']?.toString() ?? '',
        curriculumCode: j['curriculumCode']?.toString() ?? '',
        regulation: j['regulation']?.toString() ?? '',
        effectiveFromBatch: j['effectiveFromBatch']?.toString() ?? '',
        effectiveToBatch: j['effectiveToBatch']?.toString(),
        numberOfYears: (j['numberOfYears'] as num?)?.toInt() ?? 0,
        totalSemesters: (j['totalSemesters'] as num?)?.toInt() ?? 0,
        version: j['version']?.toString() ?? '',
        isActive: j['isActive'] == true,
        status: j['status']?.toString() ?? 'ACTIVE',
        createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );
}

/// ──────────────────────────────────────────────────────────────
///  CURRICULUM VERSION (Year → Semester → Subject mapping)
/// ──────────────────────────────────────────────────────────────
class CurriculumVersionItem {
  final String id;
  final String curriculumId;
  final String collegeId;
  final String version;
  final int yearOfStudy;
  final int semesterNumber;
  final String subjectId;
  final String subjectName;
  final String subjectCode;
  final String subjectType;
  final int? theoryHours;
  final int? practicalHours;
  final String? electiveGroup;
  final int displayOrder;
  final bool isCompulsory;
  final DateTime createdAt;

  CurriculumVersionItem({
    required this.id,
    required this.curriculumId,
    required this.collegeId,
    required this.version,
    required this.yearOfStudy,
    required this.semesterNumber,
    required this.subjectId,
    required this.subjectName,
    required this.subjectCode,
    required this.subjectType,
    this.theoryHours,
    this.practicalHours,
    this.electiveGroup,
    required this.displayOrder,
    required this.isCompulsory,
    required this.createdAt,
  });

  factory CurriculumVersionItem.fromJson(Map<String, dynamic> j) =>
      CurriculumVersionItem(
        id: j['id']?.toString() ?? '',
        curriculumId: j['curriculumId']?.toString() ?? '',
        collegeId: j['collegeId']?.toString() ?? '',
        version: j['version']?.toString() ?? '',
        yearOfStudy: (j['yearOfStudy'] as num?)?.toInt() ?? 1,
        semesterNumber: (j['semesterNumber'] as num?)?.toInt() ?? 1,
        subjectId: j['subjectId']?.toString() ?? '',
        subjectName: j['subjectName']?.toString() ?? j['subject']?['name']?.toString() ?? '',
        subjectCode: j['subjectCode']?.toString() ?? j['subject']?['code']?.toString() ?? '',
        subjectType: j['subjectType']?.toString() ?? j['subject']?['type']?.toString() ?? 'CORE',
        theoryHours: (j['theoryHours'] as num?)?.toInt(),
        practicalHours: (j['practicalHours'] as num?)?.toInt(),
        electiveGroup: j['electiveGroup']?.toString(),
        displayOrder: (j['displayOrder'] as num?)?.toInt() ?? 1,
        isCompulsory: j['isCompulsory'] == true,
        createdAt: DateTime.tryParse(j['createdAt']?.toString() ?? '') ??
            DateTime.now(),
      );

  String get yearLabel {
    switch (yearOfStudy) {
      case 1: return 'First Year';
      case 2: return 'Second Year';
      case 3: return 'Third Year';
      case 4: return 'Fourth Year';
      default: return 'Year $yearOfStudy';
    }
  }
}

