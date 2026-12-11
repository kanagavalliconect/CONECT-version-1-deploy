class StudentModel {
  final String id;
  final String studentId;
  final String admissionNo;
  final String name;
  final String? email;
  final String? phone;
  final String? dateOfBirth;
  final String? gender;
  final String? bloodGroup;
  final String? department;
  final String? departmentId;
  final String? course;
  final String? courseId;
  final int? semester;
  final String? rollNumber;
  final String? admissionDate;
  final String status;
  final String? address;
  final String? parentName;
  final String? parentPhone;
  final String? parentEmail;
  final String? parentOccupation;
  final String? emergencyContact;
  final String? photoUrl;
  final String? aadharNumber;
  final String? previousSchool;
  final int? percentage;
  final bool hasUserAccount;
  final String? createdAt;
  final String? updatedAt;

  StudentModel({
    required this.id,
    required this.studentId,
    required this.admissionNo,
    required this.name,
    this.email,
    this.phone,
    this.dateOfBirth,
    this.gender,
    this.bloodGroup,
    this.department,
    this.departmentId,
    this.course,
    this.courseId,
    this.semester,
    this.rollNumber,
    this.admissionDate,
    required this.status,
    this.address,
    this.parentName,
    this.parentPhone,
    this.parentEmail,
    this.parentOccupation,
    this.emergencyContact,
    this.photoUrl,
    this.aadharNumber,
    this.previousSchool,
    this.percentage,
    required this.hasUserAccount,
    this.createdAt,
    this.updatedAt,
  });

  factory StudentModel.fromJson(Map<String, dynamic> json) => StudentModel(
        id: json['id']?.toString() ?? '',
        studentId: json['studentId']?.toString() ?? '',
        admissionNo: json['admissionNo']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        email: json['email'],
        phone: json['phone'],
        dateOfBirth: json['dateOfBirth'],
        gender: json['gender'],
        bloodGroup: json['bloodGroup'],
        department: json['department'],
        departmentId: json['departmentId']?.toString(),
        course: json['course'],
        courseId: json['courseId']?.toString(),
        semester: (json['semester'] as num?)?.toInt(),
        rollNumber: json['rollNumber'],
        admissionDate: json['admissionDate'],
        status: json['status']?.toString() ?? 'ACTIVE',
        address: json['address'],
        parentName: json['parentName'],
        parentPhone: json['parentPhone'],
        parentEmail: json['parentEmail'],
        parentOccupation: json['parentOccupation'],
        emergencyContact: json['emergencyContact'],
        photoUrl: json['photoUrl'],
        aadharNumber: json['aadharNumber'],
        previousSchool: json['previousSchool'],
        percentage: (json['percentage'] as num?)?.toInt(),
        hasUserAccount: json['hasUserAccount'] == true,
        createdAt: json['createdAt'],
        updatedAt: json['updatedAt'],
      );
}

class EnrollmentModel {
  final String id;
  final String? courseId;
  final String? courseName;
  final String? courseCode;
  final String? semesterId;
  final String? semesterName;
  final int? semesterNumber;
  final String academicYear;
  final String? enrollmentDate;
  final bool isActive;

  EnrollmentModel({
    required this.id,
    this.courseId,
    this.courseName,
    this.courseCode,
    this.semesterId,
    this.semesterName,
    this.semesterNumber,
    required this.academicYear,
    this.enrollmentDate,
    this.isActive = true,
  });

  factory EnrollmentModel.fromJson(Map<String, dynamic> json) => EnrollmentModel(
        id: json['id']?.toString() ?? '',
        courseId: json['courseId']?.toString(),
        courseName: json['courseName'],
        courseCode: json['courseCode'],
        semesterId: json['semesterId']?.toString(),
        semesterName: json['semesterName'],
        semesterNumber: (json['semesterNumber'] as num?)?.toInt(),
        academicYear: json['academicYear']?.toString() ?? '',
        enrollmentDate: json['enrollmentDate'],
        isActive: json['isActive'] != false,
      );

  String get semesterLabel =>
      semesterName ?? (semesterNumber != null ? 'Semester $semesterNumber' : 'Semester');
}
