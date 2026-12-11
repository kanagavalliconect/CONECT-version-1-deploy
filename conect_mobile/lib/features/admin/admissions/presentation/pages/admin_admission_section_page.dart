import 'package:flutter/material.dart';
import 'package:file_saver/file_saver.dart';

import '../../data/admissions_admin_api.dart';
import 'admission_application_details_page.dart';

class AdminAdmissionSectionPage extends StatefulWidget {
  const AdminAdmissionSectionPage({super.key, required this.section});
  final String section;

  @override
  State<AdminAdmissionSectionPage> createState() =>
      _AdminAdmissionSectionPageState();
}

class _AdminAdmissionSectionPageState extends State<AdminAdmissionSectionPage> {
  final _api = AdmissionsAdminApi();
  final _searchController = TextEditingController();
  List<Map<String, dynamic>> _rows = [];
  bool _loading = true;
  bool _working = false;
  String? _error;
  String _status = 'ALL';
  int _page = 1;
  int _totalPages = 1;

  static const _titles = <String, String>{
    'enquiries': 'Admission Enquiries',
    'applications': 'Admission Applications',
    'documents': 'Application Documents',
    'assignments': 'Teacher Assignments',
    'evaluations': 'Evaluations',
    'interviews': 'Interview Schedule',
    'settings': 'Admission Settings',
    'seats': 'Seat Capacity',
    'reports': 'Admission Reports',
  };

