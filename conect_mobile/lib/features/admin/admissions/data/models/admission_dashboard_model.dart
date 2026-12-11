class AdmissionDashboardModel {
  final int totalApplications;
  final int submitted;
  final int underReview;
  final int documentsPending;
  final int approved;
  final int rejected;
  final int admitted;
  final int totalEnquiries;
  final int pendingEvaluations;
  final int upcomingInterviews;

  final List<AdmissionRecentApplicationModel> recentApplications;

  const AdmissionDashboardModel({
    required this.totalApplications,
    required this.submitted,
    required this.underReview,
    required this.documentsPending,
    required this.approved,
    required this.rejected,
    required this.admitted,
    required this.totalEnquiries,
    required this.pendingEvaluations,
    required this.upcomingInterviews,
    required this.recentApplications,
  });

  factory AdmissionDashboardModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final applications = _asMapList(
      json['recentApplications'] ??
          json['recent_applications'] ??
          json['applications'],
    );

    return AdmissionDashboardModel(
      totalApplications: _readInt(
        json,
        ['totalApplications', 'total_applications'],
      ),
      submitted: _readInt(
        json,
        ['submitted', 'submittedApplications'],
      ),
      underReview: _readInt(
        json,
        ['underReview', 'under_review'],
      ),
      documentsPending: _readInt(
        json,
        ['documentsPending', 'documents_pending'],
      ),
      approved: _readInt(
        json,
        ['approved', 'approvedApplications'],
      ),
      rejected: _readInt(
        json,
        ['rejected', 'rejectedApplications'],
      ),
      admitted: _readInt(
        json,
        ['admitted', 'admittedApplications'],
      ),
      totalEnquiries: _readInt(
        json,
        ['totalEnquiries', 'total_enquiries'],
      ),
      pendingEvaluations: _readInt(
        json,
        ['pendingEvaluations', 'pending_evaluations'],
      ),
      upcomingInterviews: _readInt(
        json,
        ['upcomingInterviews', 'upcoming_interviews'],
      ),
      recentApplications: applications
          .map(AdmissionRecentApplicationModel.fromJson)
          .toList(),
    );
  }

  static int _readInt(
    Map<String, dynamic> json,
    List<String> keys,
  ) {
    for (final key in keys) {
      final value = json[key];

      if (value is int) return value;
      if (value is num) return value.toInt();
      if (value is String) {
        final parsed = int.tryParse(value);
        if (parsed != null) return parsed;
      }
    }

    return 0;
  }

  static List<Map<String, dynamic>> _asMapList(dynamic value) {
    if (value is! List) return [];

    return value
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }
}

class AdmissionRecentApplicationModel {
  final String id;
  final String applicantName;
  final String applicationNumber;
  final String applyingFor;
  final String status;
  final DateTime? submittedAt;

  const AdmissionRecentApplicationModel({
    required this.id,
    required this.applicantName,
    required this.applicationNumber,
    required this.applyingFor,
    required this.status,
    this.submittedAt,
  });

  factory AdmissionRecentApplicationModel.fromJson(
    Map<String, dynamic> json,
  ) {
    final firstName = json['firstName'] ??
        json['first_name'] ??
        '';

    final lastName = json['lastName'] ??
        json['last_name'] ??
        '';

    final fullName = json['applicantName'] ??
        json['applicant_name'] ??
        json['studentName'] ??
        '$firstName $lastName';

    return AdmissionRecentApplicationModel(
      id: (json['id'] ?? '').toString(),
      applicantName: fullName.toString().trim(),
      applicationNumber: (
        json['applicationNo'] ??
        json['applicationNumber'] ??
        json['application_number'] ??
        ''
      ).toString(),
      applyingFor: (
        json['applyingClass'] ??
        json['className'] ??
        json['courseName'] ??
        json['applying_for'] ??
        ''
      ).toString(),
      status: (json['status'] ?? 'DRAFT').toString(),
      submittedAt: _parseDate(
        json['submittedAt'] ?? json['submitted_at'],
      ),
    );
  }

  static DateTime? _parseDate(dynamic value) {
    if (value == null) return null;

    return DateTime.tryParse(value.toString());
  }
}