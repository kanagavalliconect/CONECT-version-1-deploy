class AdmissionTeacherModel {
  final String id;
  final String name;
  final String? email;

  const AdmissionTeacherModel({
    required this.id,
    required this.name,
    this.email,
  });

  factory AdmissionTeacherModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AdmissionTeacherModel(
      id: json['id']?.toString() ?? '',
      name: json['name']?.toString() ??
          json['fullName']?.toString() ??
          'Unknown Teacher',
      email: json['email']?.toString(),
    );
  }
}