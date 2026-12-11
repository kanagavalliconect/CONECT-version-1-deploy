class AdmissionEvaluationModel {
  final String id;
  final String applicationId;
  final String evaluatorId;
  final String? evaluatorName;
  final String evaluationType;
  final String decision;
  final double? marks;
  final double? maxMarks;
  final String? remarks;
  final DateTime? evaluatedAt;
  final DateTime? createdAt;

  const AdmissionEvaluationModel({
    required this.id,
    required this.applicationId,
    required this.evaluatorId,
    this.evaluatorName,
    required this.evaluationType,
    required this.decision,
    this.marks,
    this.maxMarks,
    this.remarks,
    this.evaluatedAt,
    this.createdAt,
  });

  factory AdmissionEvaluationModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final evaluator = json['evaluator'];

    return AdmissionEvaluationModel(
      id: json['id']?.toString() ?? '',
      applicationId: json['applicationId']?.toString() ?? '',
      evaluatorId: json['evaluatorId']?.toString() ?? '',
      evaluatorName: evaluator is Map
          ? evaluator['name']?.toString()
          : json['evaluatorName']?.toString(),
      evaluationType: json['evaluationType']?.toString() ??
          json['type']?.toString() ??
          'ACADEMIC_REVIEW',
      decision: json['decision']?.toString() ?? 'PENDING',
      marks: _toDouble(json['marks']),
      maxMarks: _toDouble(json['maxMarks']),
      remarks: json['remarks']?.toString(),
      evaluatedAt: _toDate(json['evaluatedAt']),
      createdAt: _toDate(json['createdAt']),
    );
  }

  static double? _toDouble(dynamic value) {
    if (value == null) return null;
    if (value is num) return value.toDouble();
    return double.tryParse(value.toString());
  }

  static DateTime? _toDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}