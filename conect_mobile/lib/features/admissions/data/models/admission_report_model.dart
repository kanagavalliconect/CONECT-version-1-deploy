
class AdmissionReportSummary {
  final int totalApplications;
  final int draftApplications;
  final int submittedApplications;
  final int underReviewApplications;
  final int selectedApplications;
  final int approvedApplications;
  final int admittedApplications;
  final int rejectedApplications;
  final int waitlistedApplications;
  final int totalEnquiries;
  final int convertedEnquiries;
  final int pendingDocuments;
  final int verifiedDocuments;
  final int rejectedDocuments;
  final double totalFees;
  final double collectedFees;
  final double pendingFees;

  const AdmissionReportSummary({
    this.totalApplications = 0,
    this.draftApplications = 0,
    this.submittedApplications = 0,
    this.underReviewApplications = 0,
    this.selectedApplications = 0,
    this.approvedApplications = 0,
    this.admittedApplications = 0,
    this.rejectedApplications = 0,
    this.waitlistedApplications = 0,
    this.totalEnquiries = 0,
    this.convertedEnquiries = 0,
    this.pendingDocuments = 0,
    this.verifiedDocuments = 0,
    this.rejectedDocuments = 0,
    this.totalFees = 0,
    this.collectedFees = 0,
    this.pendingFees = 0,
  });

  factory AdmissionReportSummary.fromJson(Map<String, dynamic> json) {
    int intValue(String key) =>
        int.tryParse('${json[key] ?? 0}') ?? 0;

    double doubleValue(String key) =>
        double.tryParse('${json[key] ?? 0}') ?? 0;

    return AdmissionReportSummary(
      totalApplications: intValue('totalApplications'),
      draftApplications: intValue('draftApplications'),
      submittedApplications: intValue('submittedApplications'),
      underReviewApplications: intValue('underReviewApplications'),
      selectedApplications: intValue('selectedApplications'),
      approvedApplications: intValue('approvedApplications'),
      admittedApplications: intValue('admittedApplications'),
      rejectedApplications: intValue('rejectedApplications'),
      waitlistedApplications: intValue('waitlistedApplications'),
      totalEnquiries: intValue('totalEnquiries'),
      convertedEnquiries: intValue('convertedEnquiries'),
      pendingDocuments: intValue('pendingDocuments'),
      verifiedDocuments: intValue('verifiedDocuments'),
      rejectedDocuments: intValue('rejectedDocuments'),
      totalFees: doubleValue('totalFees'),
      collectedFees: doubleValue('collectedFees'),
      pendingFees: doubleValue('pendingFees'),
    );
  }
}

class AdmissionStatusReport {
  final String status;
  final int count;

  const AdmissionStatusReport({
    required this.status,
    required this.count,
  });

  factory AdmissionStatusReport.fromJson(Map<String, dynamic> json) {
    return AdmissionStatusReport(
      status: json['status']?.toString() ?? 'UNKNOWN',
      count: int.tryParse('${json['count'] ?? 0}') ?? 0,
    );
  }
}

class AdmissionClassReport {
  final String className;
  final int applications;
  final int selected;
  final int admitted;
  final int rejected;
  final int capacity;

  const AdmissionClassReport({
    required this.className,
    required this.applications,
    required this.selected,
    required this.admitted,
    required this.rejected,
    required this.capacity,
  });

  factory AdmissionClassReport.fromJson(Map<String, dynamic> json) {
    int value(String key) =>
        int.tryParse('${json[key] ?? 0}') ?? 0;

    return AdmissionClassReport(
      className: json['className']?.toString() ?? 'Not specified',
      applications: value('applications'),
      selected: value('selected'),
      admitted: value('admitted'),
      rejected: value('rejected'),
      capacity: value('capacity'),
    );
  }
}

class AdmissionEnquiryReport {
  final int total;
  final int newEnquiries;
  final int contacted;
  final int followUp;
  final int converted;
  final int closed;

  const AdmissionEnquiryReport({
    this.total = 0,
    this.newEnquiries = 0,
    this.contacted = 0,
    this.followUp = 0,
    this.converted = 0,
    this.closed = 0,
  });

  factory AdmissionEnquiryReport.fromJson(Map<String, dynamic> json) {
    int value(String key) =>
        int.tryParse('${json[key] ?? 0}') ?? 0;

    return AdmissionEnquiryReport(
      total: value('total'),
      newEnquiries: value('new'),
      contacted: value('contacted'),
      followUp: value('followUp'),
      converted: value('converted'),
      closed: value('closed'),
    );
  }
}

class AdmissionDocumentReport {
  final int total;
  final int pending;
  final int verified;
  final int rejected;
  final int reuploadRequired;

  const AdmissionDocumentReport({
    this.total = 0,
    this.pending = 0,
    this.verified = 0,
    this.rejected = 0,
    this.reuploadRequired = 0,
  });

  factory AdmissionDocumentReport.fromJson(Map<String, dynamic> json) {
    int value(String key) =>
        int.tryParse('${json[key] ?? 0}') ?? 0;

    return AdmissionDocumentReport(
      total: value('total'),
      pending: value('pending'),
      verified: value('verified'),
      rejected: value('rejected'),
      reuploadRequired: value('reuploadRequired'),
    );
  }
}

class AdmissionFeeReport {
  final double totalAmount;
  final double collectedAmount;
  final double pendingAmount;
  final double failedAmount;
  final int successfulPayments;
  final int pendingPayments;

  const AdmissionFeeReport({
    this.totalAmount = 0,
    this.collectedAmount = 0,
    this.pendingAmount = 0,
    this.failedAmount = 0,
    this.successfulPayments = 0,
    this.pendingPayments = 0,
  });

  factory AdmissionFeeReport.fromJson(Map<String, dynamic> json) {
    double amount(String key) =>
        double.tryParse('${json[key] ?? 0}') ?? 0;

    int count(String key) =>
        int.tryParse('${json[key] ?? 0}') ?? 0;

    return AdmissionFeeReport(
      totalAmount: amount('totalAmount'),
      collectedAmount: amount('collectedAmount'),
      pendingAmount: amount('pendingAmount'),
      failedAmount: amount('failedAmount'),
      successfulPayments: count('successfulPayments'),
      pendingPayments: count('pendingPayments'),
    );
  }
}

class AdmissionReportsData {
  final AdmissionReportSummary summary;
  final List<AdmissionStatusReport> statuses;
  final List<AdmissionClassReport> classes;
  final AdmissionEnquiryReport enquiries;
  final AdmissionDocumentReport documents;
  final AdmissionFeeReport fees;

  const AdmissionReportsData({
    required this.summary,
    required this.statuses,
    required this.classes,
    required this.enquiries,
    required this.documents,
    required this.fees,
  });
}
