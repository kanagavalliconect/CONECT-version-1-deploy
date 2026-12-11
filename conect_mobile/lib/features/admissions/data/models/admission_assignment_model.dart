class AdmissionAssignmentModel {
  final String id;
  final String applicationId;
  final String teacherId;
  final String? teacherName;
  final String? assignedById;
  final DateTime? assignedAt;
  final String? remarks;

  const AdmissionAssignmentModel({
    required this.id,
    required this.applicationId,
    required this.teacherId,
    this.teacherName,
    this.assignedById,
    this.assignedAt,
    this.remarks,
  });

  factory AdmissionAssignmentModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final teacher = json['teacher'];

    return AdmissionAssignmentModel(
      id: json['id']?.toString() ?? '',
      applicationId: json['applicationId']?.toString() ?? '',
      teacherId: json['teacherId']?.toString() ?? '',
      teacherName: teacher is Map
          ? teacher['name']?.toString()
          : json['teacherName']?.toString(),
      assignedById: json['assignedById']?.toString(),
      assignedAt: json['assignedAt'] != null
          ? DateTime.tryParse(json['assignedAt'].toString())
          : null,
      remarks: json['remarks']?.toString(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'applicationId': applicationId,
      'teacherId': teacherId,
      'teacherName': teacherName,
      'assignedById': assignedById,
      'assignedAt': assignedAt?.toIso8601String(),
      'remarks': remarks,
    };
  }
}