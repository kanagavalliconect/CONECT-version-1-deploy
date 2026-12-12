import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';

import '../../admission_routes.dart';
import '../../utils/admission_permissions.dart';

class AdmissionNavigationMenu extends StatelessWidget {
  final AdmissionRole role;

  const AdmissionNavigationMenu({
    super.key,
    required this.role,
  });

  @override
  Widget build(BuildContext context) {
    final items = _itemsForRole(role);

    if (items.isEmpty) {
      return const SizedBox.shrink();
    }

    return ExpansionTile(
      leading: const Icon(Icons.school_outlined),
      title: const Text('Admissions'),
      children: items.map((item) {
        return ListTile(
          leading: Icon(item.icon),
          title: Text(item.title),
          onTap: () {
            context.push(item.route);
          },
        );
      }).toList(),
    );
  }

  List<_AdmissionMenuItem> _itemsForRole(AdmissionRole role) {
    switch (role) {
      case AdmissionRole.admin:
        return [
          _AdmissionMenuItem(
            'Dashboard',
            Icons.dashboard_outlined,
            AdmissionRoutes.adminDashboard,
          ),
          _AdmissionMenuItem(
            'Enquiries',
            Icons.contact_phone_outlined,
            AdmissionRoutes.adminEnquiries,
          ),
          _AdmissionMenuItem(
            'Applications',
            Icons.description_outlined,
            AdmissionRoutes.adminApplications,
          ),
          _AdmissionMenuItem(
            'Payments',
            Icons.payments_outlined,
            AdmissionRoutes.adminPayments,
          ),
          _AdmissionMenuItem(
            'Seat Capacity',
            Icons.event_seat_outlined,
            AdmissionRoutes.adminSeats,
          ),
          _AdmissionMenuItem(
            'Settings',
            Icons.settings_outlined,
            AdmissionRoutes.adminSettings,
          ),
          _AdmissionMenuItem(
            'Reports',
            Icons.analytics_outlined,
            AdmissionRoutes.adminReports,
          ),
        ];

      case AdmissionRole.teacher:
        return [
          _AdmissionMenuItem(
            'My Assignments',
            Icons.assignment_ind_outlined,
            AdmissionRoutes.teacherAssignments,
          ),
          _AdmissionMenuItem(
            'Evaluations',
            Icons.rate_review_outlined,
            AdmissionRoutes.teacherEvaluations,
          ),
          _AdmissionMenuItem(
            'Entrance Exams',
            Icons.quiz_outlined,
            AdmissionRoutes.teacherExams,
          ),
        ];

      case AdmissionRole.student:
        return [
          _AdmissionMenuItem(
            'My Applications',
            Icons.description_outlined,
            AdmissionRoutes.studentApplications,
          ),
          _AdmissionMenuItem(
            'Admission Schedule',
            Icons.calendar_month_outlined,
            AdmissionRoutes.studentSchedule,
          ),
          _AdmissionMenuItem(
            'Admission Payments',
            Icons.payment_outlined,
            AdmissionRoutes.studentPayments,
          ),
        ];

      case AdmissionRole.unknown:
        return [];
    }
  }
}

class _AdmissionMenuItem {
  final String title;
  final IconData icon;
  final String route;

  const _AdmissionMenuItem(
    this.title,
    this.icon,
    this.route,
  );
}
