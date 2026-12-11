import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_dashboard_screen_provider.dart';
import 'admission_dashboard_screen.dart';

class AdmissionDashboardContainer extends ConsumerWidget {
  final String role;

  final VoidCallback? onEnquiriesTap;
  final VoidCallback? onApplicationsTap;
  final VoidCallback? onDocumentsTap;
  final VoidCallback? onAssignmentsTap;
  final VoidCallback? onEvaluationsTap;
  final VoidCallback? onInterviewsTap;
  final VoidCallback? onSettingsTap;
  final VoidCallback? onSeatsTap;
  final VoidCallback? onReportsTap;

  final ValueChanged<String>? onApplicationTap;

  const AdmissionDashboardContainer({
    super.key,
    required this.role,
    this.onEnquiriesTap,
    this.onApplicationsTap,
    this.onDocumentsTap,
    this.onAssignmentsTap,
    this.onEvaluationsTap,
    this.onInterviewsTap,
    this.onSettingsTap,
    this.onSeatsTap,
    this.onReportsTap,
    this.onApplicationTap,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final dashboard = ref.watch(admissionDashboardDataProvider);

    return dashboard.when(
      loading: () => const Scaffold(
        body: Center(
          child: CircularProgressIndicator(),
        ),
      ),
      error: (error, stackTrace) => Scaffold(
        body: Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 48,
                  color: Colors.grey,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Unable to load admission dashboard',
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    color: Colors.grey,
                    fontSize: 12,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton(
                  onPressed: () {
                    ref.invalidate(admissionDashboardProvider);
                    ref.invalidate(admissionDashboardDataProvider);
                  },
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
      ),
      data: (data) => AdmissionDashboardScreen(
        role: role,
        loadDashboard: () async {
          ref.invalidate(admissionDashboardProvider);
          return ref.read(admissionDashboardDataProvider.future);
        },
        onEnquiriesTap: onEnquiriesTap,
        onApplicationsTap: onApplicationsTap,
        onDocumentsTap: onDocumentsTap,
        onAssignmentsTap: onAssignmentsTap,
        onEvaluationsTap: onEvaluationsTap,
        onInterviewsTap: onInterviewsTap,
        onSettingsTap: onSettingsTap,
        onSeatsTap: onSeatsTap,
        onReportsTap: onReportsTap,
        onApplicationTap: onApplicationTap,
      ),
    );
  }
}