  static const _icons = <String, IconData>{
    'enquiries': Icons.contact_phone_outlined,
    'applications': Icons.assignment_outlined,
    'documents': Icons.description_outlined,
    'assignments': Icons.person_add_alt_1_outlined,
    'evaluations': Icons.fact_check_outlined,
    'interviews': Icons.event_available_outlined,
    'settings': Icons.settings_outlined,
    'seats': Icons.event_seat_outlined,
    'reports': Icons.bar_chart_outlined,
  };

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      dynamic response;
      if (widget.section == 'applications') {
        response = await _api.applications(
          search: _searchController.text,
          status: _status,
          page: _page,
        );
      } else if (widget.section == 'enquiries') {
        response = await _api.enquiries(
          search: _searchController.text,
          status: _status,
        );
      } else {
        response = await _api.section(widget.section);
      }
      final parsed = widget.section == 'reports' && response is Map
          ? AdmissionsAdminApi.records(response['rows'])
          : AdmissionsAdminApi.records(
              response,
              keys: const [
                'items',
                'applications',
                'enquiries',
                'data',
                'results',
                'rows'
              ],
            );
      if (widget.section == 'applications' && response is Map) {
        final pagination = response['pagination'];
        final pageCount = pagination is Map
            ? int.tryParse('${pagination['totalPages']}') ?? 1
            : 1;
        if (mounted)
          setState(() => _totalPages = pageCount < 1 ? 1 : pageCount);
      }
      if (mounted) setState(() => _rows = parsed);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _run(Future<dynamic> Function() action, String message) async {
    if (!mounted) return;
    setState(() => _working = true);
    try {
      await action();
      if (mounted) _message(message);
      await _load();
    } catch (error) {
      if (mounted) _message(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _message(String text, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: isError ? Theme.of(context).colorScheme.error : null,
      ));
  }

  List<Map<String, dynamic>> get _visibleRows {
    final q = _searchController.text.trim().toLowerCase();
    if (q.isEmpty ||
        widget.section == 'applications' ||
        widget.section == 'enquiries') {
      return _rows;
    }
    return _rows
        .where((row) => row.values
            .any((value) => value.toString().toLowerCase().contains(q)))
        .toList();
  }

  @override
  Widget build(BuildContext context) {
    final title = _titles[widget.section] ?? 'Admission Management';
    final canCreate = const {'applications', 'enquiries', 'settings', 'seats'}
        .contains(widget.section);
    return Scaffold(
      appBar: AppBar(
        title: Text(title),
        actions: [
          if (widget.section == 'applications' || widget.section == 'enquiries')
            PopupMenuButton<String>(
              tooltip: 'Filter by status',
              initialValue: _status,
              onSelected: (value) {
                setState(() {
                  _status = value;
                  if (widget.section == 'applications') _page = 1;
                });
                _load();
              },
              itemBuilder: (_) => _statusesFor(widget.section)
                  .map((status) => PopupMenuItem(
                      value: status, child: Text(_pretty(status))))
                  .toList(),
              icon: const Icon(Icons.filter_list),
            ),
          IconButton(
              tooltip: 'Refresh',
              onPressed: _load,
              icon: const Icon(Icons.refresh)),
        ],
      ),
      floatingActionButton: canCreate
          ? FloatingActionButton.extended(
              onPressed: _working ? null : _create,
              icon: const Icon(Icons.add),
              label: Text(widget.section == 'applications'
                  ? 'New application'
                  : widget.section == 'enquiries'
                      ? 'New enquiry'
                      : widget.section == 'seats'
                          ? 'Add capacity'
                          : 'New settings'),
            )
          : null,
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _errorView(title)
              : _content(title),
    );
  }

  static List<String> _statusesFor(String section) => section == 'enquiries'
      ? const ['ALL', 'NEW', 'CONTACTED', 'FOLLOW_UP', 'CONVERTED', 'CLOSED']
      : const [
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

  Widget _errorView(String title) => Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.error_outline, size: 46, color: Colors.red),
            const SizedBox(height: 12),
            Text('Unable to load $title',
                style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 8),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Retry')),
          ]),
        ),
      );

  Widget _content(String title) {
    final rows = _visibleRows;
    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
        children: [
          _header(title, rows.length),
          if (widget.section != 'reports' &&
              widget.section != 'settings' &&
              widget.section != 'seats') ...[
            const SizedBox(height: 14),
            TextField(
              controller: _searchController,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) {
                if (widget.section == 'applications') _page = 1;
                _load();
              },
              decoration: InputDecoration(
                hintText: 'Search ${title.toLowerCase()}',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                  icon: const Icon(Icons.search),
                  onPressed: () {
                    if (widget.section == 'applications') _page = 1;
                    _load();
                  },
                ),
                filled: true,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none),
              ),
            ),
          ],
          const SizedBox(height: 16),
          if (_working) const LinearProgressIndicator(),
          if (rows.isEmpty) _empty(title),
          for (final row in rows) _buildRow(row),
          if (widget.section == 'applications') _applicationPagination(),
        ],
      ),
    );
  }

  Widget _header(String title, int count) => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(18),
          gradient: const LinearGradient(
              colors: [Color(0xFF263A75), Color(0xFF4566B0)]),
        ),
        child: Row(children: [
          CircleAvatar(
              backgroundColor: Colors.white24,
              child: Icon(_icons[widget.section] ?? Icons.school_outlined,
                  color: Colors.white)),
          const SizedBox(width: 14),
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                Text(title,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold)),
                const SizedBox(height: 4),
                Text('$count ${count == 1 ? 'record' : 'records'}',
                    style: const TextStyle(color: Colors.white70)),
              ])),
        ]),
      );

  Widget _empty(String title) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 50),
        child: Column(children: [
          Icon(_icons[widget.section] ?? Icons.inbox_outlined,
              size: 48, color: Colors.blueGrey),
          const SizedBox(height: 12),
          Text('No ${title.toLowerCase()} found'),
        ]),
      );

  Widget _buildRow(Map<String, dynamic> row) {
    switch (widget.section) {
      case 'enquiries':
        return _enquiryCard(row);
      case 'applications':
        return _applicationCard(row);
      case 'documents':
        return _recordGroupCard(row, 'documents');
      case 'assignments':
        return _recordGroupCard(row, 'assignments');
      case 'evaluations':
        return _recordGroupCard(row, 'evaluations');
      case 'interviews':
        return _recordGroupCard(row, 'interviews');
      case 'settings':
        return _settingsCard(row);
      case 'seats':
        return _seatCard(row);
      case 'reports':
        return _reportCard(row);
      default:
        return const SizedBox.shrink();
    }
  }

  Widget _applicationCard(Map<String, dynamic> row) {
    final id = row['id']?.toString() ?? '';
    final name = '${row['firstName'] ?? ''} ${row['lastName'] ?? ''}'.trim();
    final status = row['status']?.toString() ?? 'UNKNOWN';
    return Card(
        child: ListTile(
      leading: const CircleAvatar(child: Icon(Icons.person_outline)),
      title: Text(name.isEmpty ? 'Applicant' : name),
      subtitle: Text(
          '${row['applicationNo'] ?? id}  •  ${row['applyingClass'] ?? 'Class not set'}\n${_pretty(status)}'),
      isThreeLine: true,
      trailing: PopupMenuButton<String>(
        tooltip: 'Application actions',
        onSelected: (action) {
          if (action == 'details') {
            Navigator.of(context).push(MaterialPageRoute(
                builder: (_) =>
                    AdmissionApplicationDetailsPage(applicationId: id)));
          } else {
            _run(() => _api.updateApplicationStatus(id, {'status': action}),
                'Application status updated.');
          }
        },
        itemBuilder: (_) => [
          const PopupMenuItem(value: 'details', child: Text('View details')),
          ...const [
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
          ].where((value) => value != status).map((value) => PopupMenuItem(
              value: value, child: Text('Set ${_pretty(value)}'))),
        ],
      ),
      onTap: id.isEmpty
          ? null
          : () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) =>
                  AdmissionApplicationDetailsPage(applicationId: id))),
    ));
  }

  Widget _enquiryCard(Map<String, dynamic> row) {
    final id = row['id']?.toString() ?? '';
    final status = row['status']?.toString() ?? 'NEW';
    return Card(
        child: ListTile(
      leading: const CircleAvatar(child: Icon(Icons.contact_page_outlined)),
      title: Text(row['studentName']?.toString() ?? 'Student enquiry'),
      subtitle: Text(
          '${row['parentName'] ?? 'Parent not listed'}  •  ${row['phone'] ?? ''}\n${row['interestedClass'] ?? 'Class not specified'}  •  ${_pretty(status)}'),
      isThreeLine: true,
      trailing: PopupMenuButton<String>(
        onSelected: (action) {
          if (action == 'convert') {
            _run(() => _api.convertEnquiry(id),
                'Enquiry converted to an application.');
          } else {
            _run(() => _api.updateEnquiry(id, {'status': action}),
                'Enquiry updated.');
          }
        },
        itemBuilder: (_) => [
          ...const ['NEW', 'CONTACTED', 'FOLLOW_UP', 'CLOSED'].map((value) =>
              PopupMenuItem(
                  value: value, child: Text('Set ${_pretty(value)}'))),
          if (row['convertedApplicationId'] == null)
            const PopupMenuItem(
                value: 'convert', child: Text('Convert to application')),
        ],
      ),
    ));
  }

  Widget _recordGroupCard(Map<String, dynamic> group, String kind) {
    final app = group['application'] is Map
        ? Map<String, dynamic>.from(group['application'] as Map)
        : <String, dynamic>{};
    final appId = app['id']?.toString() ?? '';
    final records = group['items'] is List
        ? (group['items'] as List)
            .whereType<Map>()
            .map((e) => Map<String, dynamic>.from(e))
            .toList()
        : <Map<String, dynamic>>[];
    final name = '${app['firstName'] ?? ''} ${app['lastName'] ?? ''}'.trim();
    final actions = <Widget>[];
    if (kind == 'assignments')
      actions.add(TextButton.icon(
          onPressed: () => _assignTeacher(appId),
          icon: const Icon(Icons.person_add_alt_1),
          label: const Text('Assign')));
    if (kind == 'evaluations')
      actions.add(TextButton.icon(
          onPressed: () => _createEvaluation(appId),
          icon: const Icon(Icons.add),
          label: const Text('Add evaluation')));
    if (kind == 'interviews')
      actions.add(TextButton.icon(
          onPressed: () => _scheduleInterview(appId),
          icon: const Icon(Icons.add),
          label: const Text('Schedule')));
    return Card(
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(children: [
            const Icon(Icons.person_outline),
            const SizedBox(width: 9),
            Expanded(
                child: InkWell(
              onTap: appId.isEmpty
                  ? null
                  : () => Navigator.of(context).push(MaterialPageRoute(
                      builder: (_) => AdmissionApplicationDetailsPage(
                          applicationId: appId))),
              child: Text(
                name.isEmpty
                    ? (app['applicationNo']?.toString() ?? 'Application')
                    : name,
                style: const TextStyle(
                    fontWeight: FontWeight.bold,
                    decoration: TextDecoration.underline),
              ),
            )),
            if (actions.isNotEmpty) ...actions,
          ]),
          Text(
              '${app['applicationNo'] ?? ''}  •  ${records.length} ${_titles[kind]?.toLowerCase() ?? kind}',
              style: Theme.of(context).textTheme.bodySmall),
          if (records.isEmpty)
            const Padding(
                padding: EdgeInsets.only(top: 10),
                child: Text('No records yet.')),
          for (final record in records) _nestedRecord(record, appId, kind),
        ]),
      ),
    );
  }

  Widget _nestedRecord(Map<String, dynamic> record, String appId, String kind) {
    final label = kind == 'evaluations'
        ? _pretty(record['type']?.toString() ?? 'Evaluation')
        : kind == 'interviews'
            ? 'Interview${record['assignedTeacher']?['name'] == null ? '' : ' • ${record['assignedTeacher']['name']}'}'
            : record['documentType'] ??
                record['teacher']?['name'] ??
                record['type'] ??
                record['examName'] ??
                'Record';
    final status = record['status']?.toString();
    final subtitle = [
      if (kind == 'interviews') record['scheduledAt'],
      if (kind == 'interviews') record['location'],
      if (kind == 'interviews') record['meetingLink'],
      if (kind == 'interviews' && record['score'] != null)
        'Score ${record['score']}',
      if (kind == 'evaluations') record['teacher']?['name'],
      if (kind == 'evaluations') _pretty(record['decision']?.toString() ?? ''),
      if (kind == 'evaluations' && record['score'] != null)
        'Score ${record['score']}${record['maxScore'] == null ? '' : ' / ${record['maxScore']}'}',
      status,
      record['fileName'],
      record['remarks'],
      record['feedback'],
      record['scheduledAt']
    ]
        .where((value) => value != null && value.toString().isNotEmpty)
        .join('  •  ');
    return ListTile(
      contentPadding: EdgeInsets.zero,
      dense: true,
      title: Text(label.toString()),
      subtitle: subtitle.isEmpty ? null : Text(subtitle),
      onTap: (kind == 'evaluations' || kind == 'interviews') && appId.isNotEmpty
          ? () => Navigator.of(context).push(MaterialPageRoute(
              builder: (_) =>
                  AdmissionApplicationDetailsPage(applicationId: appId)))
          : null,
      trailing: kind == 'documents'
          ? Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: 'Download document',
                onPressed: () => _downloadDocument(appId, record),
                icon: const Icon(Icons.download_outlined),
              ),
              PopupMenuButton<String>(
                tooltip: 'Review document',
                onSelected: (value) => _reviewDocument(record, value),
                itemBuilder: (_) => const [
                  PopupMenuItem(value: 'VERIFIED', child: Text('Verify')),
                  PopupMenuItem(value: 'REJECTED', child: Text('Reject')),
                  PopupMenuItem(
                      value: 'REUPLOAD_REQUIRED',
                      child: Text('Request re-upload')),
                ],
              ),
            ])
          : kind == 'interviews' &&
                  (status == 'SCHEDULED' || status == 'RESCHEDULED')
              ? PopupMenuButton<String>(
                  tooltip: 'Update interview',
                  onSelected: (value) => _updateInterview(appId, record, value),
                  itemBuilder: (_) => const [
                    PopupMenuItem(
                        value: 'COMPLETED', child: Text('Mark completed')),
                    PopupMenuItem(
                        value: 'CANCELLED', child: Text('Cancel interview')),
                  ],
                )
              : null,
    );
  }

  Widget _settingsCard(Map<String, dynamic> row) => Card(
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.settings_outlined)),
          title: Text('Academic year ${row['academicYear'] ?? '—'}'),
          subtitle: Text(
              'Applications ${row['applicationOpen'] == true ? 'open' : 'closed'}  •  Fee ${row['applicationFee'] ?? 0}'),
          trailing: IconButton(
              icon: const Icon(Icons.edit_outlined),
              onPressed: () => _editSettings(row)),
          onTap: () => _editSettings(row),
        ),
      );

  Widget _seatCard(Map<String, dynamic> row) {
    final capacity = _number(row['capacity']);
    final reserved = _number(row['reservedCount']);
    return Card(
        child: ListTile(
      leading: const CircleAvatar(child: Icon(Icons.event_seat_outlined)),
      title: Text(
          '${row['className'] ?? 'Class'}${row['section'] == null ? '' : ' • ${row['section']}'}'),
      subtitle: Text(
          '${row['academicYear'] ?? ''}  •  $reserved / $capacity seats reserved  •  ${capacity - reserved} available'),
      trailing: IconButton(
          tooltip: 'Delete seat row',
          icon: const Icon(Icons.delete_outline),
          onPressed: () => _deleteSeat(row)),
      onTap: () => _editSeat(row),
    ));
  }

  Widget _reportCard(Map<String, dynamic> row) => Card(
        child: ListTile(
          leading: const CircleAvatar(child: Icon(Icons.bar_chart_outlined)),
          title: Text(row['status']?.toString() ??
              row['label']?.toString() ??
              row['title']?.toString() ??
              'Admission statistic'),
          trailing: Text(
              (row['count'] ?? row['total'] ?? row['value'] ?? '').toString(),
              style: Theme.of(context).textTheme.titleLarge),
          subtitle: Text(row.entries
              .where((entry) =>
                  !const {'status', 'label', 'title', 'count', 'total', 'value'}
                      .contains(entry.key) &&
                  entry.value != null)
              .map((entry) => '${entry.key}: ${entry.value}')
              .take(2)
              .join('  •  ')),
        ),
      );

  Future<void> _create() async {
    if (widget.section == 'applications') return _createApplication();
    if (widget.section == 'enquiries') return _createEnquiry();
    if (widget.section == 'settings') return _editSettings(null);
    if (widget.section == 'seats') return _editSeat(null);
  }

  Future<void> _createApplication() async {
    final values = await _fieldsDialog('New admission application', const [
      (key: 'firstName', label: 'First name *', required: true),
      (key: 'lastName', label: 'Last name', required: false),
      (key: 'email', label: 'Email *', required: true),
      (key: 'phone', label: 'Phone *', required: true),
      (key: 'applyingClass', label: 'Applying class *', required: true),
      (key: 'academicYear', label: 'Academic year *', required: true),
      (key: 'guardianName', label: 'Parent/guardian name', required: false),
    ], initial: {
      'academicYear': DateTime.now().year.toString()
    });
    if (values == null) return;
    _page = 1;
    await _run(
      () => _api.createApplication(values),
      'Application created.',
    );
  }

  Widget _applicationPagination() => Padding(
        padding: const EdgeInsets.symmetric(vertical: 12),
        child: Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            OutlinedButton.icon(
              onPressed: _page > 1
                  ? () {
                      setState(() => _page--);
                      _load();
                    }
                  : null,
              icon: const Icon(Icons.chevron_left),
              label: const Text('Previous'),
            ),
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Text('Page $_page of $_totalPages'),
            ),
            OutlinedButton.icon(
              onPressed: _page < _totalPages
                  ? () {
                      setState(() => _page++);
                      _load();
                    }
                  : null,
              icon: const Icon(Icons.chevron_right),
              label: const Text('Next'),
            ),
          ],
        ),
      );

  Future<Map<String, String>?> _fieldsDialog(
    String title,
    List<({String key, String label, bool required})> fields, {
    Map<String, dynamic>? initial,
  }) async {
    final formKey = GlobalKey<FormState>();
    final controllers = <String, TextEditingController>{
      for (final field in fields)
        field.key:
            TextEditingController(text: initial?[field.key]?.toString() ?? ''),
    };
    final result = await showDialog<Map<String, String>>(
      context: context,
      builder: (dialogContext) => AlertDialog(
        title: Text(title),
        content: SizedBox(
          width: 420,
          child: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                for (final field in fields)
                  Padding(
                    padding: const EdgeInsets.only(bottom: 10),
                    child: TextFormField(
                      controller: controllers[field.key],
                      decoration: InputDecoration(
                          labelText: field.label,
                          border: const OutlineInputBorder()),
                      validator: field.required
                          ? (value) => value == null || value.trim().isEmpty
                              ? 'Required'
                              : null
                          : null,
                    ),
                  ),
              ]),
            ),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () {
              if (formKey.currentState!.validate()) {
                Navigator.pop(dialogContext, {
                  for (final entry in controllers.entries)
                    entry.key: entry.value.text.trim()
                });
              }
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );
    for (final controller in controllers.values) {
      controller.dispose();
    }
    return result;
  }

  Future<void> _createEnquiry() async {
    final values = await _fieldsDialog('New admission enquiry', const [
      (key: 'studentName', label: 'Student name *', required: true),
      (key: 'phone', label: 'Phone *', required: true),
      (key: 'academicYear', label: 'Academic year *', required: true),
      (key: 'parentName', label: 'Parent name', required: false),
      (key: 'email', label: 'Email', required: false),
      (key: 'interestedClass', label: 'Interested class', required: false),
      (key: 'source', label: 'Source', required: false),
      (key: 'remarks', label: 'Remarks', required: false),
    ]);
    if (values == null) return;
    await _run(() => _api.createEnquiry(values), 'Enquiry created.');
  }

  Future<void> _downloadDocument(
      String appId, Map<String, dynamic> document) async {
    final documentId = document['id']?.toString();
    if (appId.isEmpty || documentId == null || documentId.isEmpty) {
      return _message('Document information is incomplete.', isError: true);
    }
    setState(() => _working = true);
    try {
      final bytes = await _api.downloadDocument(appId, documentId);
      final originalName = document['fileName']?.toString().trim();
      final fileName = (originalName == null || originalName.isEmpty)
          ? 'admission_document.bin'
          : originalName.split(RegExp(r'[/\\]')).last;
      final dot = fileName.lastIndexOf('.');
      final name = dot > 0 ? fileName.substring(0, dot) : fileName;
      final extension = dot > 0 ? fileName.substring(dot + 1) : 'bin';
      await FileSaver.instance.saveFile(
        name: name.isEmpty ? 'admission_document' : name,
        bytes: bytes,
        fileExtension: extension.isEmpty ? 'bin' : extension,
      );
      if (mounted) _message('Document downloaded.');
    } catch (error) {
      if (mounted) _message(error.toString(), isError: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _reviewDocument(
      Map<String, dynamic> document, String status) async {
    final requiresRemarks = status != 'VERIFIED';
    final remarks = await _fieldsDialog(
        'Review ${document['documentType'] ?? 'document'}', [
      (
        key: 'remarks',
        label: requiresRemarks ? 'Remarks *' : 'Remarks (optional)',
        required: requiresRemarks
      ),
    ]);
    if (remarks == null) return;
    final documentId = document['id']?.toString();
    if (documentId == null || documentId.isEmpty) {
      return _message('Document information is incomplete.', isError: true);
    }
    await _run(
        () => _api.reviewDocument(documentId, {'status': status, ...remarks}),
        'Document ${_pretty(status).toLowerCase()}.');
  }

  Future<List<Map<String, dynamic>>> _teachers() async {
    final data = await _api.teachers();
    return AdmissionsAdminApi.records(data,
        keys: const ['items', 'data', 'teachers']);
  }

  Future<void> _assignTeacher(String applicationId) async {
    if (applicationId.isEmpty) return;
    try {
      final existingAssignments = AdmissionsAdminApi.records(
        await _api.applicationAssignments(applicationId),
      );
      final assignedUserIds = existingAssignments
          .map((assignment) => assignment['teacherId']?.toString())
          .whereType<String>()
          .toSet();
      final teachers = (await _teachers()).where((teacher) {
        final userId = teacher['userId']?.toString();
        return userId != null &&
            userId.isNotEmpty &&
            !assignedUserIds.contains(userId);
      }).toList();
      if (teachers.isEmpty) {
        final message = assignedUserIds.isEmpty
            ? 'No teachers found for this institution.'
            : 'All available teachers are already assigned.';
        return _message(message, isError: true);
      }
      String? selectedId;
      final remarks = TextEditingController();
      final selected = await showDialog<String>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
                  title: const Text('Assign teacher'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    DropdownButtonFormField<String>(
                      initialValue: selectedId,
                      isExpanded: true,
                      decoration: const InputDecoration(
                          labelText: 'Teacher', border: OutlineInputBorder()),
                      items: teachers
                          .map((teacher) => DropdownMenuItem(
                              value: teacher['userId'].toString(),
                              child: Text(teacher['name']?.toString() ??
                                  teacher['email']?.toString() ??
                                  'Teacher')))
                          .toList(),
                      onChanged: (value) =>
                          setDialogState(() => selectedId = value),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                        controller: remarks,
                        decoration: const InputDecoration(
                            labelText: 'Remarks',
                            border: OutlineInputBorder())),
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () {
                          if (selectedId != null)
                            Navigator.pop(dialogContext, selectedId);
                        },
                        child: const Text('Assign')),
                  ],
                )),
      );
      final remarkText = remarks.text.trim();
      remarks.dispose();
      if (selected == null) return;
      await _run(
          () => _api.assignTeacher(applicationId, {
                'teacherId': selected,
                if (remarkText.isNotEmpty) 'remarks': remarkText,
              }),
          'Teacher assigned.');
    } catch (error) {
      _message(error.toString(), isError: true);
    }
  }

  Future<void> _createEvaluation(String applicationId) async {
    if (applicationId.isEmpty) return;
    try {
      final assignments = AdmissionsAdminApi.records(
          await _api.applicationAssignments(applicationId));
      if (assignments.isEmpty)
        return _message(
            'Assign a teacher to this application before adding an evaluation.',
            isError: true);
      String? teacherId = assignments.first['teacherId']?.toString();
      String type = 'ACADEMIC_REVIEW';
      String decision = 'PENDING';
      final fields = await _fieldsDialog('New evaluation', const [
        (key: 'score', label: 'Score', required: false),
        (key: 'maxScore', label: 'Maximum score', required: false),
        (key: 'remarks', label: 'Remarks', required: false),
      ]);
      if (fields == null) return;
      final scoreText = fields['score']?.trim() ?? '';
      final maxScoreText = fields['maxScore']?.trim() ?? '';
      final score = scoreText.isEmpty ? null : num.tryParse(scoreText);
      final maxScore = maxScoreText.isEmpty ? null : num.tryParse(maxScoreText);
      if ((scoreText.isNotEmpty && (score == null || !score.isFinite)) ||
          (maxScoreText.isNotEmpty &&
              (maxScore == null || !maxScore.isFinite))) {
        return _message('Score and maximum score must be valid numbers.',
            isError: true);
      }
      if ((score != null && score < 0) ||
          (maxScore != null && maxScore <= 0) ||
          (score != null && maxScore != null && score > maxScore)) {
        return _message(
            'Enter a non-negative score, a positive maximum, and a score no greater than the maximum.',
            isError: true);
      }
      final teachers = assignments
          .map((row) => row['teacher'] is Map
              ? Map<String, dynamic>.from(row['teacher'] as Map)
              : row)
          .toList();
      final choices = await showDialog<Map<String, String>>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
            builder: (context, setDialogState) => AlertDialog(
                  title: const Text('Evaluation details'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    DropdownButtonFormField<String>(
                        initialValue: teacherId,
                        decoration: const InputDecoration(
                            labelText: 'Assigned teacher'),
                        items: teachers
                            .map((t) => DropdownMenuItem(
                                value: (t['id'] ?? t['teacherId']).toString(),
                                child:
                                    Text(t['name']?.toString() ?? 'Teacher')))
                            .toList(),
                        onChanged: (v) => setDialogState(() => teacherId = v)),
                    DropdownButtonFormField<String>(
                        initialValue: type,
                        decoration:
                            const InputDecoration(labelText: 'Evaluation type'),
                        items: const [
                          'ENTRANCE_TEST',
                          'INTERVIEW',
                          'ACADEMIC_REVIEW'
                        ]
                            .map((v) => DropdownMenuItem(
                                value: v, child: Text(v.replaceAll('_', ' '))))
                            .toList(),
                        onChanged: (v) =>
                            setDialogState(() => type = v ?? type)),
                    DropdownButtonFormField<String>(
                        initialValue: decision,
                        decoration:
                            const InputDecoration(labelText: 'Decision'),
                        items: const [
                          'PENDING',
                          'RECOMMENDED',
                          'NOT_RECOMMENDED',
                          'SELECTED',
                          'REJECTED'
                        ]
                            .map((v) => DropdownMenuItem(
                                value: v, child: Text(v.replaceAll('_', ' '))))
                            .toList(),
                        onChanged: (v) =>
                            setDialogState(() => decision = v ?? decision)),
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dialogContext),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, {
                              'teacherId': teacherId ?? '',
                              'type': type,
                              'decision': decision
                            }),
                        child: const Text('Save'))
                  ],
                )),
      );
      if (choices == null) return;
      final body = <String, dynamic>{
        ...choices,
        if (score != null) 'score': score,
        if (maxScore != null) 'maxScore': maxScore,
        if (fields['remarks']?.trim().isNotEmpty == true)
          'remarks': fields['remarks']!.trim(),
      };
      await _run(() => _api.createEvaluation(applicationId, body),
          'Evaluation saved.');
    } catch (error) {
      _message(error.toString(), isError: true);
    }
  }

  Future<void> _scheduleInterview(String applicationId) async {
    if (applicationId.isEmpty) return;
    try {
      final date = await showDatePicker(
        context: context,
        initialDate: DateTime.now().add(const Duration(days: 1)),
        firstDate: DateTime.now(),
        lastDate: DateTime.now().add(const Duration(days: 730)),
      );
      if (date == null || !mounted) return;
      final time = await showTimePicker(
        context: context,
        initialTime: const TimeOfDay(hour: 10, minute: 0),
      );
      if (time == null || !mounted) return;

      String? assignedTeacherId;
      final assignments = AdmissionsAdminApi.records(
        await _api.applicationAssignments(applicationId),
      );
      if (assignments.isNotEmpty) {
        final selected = await _chooseAssignedTeacher(assignments);
        if (selected == null || !mounted) return;
        if (selected.isNotEmpty) assignedTeacherId = selected;
      }

      final fields = await _fieldsDialog('Interview details', const [
        (key: 'location', label: 'Location', required: false),
        (key: 'meetingLink', label: 'Meeting link', required: false),
      ]);
      if (fields == null) return;
      final scheduledAt = DateTime(
        date.year,
        date.month,
        date.day,
        time.hour,
        time.minute,
      );
      await _run(
        () => _api.scheduleInterview(applicationId, {
          'scheduledAt': scheduledAt.toIso8601String(),
          if (assignedTeacherId != null) 'assignedTeacherId': assignedTeacherId,
          if (fields['location']?.isNotEmpty == true)
            'location': fields['location'],
          if (fields['meetingLink']?.isNotEmpty == true)
            'meetingLink': fields['meetingLink'],
        }),
        'Interview scheduled.',
      );
    } catch (error) {
      if (mounted) _message(error.toString(), isError: true);
    }
  }

  Future<String?> _chooseAssignedTeacher(
    List<Map<String, dynamic>> assignments,
  ) {
    String selected = '';
    return showDialog<String>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Assign interviewer'),
          content: DropdownButtonFormField<String>(
            initialValue: selected,
            isExpanded: true,
            decoration: const InputDecoration(labelText: 'Assigned teacher'),
            items: [
              const DropdownMenuItem(
                  value: '', child: Text('Leave unassigned')),
              ...assignments.map((assignment) {
                final teacher = assignment['teacher'] is Map
                    ? Map<String, dynamic>.from(assignment['teacher'] as Map)
                    : assignment;
                final id =
                    (teacher['id'] ?? assignment['teacherId']).toString();
                return DropdownMenuItem(
                  value: id,
                  child: Text(teacher['name']?.toString() ??
                      teacher['email']?.toString() ??
                      'Teacher'),
                );
              }),
            ],
            onChanged: (value) => setDialogState(() => selected = value ?? ''),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext),
              child: const Text('Cancel'),
            ),
            FilledButton(
              onPressed: () => Navigator.pop(dialogContext, selected),
              child: const Text('Continue'),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _updateInterview(String applicationId,
      Map<String, dynamic> interview, String status) async {
    final values = await _fieldsDialog('Update interview', const [
      (key: 'feedback', label: 'Feedback', required: false),
      (key: 'score', label: 'Score', required: false),
    ]);
    if (values == null) return;
    final scoreText = values['score']?.trim() ?? '';
    final score = scoreText.isEmpty ? null : num.tryParse(scoreText);
    if (scoreText.isNotEmpty && (score == null || !score.isFinite)) {
      return _message('Interview score must be a valid number.', isError: true);
    }
    if (score != null && score < 0) {
      return _message('Interview score cannot be negative.', isError: true);
    }
    await _run(
        () => _api.updateInterview(applicationId, interview['id'].toString(), {
              'status': status,
              if (values['feedback']?.isNotEmpty == true)
                'feedback': values['feedback'],
              if (score != null) 'score': score,
            }),
        'Interview updated.');
  }

  Future<void> _editSettings(Map<String, dynamic>? initial) async {
    final values = await _fieldsDialog(
        'Admission settings',
        [
          (key: 'academicYear', label: 'Academic year *', required: true),
          (key: 'applicationFee', label: 'Application fee', required: false),
          (
            key: 'applicationOpen',
            label: 'Applications open? (true/false)',
            required: false
          ),
          (
            key: 'entranceTestRequired',
            label: 'Entrance test required? (true/false)',
            required: false
          ),
          (
            key: 'interviewRequired',
            label: 'Interview required? (true/false)',
            required: false
          ),
          (
            key: 'startDate',
            label: 'Application start date (optional)',
            required: false
          ),
          (
            key: 'endDate',
            label: 'Application end date (optional)',
            required: false
          ),
        ],
        initial: initial ?? {'academicYear': DateTime.now().year.toString()});
    if (values == null) return;
    final body = <String, dynamic>{'academicYear': values['academicYear']};
    final feeText = values['applicationFee']?.trim() ?? '';
    final fee = feeText.isEmpty ? null : int.tryParse(feeText);
    if (feeText.isNotEmpty && (fee == null || fee < 0)) {
      return _message('Application fee must be a non-negative whole number.',
          isError: true);
    }
    if (fee != null) body['applicationFee'] = fee;
    for (final key in [
      'applicationOpen',
      'entranceTestRequired',
      'interviewRequired'
    ]) {
      if (values[key]?.isNotEmpty == true &&
          values[key] != 'true' &&
          values[key] != 'false') {
        return _message('$key must be true or false.', isError: true);
      }
      if (values[key] == 'true' || values[key] == 'false')
        body[key] = values[key] == 'true';
    }
    for (final key in ['startDate', 'endDate']) {
      final value = values[key];
      if (value?.isNotEmpty == true) body[key] = value;
      if (value?.isEmpty == true && initial?[key] != null) body[key] = null;
    }
    await _run(() => _api.saveSettings(body), 'Admission settings saved.');
  }

  Future<void> _editSeat(Map<String, dynamic>? initial) async {
    final values = await _fieldsDialog(
        'Seat capacity',
        const [
          (key: 'academicYear', label: 'Academic year *', required: true),
          (key: 'className', label: 'Class/course *', required: true),
          (key: 'section', label: 'Section', required: false),
          (key: 'capacity', label: 'Capacity *', required: true),
        ],
        initial: initial ?? {'academicYear': DateTime.now().year.toString()});
    if (values == null) return;
    final capacity = int.tryParse(values['capacity'] ?? '');
    if (capacity == null || capacity < 0)
      return _message('Capacity must be a whole number of 0 or more.',
          isError: true);
    final body = {
      'academicYear': values['academicYear'],
      'className': values['className'],
      'section': values['section']?.isEmpty == true ? null : values['section'],
      'capacity': capacity,
    };
    final seatId = initial?['id']?.toString();
    await _run(
        () => seatId == null || seatId.isEmpty
            ? _api.saveSeat(body)
            : _api.updateSeat(seatId, body),
        'Seat capacity saved.');
  }

  Future<void> _deleteSeat(Map<String, dynamic> seat) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete seat capacity?'),
        content: Text('${seat['className']} • ${seat['academicYear']}'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete'))
        ],
      ),
    );
    if (confirmed == true)
      await _run(() => _api.deleteSeat(seat['id'].toString()),
          'Seat capacity deleted.');
  }

  static num _number(dynamic value) =>
      value is num ? value : num.tryParse('$value') ?? 0;

  static String _pretty(String value) => value
      .replaceAll('_', ' ')
      .toLowerCase()
      .split(' ')
      .map((part) =>
          part.isEmpty ? part : '${part[0].toUpperCase()}${part.substring(1)}')
      .join(' ');
}
