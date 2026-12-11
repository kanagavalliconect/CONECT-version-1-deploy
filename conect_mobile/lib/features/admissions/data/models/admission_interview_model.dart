class AdmissionInterviewModel {
  final String id;
  final String applicationId;
  final DateTime scheduledAt;
  final int? durationMinutes;
  final String? venue;
  final String? meetingLink;
  final String? instructions;
  final String? assignedTeacherId;
  final String? status;
  final String? remarks;

  const AdmissionInterviewModel({
    required this.id,
    required this.applicationId,
    required this.scheduledAt,
    this.durationMinutes,
    this.venue,
    this.meetingLink,
    this.instructions,
    this.assignedTeacherId,
    this.status,
    this.remarks,
  });

  factory AdmissionInterviewModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AdmissionInterviewModel(
      id: json['id']?.toString() ?? '',
      applicationId: json['applicationId']?.toString() ?? '',
      scheduledAt: DateTime.tryParse(
            json['scheduledAt']?.toString() ?? '',
          ) ??
          DateTime.now(),
      durationMinutes: json['durationMinutes'] is num
          ? (json['durationMinutes'] as num).toInt()
          : int.tryParse(
              json['durationMinutes']?.toString() ?? '',
            ),
      venue: json['venue']?.toString(),
      meetingLink: json['meetingLink']?.toString(),
      instructions: json['instructions']?.toString(),
      assignedTeacherId: json['assignedTeacherId']?.toString(),
      status: json['status']?.toString(),
      remarks: json['remarks']?.toString(),
    );
  }
}