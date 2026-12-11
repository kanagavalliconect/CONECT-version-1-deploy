import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../shared/widgets/app_drawer.dart';
import '../providers/discipline_admin_providers.dart';

class AdminDisciplineReportsPage extends ConsumerStatefulWidget {
  const AdminDisciplineReportsPage({super.key});

  @override
  ConsumerState<AdminDisciplineReportsPage> createState() =>
      _AdminDisciplineReportsPageState();
}

class _AdminDisciplineReportsPageState
    extends ConsumerState<AdminDisciplineReportsPage> {
  final _scaffoldKey = GlobalKey<ScaffoldState>();

  Color get maroon => Theme.of(context).colorScheme.primary;

  @override
  Widget build(BuildContext context) {
    final reportsAsync = ref.watch(adminDisciplineReportsProvider);

    return Scaffold(
      key: _scaffoldKey,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      drawer: const AppDrawer(),
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: maroon,
        foregroundColor: Colors.white,
        leading: IconButton(
          tooltip: 'Open navigation drawer',
          onPressed: () => _scaffoldKey.currentState?.openDrawer(),
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
        ),
        title: const Text(
          'Discipline Management',
          style: const TextStyle(
            fontWeight: FontWeight.w600,
            color: Colors.white,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              ref.invalidate(adminDisciplineReportsProvider);
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: reportsAsync.when(
        loading: () => Center(
          child: CircularProgressIndicator(color: maroon),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Colors.red,
                ),
                const SizedBox(height: 12),
                const Text('Unable to load discipline reports'),
                const SizedBox(height: 12),
                OutlinedButton.icon(
                  onPressed: () {
                    ref.invalidate(adminDisciplineReportsProvider);
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (reports) {
          if (reports.isEmpty) {
            return const Center(
              child: const Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(
                    Icons.fact_check_outlined,
                    size: 60,
                    color: Colors.grey,
                  ),
                  const SizedBox(height: 12),
                  const Text(
                    'No discipline reports found',
                    style: const TextStyle(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ],
              ),
            );
          }

          return _buildReportList(reports);
        },
      ),
    );
  }

  Widget _buildReportList(List<Map<String, dynamic>> reports) {
    if (reports.isEmpty) {
      return const Center(child: const Text('No discipline reports found'));
    }

    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: reports.length,
      itemBuilder: (context, index) {
        final report = reports[index];

        final student = report['student'] is Map
            ? Map<String, dynamic>.from(report['student'])
            : <String, dynamic>{};

        final teacher = report['teacher'] is Map
            ? Map<String, dynamic>.from(report['teacher'])
            : <String, dynamic>{};

        final studentName = student['name'] ??
            student['fullName'] ??
            student['studentName'] ??
            'Student';

        final teacherName = teacher['name'] ?? teacher['fullName'] ?? 'Teacher';

        final photoUrl = (report['photoUrl'] ?? '').toString();

        final reason = (report['reason'] ?? 'Not specified').toString();

        final description = (report['description'] ?? '').toString();

        final remarks = (report['adminRemarks'] ?? '').toString();
        final parentResponseStatus =
            (report['parentResponseStatus'] ?? '').toString();
        final parentResponseMessage =
            (report['parentResponseMessage'] ?? '').toString();
        final parentResponder = report['parentRespondedBy'] is Map
            ? Map<String, dynamic>.from(report['parentRespondedBy'])
            : <String, dynamic>{};

        final status = (report['status'] ?? 'PENDING').toString().toUpperCase();

        final displayStatus =
            status == 'APPROVED' || status == 'PENDING' ? 'SENT' : status;

        return Card(
          color: Colors.white,
          elevation: 2,
          margin: const EdgeInsets.only(bottom: 16),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(14),
          ),
          clipBehavior: Clip.antiAlias,
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Icon(
                      Icons.person_outline,
                      color: maroon,
                    ),
                    const SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        studentName.toString(),
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                        ),
                      ),
                    ),
                    _statusBadge(displayStatus),
                  ],
                ),
                const SizedBox(height: 12),
                _infoRow(
                  Icons.school_outlined,
                  'Reported by',
                  teacherName.toString(),
                ),
                const SizedBox(height: 8),
                _infoRow(
                  Icons.warning_amber_outlined,
                  'Reason',
                  reason,
                ),
                if (description.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _infoRow(
                    Icons.description_outlined,
                    'Description',
                    description,
                  ),
                ],
                const SizedBox(height: 14),
                if (photoUrl.isNotEmpty)
                  ClipRRect(
                    borderRadius: BorderRadius.circular(10),
                    child: Image.network(
                      photoUrl,
                      height: 190,
                      width: double.infinity,
                      fit: BoxFit.cover,
                      errorBuilder: (_, __, ___) {
                        return Container(
                          height: 120,
                          color: Colors.grey.shade200,
                          alignment: Alignment.center,
                          child: const Text('Unable to load photograph'),
                        );
                      },
                    ),
                  )
                else
                  Container(
                    height: 90,
                    width: double.infinity,
                    color: Colors.grey.shade100,
                    alignment: Alignment.center,
                    child: const Text('No photograph attached'),
                  ),
                if (remarks.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _infoRow(
                    Icons.comment_outlined,
                    'Admin remarks',
                    remarks,
                  ),
                ],
                if (parentResponseStatus.isNotEmpty) ...[
                  const SizedBox(height: 12),
                  _infoRow(
                    Icons.mark_chat_read_outlined,
                    'Parent response',
                    '${parentResponder['name'] ?? 'Parent'} · ${parentResponseStatus == 'SOLVED' ? 'Solved' : 'Not solved'}',
                  ),
                ],
                if (parentResponseMessage.isNotEmpty) ...[
                  const SizedBox(height: 8),
                  _infoRow(
                    Icons.chat_bubble_outline_rounded,
                    'Message from parent',
                    parentResponseMessage,
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }

  Widget _statusBadge(String status) {
    final color = switch (status) {
      'APPROVED' || 'SENT' => Colors.green,
      'REJECTED' => Colors.red,
      _ => Colors.orange,
    };

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withValues(alpha: 0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status,
        style: TextStyle(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11,
        ),
      ),
    );
  }

  Widget _infoRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 18, color: Colors.grey.shade700),
        const SizedBox(width: 8),
        Expanded(
          child: RichText(
            text: TextSpan(
              style: const TextStyle(
                color: Colors.black87,
                fontSize: 13,
              ),
              children: [
                TextSpan(
                  text: '$label: ',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
                TextSpan(text: value),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
