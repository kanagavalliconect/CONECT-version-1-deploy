class AdmissionApplicationModel {
  final String id;
  final String? applicationNo;
  final String firstName;
  final String lastName;
  final String email;
  final String phone;
  final String? dateOfBirth;
  final String? gender;
  final String? applyingClass;
  final String? academicYear;
  final String? address;
  final String? parentName;
  final String? parentPhone;
  final String status;
  final DateTime? submittedAt;
  final DateTime? createdAt;

  const AdmissionApplicationModel({
    required this.id,
    this.applicationNo,
    required this.firstName,
    required this.lastName,
    required this.email,
    required this.phone,
    this.dateOfBirth,
    this.gender,
    this.applyingClass,
    this.academicYear,
    this.address,
    this.parentName,
    this.parentPhone,
    required this.status,
    this.submittedAt,
    this.createdAt,
  });

  String get fullName => '$firstName $lastName'.trim();

  factory AdmissionApplicationModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AdmissionApplicationModel(
      id: (json['id'] ?? '').toString(),
      applicationNo: json['applicationNo']?.toString(),
      firstName: (json['firstName'] ?? '').toString(),
      lastName: (json['lastName'] ?? '').toString(),
      email: (json['email'] ?? '').toString(),
      phone: (json['phone'] ?? '').toString(),
      dateOfBirth: json['dateOfBirth']?.toString(),
      gender: json['gender']?.toString(),
      applyingClass: json['applyingClass']?.toString(),
      academicYear: json['academicYear']?.toString(),
      address: json['address']?.toString(),
      parentName: json['parentName']?.toString(),
      parentPhone: json['parentPhone']?.toString(),
      status: (json['status'] ?? 'DRAFT').toString(),
      submittedAt: _date(json['submittedAt']),
      createdAt: _date(json['createdAt']),
    );
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}