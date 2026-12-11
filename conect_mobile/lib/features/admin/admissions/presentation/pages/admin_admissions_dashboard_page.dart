import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../providers/admin_admissions_provider.dart';
import 'admission_application_details_page.dart';

class AdminAdmissionsDashboardPage extends ConsumerStatefulWidget {
  const AdminAdmissionsDashboardPage({super.key});

  @override
  ConsumerState<AdminAdmissionsDashboardPage> createState() =>
      _AdminAdmissionsDashboardPageState();
}

class _AdminAdmissionsDashboardPageState
    extends ConsumerState<AdminAdmissionsDashboardPage> {
  final TextEditingController _searchController = TextEditingController();

  String _selectedStatus = 'ALL';

  static const List<String> _statuses = [
    'ALL',
    'DRAFT',
    'SUBMITTED',
    'UNDER_REVIEW',
    'DOCUMENTS_PENDING',
    'DOCUMENTS_VERIFIED',
    'ENTRANCE_TEST_SCHEDULED',
    'INTERVIEW_SCHEDULED',
    'SELECTED',
    'WAITLISTED',
    'REJECTED',
    'APPROVED',
    'FEE_PENDING',
    'ADMITTED',
  ];

  AdminAdmissionsFilter get _filters => AdminAdmissionsFilter(
        status: _selectedStatus == 'ALL' ? null : _selectedStatus,
        search: _searchController.text.trim().isEmpty
            ? null
            : _searchController.text.trim(),
      );

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _refresh() {
    ref.invalidate(adminAdmissionsProvider(_filters));
  }

  @override
  Widget build(BuildContext context) {
    final applicationsAsync = ref.watch(
      adminAdmissionsProvider(_filters),
    );

    return Scaffold(
      backgroundColor: const Color(0xFFF5F6FA),
      appBar: AppBar(
        title: const Text(
          'Admission Management',
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: Colors.white,
          ),
        ),
        backgroundColor: const Color(0xFF263A75),
        iconTheme: const IconThemeData(color: Colors.white),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: applicationsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => _buildError(error),
        data: (response) {
          final applications = _extractApplications(response);

          return RefreshIndicator(
            onRefresh: () async {
              await ref
                  .refresh(
                    adminAdmissionsProvider(_filters).future,
                  )
                  .then((_) {});
            },
            child: _buildContent(applications),
          );
        },
      ),
    );
  }

  Widget _buildError(Object error) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(
              Icons.error_outline,
              color: Colors.red,
              size: 48,
            ),
            const SizedBox(height: 12),
            const Text(
              'Unable to load admissions',
              style: TextStyle(
                fontSize: 18,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 8),
            Text(
              error.toString(),
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 16),
            ElevatedButton.icon(
              onPressed: _refresh,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry'),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> _extractApplications(dynamic response) {
    dynamic data = response;

    if (data is Map) {
      data = data['applications'] ??
          data['data'] ??
          data['items'] ??
          data['results'] ??
          [];
    }

    if (data is! List) return [];

    return data
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();
  }

  Widget _buildContent(List<Map<String, dynamic>> applications) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _buildWelcomeCard(),
        const SizedBox(height: 20),
        _buildStatistics(applications),
        const SizedBox(height: 24),
        const Text(
          'Applications',
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
          ),
        ),
        const SizedBox(height: 14),
        _buildSearch(),
        const SizedBox(height: 12),
        _buildStatusFilter(),
        const SizedBox(height: 16),
        if (applications.isEmpty)
          _buildEmptyState()
        else
          ...applications.map(_buildApplicationCard),
      ],
    );
  }

  Widget _buildWelcomeCard() {
    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [
            Color(0xFF263A75),
            Color(0xFF4566B0),
          ],
        ),
        borderRadius: BorderRadius.circular(18),
      ),
      child: const Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            'Admission Dashboard',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 14,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Manage Student Applications',
            style: TextStyle(
              color: Colors.white,
              fontSize: 21,
              fontWeight: FontWeight.bold,
            ),
          ),
          SizedBox(height: 8),
          Text(
            'Track, review and manage admission applications.',
            style: TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildStatistics(List<Map<String, dynamic>> applications) {
    int count(String status) {
      return applications.where((application) {
        return application['status']?.toString().toUpperCase() == status;
      }).length;
    }

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      crossAxisSpacing: 12,
      mainAxisSpacing: 12,
      childAspectRatio: 1.65,
      children: [
        _statCard(
          'Total Applications',
          applications.length.toString(),
          Icons.people_alt_outlined,
          const Color(0xFF4566B0),
        ),
        _statCard(
          'Under Review',
          count('UNDER_REVIEW').toString(),
          Icons.pending_actions,
          Colors.orange,
        ),
        _statCard(
          'Approved',
          count('APPROVED').toString(),
          Icons.check_circle_outline,
          Colors.green,
        ),
        _statCard(
          'Admitted',
          count('ADMITTED').toString(),
          Icons.school_outlined,
          Colors.purple,
        ),
      ],
    );
  }

  Widget _statCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return Container(
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(15),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Icon(icon, color: color, size: 25),
          Text(
            value,
            style: const TextStyle(
              fontSize: 23,
              fontWeight: FontWeight.bold,
            ),
          ),
          Text(
            title,
            style: const TextStyle(
              color: Colors.black54,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearch() {
    return TextField(
      controller: _searchController,
      onSubmitted: (_) {
        setState(() {});
      },
      decoration: InputDecoration(
        hintText: 'Search applicant or application number',
        prefixIcon: const Icon(Icons.search),
        suffixIcon: IconButton(
          icon: const Icon(Icons.search),
          onPressed: () => setState(() {}),
        ),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
    );
  }

  Widget _buildStatusFilter() {
    return DropdownButtonFormField<String>(
      value: _selectedStatus,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Filter by status',
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
      ),
      items: _statuses.map((status) {
        return DropdownMenuItem(
          value: status,
          child: Text(
            status == 'ALL' ? 'All Applications' : _formatStatus(status),
          ),
        );
      }).toList(),
      onChanged: (value) {
        if (value == null) return;
        setState(() => _selectedStatus = value);
      },
    );
  }

  Widget _buildApplicationCard(Map<String, dynamic> application) {
    final id = application['id']?.toString() ?? '';
    final name = [
      application['firstName'],
      application['lastName'],
    ]
        .where((value) => value != null && value.toString().trim().isNotEmpty)
        .join(' ');

    final status = application['status']?.toString().toUpperCase() ?? 'UNKNOWN';

    final applicationNo =
        application['applicationNo']?.toString() ?? 'Not assigned';

    final email = application['email']?.toString() ?? '';
    final phone = application['phone']?.toString() ?? '';
    final applyingClass = application['applyingClass']?.toString() ?? '';

    final statusColor = _statusColor(status);

    return Card(
      color: Colors.white,
      elevation: 1,
      margin: const EdgeInsets.only(bottom: 12),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
      ),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: id.isEmpty
            ? null
            : () {
                Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AdmissionApplicationDetailsPage(
                      applicationId: id,
                    ),
                  ),
                ).then((_) => _refresh());
              },
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      name.isEmpty ? 'Applicant' : name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  _statusBadge(status, statusColor),
                ],
              ),
              const SizedBox(height: 12),
              _detailRow('Application No.', applicationNo),
              if (email.isNotEmpty) _detailRow('Email', email),
              if (phone.isNotEmpty) _detailRow('Phone', phone),
              if (applyingClass.isNotEmpty)
                _detailRow('Applying Class', applyingClass),
              const Divider(height: 22),
              const Row(
                mainAxisAlignment: MainAxisAlignment.end,
                children: [
                  Text(
                    'View Details',
                    style: TextStyle(
                      color: Color(0xFF263A75),
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  SizedBox(width: 5),
                  Icon(
                    Icons.arrow_forward,
                    color: Color(0xFF263A75),
                    size: 18,
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _detailRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 7),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          SizedBox(
            width: 112,
            child: Text(
              label,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 12,
              ),
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 13,
                fontWeight: FontWeight.w500,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _statusBadge(String status, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 10,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.10),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        _formatStatus(status),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'APPROVED':
      case 'ADMITTED':
      case 'DOCUMENTS_VERIFIED':
        return Colors.green;
      case 'REJECTED':
        return Colors.red;
      case 'UNDER_REVIEW':
      case 'DOCUMENTS_PENDING':
      case 'FEE_PENDING':
      case 'WAITLISTED':
        return Colors.orange;
      case 'SELECTED':
        return Colors.teal;
      default:
        return Colors.blueGrey;
    }
  }

  String _formatStatus(String status) {
    return status
        .replaceAll('_', ' ')
        .toLowerCase()
        .split(' ')
        .map((word) => word.isEmpty
            ? word
            : '${word[0].toUpperCase()}${word.substring(1)}')
        .join(' ');
  }

  Widget _buildEmptyState() {
    return const Padding(
      padding: EdgeInsets.all(35),
      child: Column(
        children: [
          Icon(
            Icons.inbox_outlined,
            size: 55,
            color: Colors.grey,
          ),
          SizedBox(height: 12),
          Text(
            'No admission applications found',
            style: TextStyle(
              fontWeight: FontWeight.bold,
              fontSize: 16,
            ),
          ),
          SizedBox(height: 6),
          Text(
            'Try changing your search or status filter.',
            textAlign: TextAlign.center,
            style: TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
