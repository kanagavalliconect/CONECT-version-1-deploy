
class AdmissionEnquiryModel {
  final String id;
  final String studentName;
  final String? parentName;
  final String? email;
  final String phone;
  final String? interestedClass;
  final String academicYear;
  final String? source;
  final String status;
  final String? assignedToId;
  final String? assignedToName;
  final DateTime? followUpAt;
  final String? remarks;
  final String? convertedApplicationId;
  final DateTime? createdAt;

  const AdmissionEnquiryModel({
    required this.id,
    required this.studentName,
    this.parentName,
    this.email,
    required this.phone,
    this.interestedClass,
    required this.academicYear,
    this.source,
    required this.status,
    this.assignedToId,
    this.assignedToName,
    this.followUpAt,
    this.remarks,
    this.convertedApplicationId,
    this.createdAt,
  });

  static String? _nullableString(dynamic value) {
    if (value == null) return null;

    final result = value.toString().trim();

    return result.isEmpty ? null : result;
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;

    return DateTime.tryParse(value.toString());
  }

  factory AdmissionEnquiryModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final assignedTo = json['assignedTo'];

    String? assignedToName;

    if (assignedTo is Map) {
      assignedToName = _nullableString(assignedTo['name']);
    }

    assignedToName ??= _nullableString(
      json['assignedToName'],
    );

    return AdmissionEnquiryModel(
      id: json['id']?.toString() ?? '',
      studentName: json['studentName']?.toString() ?? '',
      parentName: _nullableString(json['parentName']),
      email: _nullableString(json['email']),
      phone: json['phone']?.toString() ?? '',
      interestedClass: _nullableString(json['interestedClass']),
      academicYear: json['academicYear']?.toString() ?? '',
      source: _nullableString(json['source']),
      status: json['status']?.toString() ?? 'NEW',
      assignedToId: _nullableString(json['assignedToId']),
      assignedToName: assignedToName,
      followUpAt: _parseDate(json['followUpAt']),
      remarks: _nullableString(json['remarks']),
      convertedApplicationId: _nullableString(
        json['convertedApplicationId'],
      ),
      createdAt: _parseDate(json['createdAt']),
    );
  }

  bool get isConverted =>
      convertedApplicationId != null &&
      convertedApplicationId!.trim().isNotEmpty;
}

class AdmissionEnquiryStaff {
  final String id;
  final String name;
  final String? email;

  const AdmissionEnquiryStaff({
    required this.id,
    required this.name,
    this.email,
  });

  factory AdmissionEnquiryStaff.fromJson(
    Map<String, dynamic> json,
  ) {
    return AdmissionEnquiryStaff(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ?? '',
      email: AdmissionEnquiryModel._nullableString(
        json['email'],
      ),
    );
  }
}
