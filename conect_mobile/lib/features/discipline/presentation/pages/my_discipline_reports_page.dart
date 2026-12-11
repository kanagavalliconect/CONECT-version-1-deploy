import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../shell/presentation/shell_page.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/discipline_providers.dart';
import '../providers/my_discipline_providers.dart';

class MyDisciplineReportsPage extends ConsumerStatefulWidget {
  const MyDisciplineReportsPage({super.key});

  @override
  ConsumerState<MyDisciplineReportsPage> createState() =>
      _MyDisciplineReportsPageState();
}

class _MyDisciplineReportsPageState
    extends ConsumerState<MyDisciplineReportsPage> {
  String _query = '';
  String _dateFilter = 'All';

  bool _matchesDate(dynamic value) {
    if (_dateFilter == 'All') return true;
    final date = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    if (date == null) return _dateFilter == 'Older';
    final cutoff = DateTime.now().subtract(const Duration(days: 30));
    return _dateFilter == 'Last 30 days'
        ? !date.isBefore(cutoff)
        : date.isBefore(cutoff);
  }

  String _readText(dynamic value, [String fallback = 'Not available']) {
    if (value == null || value.toString().trim().isEmpty) {
      return fallback;
    }
    return value.toString();
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'Date unavailable';

    final date = DateTime.tryParse(value.toString());
    if (date == null) return 'Date unavailable';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year}';
  }

  @override
  Widget build(BuildContext context) {
    final reportsAsync = ref.watch(myDisciplineReportsProvider);
    final isParent =
        ref.watch(authProvider).user?.role.toUpperCase() == 'PARENT';

    final maroon = Theme.of(context).colorScheme.primary;

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        automaticallyImplyLeading: false,
        backgroundColor: maroon,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontWeight: FontWeight.w700,
          fontSize: 20,
        ),
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu_rounded),
          onPressed: () {
            ShellPage.shellScaffoldKey.currentState?.openDrawer();
          },
        ),
        title: const Text(
          'Student Discipline Report',
        ),
        elevation: 0,
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(myDisciplineReportsProvider);
          await ref.read(myDisciplineReportsProvider.future);
        },
        child: reportsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: maroon),
          ),
          error: (error, stack) => ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            children: [
              const SizedBox(height: 150),
              const Icon(
                Icons.cloud_off_outlined,
                size: 55,
                color: Colors.grey,
              ),
              const SizedBox(height: 12),
              const Center(
                child: const Text(
                  'Unable to load discipline reports',
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              const SizedBox(height: 8),
              Center(
                child: TextButton(
                  onPressed: () {
                    ref.invalidate(myDisciplineReportsProvider);
                  },
                  child: const Text('Try again'),
                ),
              ),
            ],
          ),
          data: (reports) {
            if (reports.isEmpty) {
              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  const SizedBox(height: 140),
                  const Icon(
                    Icons.verified_user_outlined,
                    size: 65,
                    color: Colors.green,
                  ),
                  const SizedBox(height: 16),
                  const Center(
                    child: const Text(
                      'No discipline reports',
                      style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  const Center(
                    child: const Text(
                      'Discipline reports from your teachers will appear here.',
                      style: const TextStyle(color: Colors.grey),
                    ),
                  ),
                ],
              );
            }

            final query = _query.trim().toLowerCase();
            final filteredReports = reports.where((report) {
              final matchesQuery = query.isEmpty ||
                  [
                    report['reason'],
                    report['description'],
                    report['adminRemarks'],
                    report['parentResponseMessage'],
                    report['createdAt'],
                  ].any((value) =>
                      value?.toString().toLowerCase().contains(query) ?? false);
              return matchesQuery && _matchesDate(report['createdAt']);
            }).toList();

            return ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
                Container(
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Row(
                    children: [
                      CircleAvatar(
                        backgroundColor: const Color(0xFFF1F5F9),
                        child: Icon(
                          Icons.history_edu_outlined,
                          color: maroon,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'Discipline Records',
                              style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 16,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${filteredReports.length} of ${reports.length} report(s)',
                              style: const TextStyle(
                                color: Colors.grey,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  onChanged: (value) => setState(() => _query = value),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search reason or description',
                    prefixIcon: const Icon(Icons.search_rounded),
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear search',
                            onPressed: () => setState(() => _query = ''),
                            icon: const Icon(Icons.close_rounded),
                          ),
                    filled: true,
                    fillColor: Colors.white,
                    contentPadding: const EdgeInsets.symmetric(vertical: 12),
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12),
                      borderSide: BorderSide(color: Colors.grey.shade300),
                    ),
                  ),
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  children: ['All', 'Last 30 days', 'Older'].map((filter) {
                    return ChoiceChip(
                      label: Text(filter),
                      selected: _dateFilter == filter,
                      selectedColor: const Color(0xFFEFF2F6),
                      onSelected: (_) => setState(() => _dateFilter = filter),
                    );
                  }).toList(),
                ),
                if (filteredReports.isEmpty)
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 36),
                    child: Column(
                      children: [
                        const Icon(Icons.search_off_rounded,
                            size: 38, color: Colors.grey),
                        const SizedBox(height: 8),
                        Text('No reports match these filters',
                            style: TextStyle(color: Colors.grey.shade700)),
                      ],
                    ),
                  ),
                const SizedBox(height: 16),
                ...filteredReports.map((report) {
                  final student = report['student'];
                  final teacher = report['teacher'];

                  final studentName = student is Map
                      ? student['name'] ?? student['fullName']
                      : null;

                  final teacherName = teacher is Map
                      ? teacher['name'] ?? teacher['fullName']
                      : null;

                  final photoUrl = report['photoUrl']?.toString();
                  final reason = _readText(report['reason']);
                  final description = _readText(
                    report['description'],
                    'No additional description',
                  );
                  final remarks = _readText(
                    report['adminRemarks'],
                    'No additional remarks',
                  );

                  return Container(
                    margin: const EdgeInsets.only(bottom: 16),
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(
                        color: Colors.grey.shade200,
                      ),
                    ),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Row(
                            children: [
                              const Icon(
                                Icons.check_circle,
                                color: Colors.green,
                                size: 20,
                              ),
                              const SizedBox(width: 8),
                              const Text(
                                'Sent by Teacher',
                                style: const TextStyle(
                                  color: Colors.green,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                _formatDate(report['createdAt']),
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                        if (photoUrl != null && photoUrl.isNotEmpty)
                          ClipRRect(
                            child: Image.network(
                              photoUrl,
                              width: double.infinity,
                              height: 210,
                              fit: BoxFit.cover,
                              errorBuilder: (context, error, stack) {
                                return Container(
                                  height: 150,
                                  color: Colors.grey.shade100,
                                  child: const Center(
                                    child: const Icon(
                                      Icons.broken_image_outlined,
                                      size: 40,
                                      color: Colors.grey,
                                    ),
                                  ),
                                );
                              },
                            ),
                          ),
                        Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'Incident Reason',
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(
                                reason,
                                style: TextStyle(
                                  fontSize: 17,
                                  fontWeight: FontWeight.w700,
                                  color: maroon,
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Description',
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(description),
                              const SizedBox(height: 16),
                              if (studentName != null) ...[
                                const Text(
                                  'Student',
                                  style: const TextStyle(
                                    color: Colors.grey,
                                    fontSize: 12,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(studentName.toString()),
                                const SizedBox(height: 12),
                              ],
                              const Text(
                                'Reported By',
                                style: const TextStyle(
                                  color: Colors.grey,
                                  fontSize: 12,
                                ),
                              ),
                              const SizedBox(height: 5),
                              Text(_readText(teacherName)),
                              const SizedBox(height: 16),
                              Container(
                                width: double.infinity,
                                padding: const EdgeInsets.all(12),
                                decoration: BoxDecoration(
                                  color: const Color(0xFFF1F5F9),
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      'Admin Remarks',
                                      style: TextStyle(
                                        color: maroon,
                                        fontWeight: FontWeight.w700,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Text(remarks),
                                  ],
                                ),
                              ),
                              if (isParent) ...[
                                const SizedBox(height: 16),
                                _ParentDisciplineResponseForm(
                                  key: ValueKey(report['id']),
                                  reportId: report['id'].toString(),
                                  initialStatus: report['parentResponseStatus']
                                      ?.toString(),
                                  initialMessage:
                                      report['parentResponseMessage']
                                              ?.toString() ??
                                          '',
                                ),
                              ],
                            ],
                          ),
                        ),
                      ],
                    ),
                  );
                }),
              ],
            );
          },
        ),
      ),
    );
  }
}

