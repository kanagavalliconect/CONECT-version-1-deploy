class AdmissionExamModel {
  final String id;
  final String applicationId;
  final String examName;
  final DateTime scheduledAt;
  final int? durationMinutes;
  final String? venue;
  final String? meetingLink;
  final String? instructions;
  final double maxMarks;
  final double? passMarks;
  final String? assignedTeacherId;
  final double? marks;
  final String? remarks;
  final String? status;

  const AdmissionExamModel({
    required this.id,
    required this.applicationId,
    required this.examName,
    required this.scheduledAt,
    this.durationMinutes,
    this.venue,
    this.meetingLink,
    this.instructions,
    this.maxMarks = 100,
    this.passMarks,
    this.assignedTeacherId,
    this.marks,
    this.remarks,
    this.status,
  });

  factory AdmissionExamModel.fromJson(Map<String, dynamic> json) {
    return AdmissionExamModel(
      id: json['id']?.toString() ?? '',
      applicationId: json['applicationId']?.toString() ?? '',
      examName: json['examName']?.toString() ?? '',
      scheduledAt: DateTime.tryParse(
            json['scheduledAt']?.toString() ?? '',
          ) ??
          DateTime.now(),
      durationMinutes: _toInt(json['durationMinutes']),
      venue: json['venue']?.toString(),
      meetingLink: json['meetingLink']?.toString(),
      instructions: json['instructions']?.toString(),
      maxMarks: _toDouble(json['maxMarks']) ?? 100,
      passMarks: _toDouble(json['passMarks']),
      assignedTeacherId: json['assignedTeacherId']?.toString(),
      marks: _toDouble(json['marks']),
      remarks: json['remarks']?.toString(),
      status: json['status']?.toString(),
    );
  }

  static int? _toInt(dynamic value) {
    if (value == null) return null;
    if (value is int) return value;
    return int.tryParse(value.toString());
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }
}