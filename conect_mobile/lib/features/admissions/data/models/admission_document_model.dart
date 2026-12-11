class AdmissionDocumentModel {
  final String id;
  final String applicationId;
  final String documentType;
  final String fileName;
  final String? fileUrl;
  final String status;
  final String? remarks;
  final DateTime? uploadedAt;
  final String? reviewedById;
  final DateTime? reviewedAt;

  const AdmissionDocumentModel({
    required this.id,
    required this.applicationId,
    required this.documentType,
    required this.fileName,
    this.fileUrl,
    required this.status,
    this.remarks,
    this.uploadedAt,
    this.reviewedById,
    this.reviewedAt,
  });

  factory AdmissionDocumentModel.fromJson(
    Map<String, dynamic> json,
  ) {
    return AdmissionDocumentModel(
      id: (json['id'] ?? '').toString(),
      applicationId: (json['applicationId'] ?? '').toString(),
      documentType: (json['documentType'] ?? '').toString(),
      fileName: (json['fileName'] ?? '').toString(),
      fileUrl: json['fileUrl']?.toString(),
      status: (json['status'] ?? 'PENDING').toString(),
      remarks: json['remarks']?.toString(),
      uploadedAt: _parseDate(json['uploadedAt']),
      reviewedById: json['reviewedById']?.toString(),
      reviewedAt: _parseDate(json['reviewedAt']),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;
    return DateTime.tryParse(value.toString());
  }
}