class _ParentDisciplineResponseForm extends ConsumerStatefulWidget {
  const _ParentDisciplineResponseForm({
    super.key,
    required this.reportId,
    required this.initialStatus,
    required this.initialMessage,
  });

  final String reportId;
  final String? initialStatus;
  final String initialMessage;

  @override
  ConsumerState<_ParentDisciplineResponseForm> createState() =>
      _ParentDisciplineResponseFormState();
}

class _ParentDisciplineResponseFormState
    extends ConsumerState<_ParentDisciplineResponseForm> {
  Color get _maroon => Theme.of(context).colorScheme.primary;

  late final TextEditingController _messageController;
  String? _status;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    _status = switch (widget.initialStatus?.toUpperCase()) {
      'SOLVED' => 'SOLVED',
      'NOT_SOLVED' => 'NOT_SOLVED',
      _ => null,
    };
    _messageController = TextEditingController(text: widget.initialMessage);
  }

  @override
  void dispose() {
    _messageController.dispose();
    super.dispose();
  }

  Future<void> _sendResponse() async {
    final message = _messageController.text.trim();
    if (_status == null || message.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: const Text(
              'Choose a status and write a message for school staff.'),
        ),
      );
      return;
    }

    setState(() => _saving = true);
    try {
      await ref.read(disciplineRepositoryProvider).respondToReport(
            reportId: widget.reportId,
            status: _status!,
            message: message,
          );

      ref.invalidate(myDisciplineReportsProvider);
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              const Text('Your response was sent to the teacher and admin.'),
          backgroundColor: _maroon,
        ),
      );
    } catch (error) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Could not send your response. $error'),
          backgroundColor: Colors.red.shade700,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final hasExistingResponse =
        widget.initialStatus != null && widget.initialMessage.trim().isNotEmpty;

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: const Color(0xFFF1F5F9),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFD9DDE3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.forum_outlined, color: _maroon, size: 19),
              const SizedBox(width: 8),
              Text(
                'Your response to school staff',
                style: TextStyle(
                  color: _maroon,
                  fontWeight: FontWeight.w800,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            hasExistingResponse
                ? 'You can update your response any time.'
                : 'Tell the teacher and admin whether this has been resolved.',
            style: const TextStyle(fontSize: 12, color: Colors.black54),
          ),
          const SizedBox(height: 12),
          Wrap(
            spacing: 8,
            children: [
              ChoiceChip(
                avatar: Icon(
                  Icons.check_circle_outline,
                  size: 18,
                  color: _status == 'SOLVED' ? Colors.white : _maroon,
                ),
                label: const Text('Solved'),
                selected: _status == 'SOLVED',
                selectedColor: _maroon,
                labelStyle: TextStyle(
                  color: _status == 'SOLVED' ? Colors.white : _maroon,
                  fontWeight: FontWeight.w700,
                ),
                onSelected:
                    _saving ? null : (_) => setState(() => _status = 'SOLVED'),
              ),
              ChoiceChip(
                avatar: Icon(
                  Icons.info_outline_rounded,
                  size: 18,
                  color: _status == 'NOT_SOLVED' ? Colors.white : _maroon,
                ),
                label: const Text('Not solved'),
                selected: _status == 'NOT_SOLVED',
                selectedColor: _maroon,
                labelStyle: TextStyle(
                  color: _status == 'NOT_SOLVED' ? Colors.white : _maroon,
                  fontWeight: FontWeight.w700,
                ),
                onSelected: _saving
                    ? null
                    : (_) => setState(() => _status = 'NOT_SOLVED'),
              ),
            ],
          ),
          const SizedBox(height: 8),
          TextField(
            controller: _messageController,
            enabled: !_saving,
            maxLines: 4,
            minLines: 2,
            maxLength: 1000,
            decoration: InputDecoration(
              hintText: 'Share your perspective or what steps you have taken…',
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
              ),
              focusedBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(10),
                borderSide: BorderSide(color: _maroon, width: 1.5),
              ),
            ),
          ),
          SizedBox(
            width: double.infinity,
            child: ElevatedButton.icon(
              onPressed: _saving ? null : _sendResponse,
              style: ElevatedButton.styleFrom(
                backgroundColor: _maroon,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(10),
                ),
              ),
              icon: _saving
                  ? const SizedBox(
                      width: 17,
                      height: 17,
                      child: const CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.send_rounded, size: 18),
              label: Text(
                _saving
                    ? 'Sending…'
                    : hasExistingResponse
                        ? 'Update response'
                        : 'Send response',
              ),
            ),
          ),
        ],
      ),
    );
  }
}
