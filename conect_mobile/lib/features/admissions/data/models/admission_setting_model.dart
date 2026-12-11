class AdmissionSettingModel {
  final String id;
  final String academicYear;
  final bool applicationOpen;
  final DateTime? startDate;
  final DateTime? endDate;
  final List<String> requiredDocuments;
  final List<String> availableClasses;
  final Map<String, dynamic> formConfiguration;
  final bool entranceTestRequired;
  final bool interviewRequired;
  final double applicationFee;

  const AdmissionSettingModel({
    required this.id,
    required this.academicYear,
    required this.applicationOpen,
    this.startDate,
    this.endDate,
    this.requiredDocuments = const [],
    this.availableClasses = const [],
    this.formConfiguration = const {},
    this.entranceTestRequired = false,
    this.interviewRequired = false,
    this.applicationFee = 0,
  });

  factory AdmissionSettingModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AdmissionSettingModel(
      id: json['id']?.toString() ?? '',
      academicYear: json['academicYear']?.toString() ?? '',
      applicationOpen: json['applicationOpen'] == true,
      startDate: _date(json['startDate']),
      endDate: _date(json['endDate']),
      requiredDocuments: _stringList(json['requiredDocuments']),
      availableClasses: _stringList(json['availableClasses']),
      formConfiguration: json['formConfiguration'] is Map
          ? Map<String, dynamic>.from(json['formConfiguration'])
          : const {},
      entranceTestRequired: json['entranceTestRequired'] == true,
      interviewRequired: json['interviewRequired'] == true,
      applicationFee: _double(json['applicationFee']) ?? 0,
    );
  }

  static DateTime? _date(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }

  static double? _double(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static List<String> _stringList(dynamic value) {
    if (value is! List) return [];

    return value.map((item) => item.toString()).toList();
  }
}