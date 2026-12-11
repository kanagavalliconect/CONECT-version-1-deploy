import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../screens/admission_dashboard_screen.dart';
import 'admission_dashboard_provider.dart';
import '../../data/models/admission_dashboard_model.dart';

final admissionDashboardDataProvider =
    FutureProvider.autoDispose<AdmissionDashboardData>(
  (ref) async {
    final json = await ref.watch(admissionDashboardProvider.future);

    final model = AdmissionDashboardModel.fromJson(json);

    return AdmissionDashboardData(
      totalApplications: model.totalApplications,
      submitted: model.submitted,
      underReview: model.underReview,
      documentsPending: model.documentsPending,
      approved: model.approved,
      rejected: model.rejected,
      admitted: model.admitted,
      totalEnquiries: model.totalEnquiries,
      pendingEvaluations: model.pendingEvaluations,
      upcomingInterviews: model.upcomingInterviews,
      recentApplications: model.recentApplications
          .map(
            (application) => AdmissionRecentApplication(
              id: application.id,
              applicantName: application.applicantName,
              applicationNumber: application.applicationNumber,
              applyingFor: application.applyingFor,
              status: application.status,
              submittedAt: application.submittedAt,
            ),
          )
          .toList(),
    );
  },
);