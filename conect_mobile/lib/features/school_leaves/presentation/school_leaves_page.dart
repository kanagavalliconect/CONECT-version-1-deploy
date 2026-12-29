import 'dart:async';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/dio_client.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';

class SchoolLeavesPage extends ConsumerStatefulWidget {
  final String role;
  final bool calendarOnly;
  const SchoolLeavesPage(
      {super.key, required this.role, this.calendarOnly = false});

  @override
  ConsumerState<SchoolLeavesPage> createState() => _SchoolLeavesPageState();
}

class _SchoolLeavesPageState extends ConsumerState<SchoolLeavesPage> {
  static const navy = Color(0xFF0F172A);
  static const page = Color(0xFFF5F7FB);
  final _dio = DioClient.instance.client;
  bool _loading = true, _working = false;
  String? _error;
  String _status = 'ALL', _roleFilter = 'ALL', _search = '', _leaveType = 'ALL';
  String _classFilter = 'ALL',
      _departmentFilter = 'ALL',
      _employeeFilter = 'ALL';
  DateTime? _filterFrom, _filterTo;
  List<dynamic> _requests = [], _policies = [], _balances = [], _children = [];
  Map<String, dynamic> _dashboard = {};
  DateTime _month = DateTime(DateTime.now().year, DateTime.now().month);
  Timer? _searchDebounce;
  bool get _admin => widget.role.toUpperCase() == 'ADMIN';
  String get _applicantRole => widget.role.toUpperCase() == 'PARENT'
      ? 'STUDENT'
      : widget.role.toUpperCase();

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchDebounce?.cancel();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _dio.get('/leaves/dashboard'),
        _dio.get(widget.calendarOnly ? '/leaves/calendar' : '/leaves/requests',
            queryParameters: {
              if (widget.calendarOnly) 'from': _month.toIso8601String(),
              if (widget.calendarOnly)
                'to': DateTime(_month.year, _month.month + 1, 0, 23, 59, 59)
                    .toIso8601String(),
              if (!widget.calendarOnly && _status != 'ALL') 'status': _status,
              if (_admin && _roleFilter != 'ALL') 'applicantRole': _roleFilter,
              if (_admin && _leaveType != 'ALL') 'leaveType': _leaveType,
              if (_admin && _filterFrom != null)
                'from': _filterFrom!.toIso8601String(),
              if (_admin && _filterTo != null)
                'to': _filterTo!.toIso8601String(),
              if (!widget.calendarOnly) 'search': _search.trim(),
            }),
        _dio.get('/leaves/policies'),
        _dio.get('/leaves/balance'),
        if (widget.role.toUpperCase() == 'PARENT')
          _dio.get('/feedback/children'),
      ]);
      if (!mounted) return;
      setState(() {
        _dashboard = Map<String, dynamic>.from(results[0].data as Map);
        _requests = List<dynamic>.from(results[1].data as List);
        _policies = List<dynamic>.from(results[2].data as List);
        _balances = List<dynamic>.from(results[3].data as List);
        if (widget.role.toUpperCase() == 'PARENT')
          _children = List<dynamic>.from(results[4].data as List);
      });
    } on DioException catch (error) {
      if (mounted)
        setState(() => _error = DioClient.handleError(error).toString());
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _apply() async {
    final types = _policies
        .where((item) =>
            item['applicableRole'] == _applicantRole &&
            item['isActive'] == true)
        .toList();
    if (types.isEmpty) {
      _message('Your school has not configured leave types for this role yet.',
          error: true);
      return;
    }
    String leaveType = types.first['leaveType'].toString();
    bool halfDay = false;
    String? childId =
        _children.isNotEmpty ? _children.first['studentId']?.toString() : null;
    DateTime from = DateTime.now(), to = DateTime.now();
    final reason = TextEditingController();
    PlatformFile? document;
    final result = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: const Text('Apply for leave'),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (widget.role.toUpperCase() == 'PARENT')
                      DropdownButtonFormField<String>(
                        value: childId,
                        isExpanded: true,
                        decoration: const InputDecoration(labelText: 'Child'),
                        items: _children
                            .map((child) => DropdownMenuItem<String>(
                                value: child['studentId']?.toString(),
                                child: Text(
                                    '${child['name']} · ${child['class']}')))
                            .toList(),
                        onChanged: (value) => update(() => childId = value),
                      ),
                    DropdownButtonFormField<String>(
                        value: leaveType,
                        decoration:
                            const InputDecoration(labelText: 'Leave type'),
                        items: types
                            .map((item) => DropdownMenuItem<String>(
                                value: item['leaveType'].toString(),
                                child: Text(item['leaveType'].toString())))
                            .toList(),
                        onChanged: (value) =>
                            update(() => leaveType = value ?? leaveType)),
                    const SizedBox(height: 10),
                    Row(children: [
                      Expanded(
                          child: OutlinedButton.icon(
                              onPressed: () async {
                                final date = await _datePicker(from);
                                if (date != null)
                                  update(() {
                                    from = date;
                                    if (to.isBefore(from)) to = from;
                                  });
                              },
                              icon: const Icon(Icons.event_outlined),
                              label: Text('From\n${_date(from)}'))),
                      const SizedBox(width: 8),
                      Expanded(
                          child: OutlinedButton.icon(
                              onPressed: () async {
                                final date = await _datePicker(to);
                                if (date != null) update(() => to = date);
                              },
                              icon: const Icon(Icons.event_available_outlined),
                              label: Text('To\n${_date(to)}')))
                    ]),
                    if (types.any((item) =>
                        item['leaveType'] == leaveType &&
                        item['allowHalfDay'] == true))
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Half-day leave'),
                        value: halfDay,
                        onChanged: (value) => update(() {
                          halfDay = value;
                          if (value) to = from;
                        }),
                      ),
                    Align(
                        alignment: Alignment.centerLeft,
                        child: Text(
                            '${halfDay ? '0.5' : to.difference(from).inDays + 1} calendar day(s)',
                            style: const TextStyle(
                                color: Color(0xFF64748B), fontSize: 12))),
                    const SizedBox(height: 8),
                    TextField(
                        controller: reason,
                        maxLines: 4,
                        decoration: const InputDecoration(
                            labelText: 'Reason', border: OutlineInputBorder())),
                    if (types.any((item) =>
                        item['leaveType'] == leaveType &&
                        item['requiresDocument'] == true)) ...[
                      const SizedBox(height: 8),
                      OutlinedButton.icon(
                          onPressed: () async {
                            final picked = await FilePicker.pickFiles(
                                withData: true,
                                type: FileType.custom,
                                allowedExtensions: [
                                  'pdf',
                                  'jpg',
                                  'jpeg',
                                  'png'
                                ]);
                            if (picked != null && picked.files.isNotEmpty)
                              update(() => document = picked.files.first);
                          },
                          icon: const Icon(Icons.attach_file),
                          label: Text(
                              document?.name ?? 'Attach required document')),
                    ],
                  ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text('Submit request'))
                  ],
                )));
    final message = reason.text.trim();
    reason.dispose();
    if (result != true) return;
    if (message.isEmpty || to.isBefore(from)) {
      _message('Enter a reason and valid leave dates.', error: true);
      return;
    }
    try {
      setState(() => _working = true);
      String? attachmentKey;
      if (document != null) {
        final bytes = document!.bytes;
        if (bytes == null)
          throw Exception(
              'Could not read the selected document. Please choose it again.');
        final form = FormData.fromMap(
            {'file': MultipartFile.fromBytes(bytes, filename: document!.name)});
        final upload = await _dio.post('/leaves/attachments', data: form);
        attachmentKey = upload.data['attachmentKey']?.toString();
      }
      final created = await _dio.post('/leaves', data: {
        'leaveType': leaveType,
        'fromDate': from.toIso8601String(),
        'toDate': to.toIso8601String(),
        'reason': message,
        'halfDay': halfDay,
        if (childId != null) 'studentProfileId': childId,
        if (attachmentKey != null) 'attachmentKey': attachmentKey,
      });
      await _load();
      if (mounted)
        _message(
            'Leave request submitted. Reference: ${created.data['id'] ?? 'created'}');
    } on DioException catch (error) {
      if (mounted)
        _message(DioClient.handleError(error).toString(), error: true);
    } catch (error) {
      if (mounted) _message(error.toString(), error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<DateTime?> _datePicker(DateTime initial) => showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)));

  Future<void> _review(Map<String, dynamic> item, bool approve) async {
    final remarks = TextEditingController();
    final confirmed = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => AlertDialog(
              title: Text(approve ? 'Approve leave?' : 'Reject leave?'),
              content: Column(mainAxisSize: MainAxisSize.min, children: [
                Text(
                    '${item['applicantName']} · ${item['leaveType']} · ${_date(item['fromDate'])} to ${_date(item['toDate'])}'),
                const SizedBox(height: 12),
                TextField(
                    controller: remarks,
                    maxLines: 3,
                    decoration: InputDecoration(
                        labelText: approve
                            ? 'Approval remarks (optional)'
                            : 'Reason for rejection',
                        border: const OutlineInputBorder()))
              ]),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(dialogContext, false),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(dialogContext, true),
                    child: Text(approve ? 'Approve' : 'Reject'))
              ],
            ));
    final note = remarks.text.trim();
    remarks.dispose();
    if (confirmed != true) return;
    if (!approve && note.isEmpty) {
      _message('Add a rejection reason.', error: true);
      return;
    }
    try {
      setState(() => _working = true);
      await _dio.patch(
          '/leaves/${item['id']}/${approve ? 'approve' : 'reject'}',
          data: {'remarks': note});
      await _load();
      if (mounted) _message(approve ? 'Leave approved.' : 'Leave rejected.');
    } on DioException catch (error) {
      if (mounted)
        _message(DioClient.handleError(error).toString(), error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _cancel(Map<String, dynamic> item) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Cancel leave request?'),
                content: const Text(
                    'This will cancel the leave application and reconcile any attendance created by its approval.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Keep request')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Cancel request'))
                ]));
    if (ok != true) return;
    try {
      await _dio.patch('/leaves/${item['id']}/cancel');
      await _load();
    } on DioException catch (error) {
      if (mounted)
        _message(DioClient.handleError(error).toString(), error: true);
    }
  }

  Future<void> _savePolicy([Map<String, dynamic>? current]) async {
    String role = current?['applicableRole']?.toString() ?? 'STUDENT';
    final type =
        TextEditingController(text: current?['leaveType']?.toString() ?? '');
    final max =
        TextEditingController(text: current?['maximumDays']?.toString() ?? '');
    final notice = TextEditingController(
        text: current?['advanceNoticeDays']?.toString() ?? '0');
    bool requiresDocument = current?['requiresDocument'] == true;
    bool markAttendance = current?['markAttendanceOnApproval'] == true;
    bool allowHalfDay = current?['allowHalfDay'] == true;
    bool paidLeave = current?['isPaid'] == true;
    final save = await showDialog<bool>(
        context: context,
        builder: (dialogContext) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: Text(current == null
                      ? 'Add leave policy'
                      : 'Edit leave policy'),
                  content: SingleChildScrollView(
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                    DropdownButtonFormField<String>(
                        value: role,
                        decoration:
                            const InputDecoration(labelText: 'Applies to'),
                        items: const [
                          DropdownMenuItem(
                              value: 'STUDENT', child: Text('Students')),
                          DropdownMenuItem(
                              value: 'TEACHER', child: Text('Teachers')),
                          DropdownMenuItem(value: 'STAFF', child: Text('Staff'))
                        ],
                        onChanged: (value) =>
                            update(() => role = value ?? role)),
                    TextField(
                        controller: type,
                        decoration:
                            const InputDecoration(labelText: 'Leave type')),
                    TextField(
                        controller: max,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Maximum days (blank = no balance)')),
                    TextField(
                        controller: notice,
                        keyboardType: TextInputType.number,
                        decoration: const InputDecoration(
                            labelText: 'Advance notice days')),
                    SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Supporting document required'),
                        value: requiresDocument,
                        onChanged: (value) =>
                            update(() => requiresDocument = value)),
                    if (role != 'STUDENT')
                      SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Paid leave'),
                          value: paidLeave,
                          onChanged: (value) =>
                              update(() => paidLeave = value)),
                    SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Allow half-day leave'),
                        value: allowHalfDay,
                        onChanged: (value) =>
                            update(() => allowHalfDay = value)),
                    SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title:
                            const Text('Mark attendance as leave on approval'),
                        subtitle: const Text(
                            'Creates leave records only where attendance is not already marked.'),
                        value: markAttendance,
                        onChanged: (value) =>
                            update(() => markAttendance = value))
                  ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dialogContext, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dialogContext, true),
                        child: const Text('Save policy'))
                  ],
                )));
    if (save == true) {
      try {
        await _dio.request(
            current == null
                ? '/leaves/policies'
                : '/leaves/policies/${current['id']}',
            data: {
              'applicableRole': role,
              'leaveType': type.text.trim(),
              'maximumDays':
                  max.text.trim().isEmpty ? null : int.tryParse(max.text),
              'advanceNoticeDays': int.tryParse(notice.text) ?? 0,
              'requiresDocument': requiresDocument,
              'isPaid': role == 'STUDENT' ? null : paidLeave,
              'allowHalfDay': allowHalfDay,
              'markAttendanceOnApproval': markAttendance
            },
            options: Options(method: current == null ? 'POST' : 'PATCH'));
        await _load();
      } on DioException catch (error) {
        if (mounted)
          _message(DioClient.handleError(error).toString(), error: true);
      }
    }
    type.dispose();
    max.dispose();
    notice.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: page,
        appBar: AppBar(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          leading: Builder(
              builder: (context) => IconButton(
                  tooltip: 'Open menu',
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(context).openDrawer())),
          title: Text(
              widget.calendarOnly ? 'Leave Calendar' : 'Leave Management',
              style: const TextStyle(fontWeight: FontWeight.w700)),
          actions: [
            const NotificationBell(
                iconColor: Colors.white, buttonColor: Colors.transparent),
            IconButton(
                onPressed: _load,
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh))
          ],
        ),
        drawer: const AppDrawer(),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _errorState()
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                        padding: const EdgeInsets.all(16),
                        children: widget.calendarOnly
                            ? _calendarBody()
                            : _dashboardBody()),
                  ),
        floatingActionButton: _working
            ? const FloatingActionButton(
                onPressed: null,
                child: CircularProgressIndicator(color: Colors.white))
            : (!_admin && !widget.calendarOnly
                ? FloatingActionButton.extended(
                    backgroundColor: navy,
                    foregroundColor: Colors.white,
                    onPressed: _apply,
                    icon: const Icon(Icons.add),
                    label: const Text('Apply Leave'))
                : null),
      );

  List<Widget> _dashboardBody() => [
        if (_admin) ...[
          _stats(),
          const SizedBox(height: 14),
          Row(children: [
            Expanded(
                child: _quickAction(
                    'Leave calendar',
                    Icons.calendar_month_outlined,
                    () =>
                        context.push('/leaves/calendar?role=${widget.role}'))),
            const SizedBox(width: 10),
            Expanded(
                child: _quickAction('Leave policies', Icons.policy_outlined,
                    () => _policiesDialog()))
          ]),
          const SizedBox(height: 14),
          _filters(),
          const SizedBox(height: 14),
        ] else ...[
          _personalSummary(),
          const SizedBox(height: 12),
          if (_balances.isNotEmpty) _balanceCard(),
          const SizedBox(height: 14),
        ],
        _requestList(),
      ];

  List<Widget> _calendarBody() => [
        Card(
            color: Colors.white,
            child: Column(children: [
              Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
                IconButton(
                    onPressed: () {
                      setState(() =>
                          _month = DateTime(_month.year, _month.month - 1));
                      _load();
                    },
                    icon: const Icon(Icons.chevron_left)),
                Text('${_month.month}/${_month.year}',
                    style: const TextStyle(fontWeight: FontWeight.w700)),
                IconButton(
                    onPressed: () {
                      setState(() =>
                          _month = DateTime(_month.year, _month.month + 1));
                      _load();
                    },
                    icon: const Icon(Icons.chevron_right))
              ]),
              CalendarDatePicker(
                  initialDate: _month,
                  firstDate: DateTime(_month.year - 3),
                  lastDate: DateTime(_month.year + 3),
                  onDateChanged: (_) {}),
            ])),
        const SizedBox(height: 12),
        Text('Leave requests this month',
            style: Theme.of(context)
                .textTheme
                .titleMedium
                ?.copyWith(fontWeight: FontWeight.w700)),
        _requestList(),
      ];

  Widget _stats() => GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          childAspectRatio: 1.8,
          crossAxisSpacing: 10,
          mainAxisSpacing: 10,
          children: [
            _stat('Total requests', _dashboard['total'] ?? 0,
                Icons.list_alt_rounded, const Color(0xFF2563EB)),
            _stat('Pending', _dashboard['pending'] ?? 0, Icons.pending_actions,
                const Color(0xFFF59E0B)),
            _stat('Approved', _dashboard['approved'] ?? 0,
                Icons.check_circle_outline, const Color(0xFF16A34A)),
            _stat('Rejected', _dashboard['rejected'] ?? 0,
                Icons.cancel_outlined, const Color(0xFFDC2626)),
            _stat('Students on leave', _dashboard['studentsOnLeaveToday'] ?? 0,
                Icons.school_outlined, const Color(0xFF7C3AED)),
            _stat(
                'Employees on leave',
                _dashboard['employeesOnLeaveToday'] ?? 0,
                Icons.badge_outlined,
                const Color(0xFF0891B2)),
          ]);

  Widget _personalSummary() => Card(
      color: Colors.white,
      child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(children: [
            Expanded(
                child: _smallCount('Total', _dashboard['total'] ?? 0,
                    const Color(0xFF2563EB))),
            Expanded(
                child: _smallCount('Pending', _dashboard['pending'] ?? 0,
                    const Color(0xFFF59E0B))),
            Expanded(
                child: _smallCount('Approved', _dashboard['approved'] ?? 0,
                    const Color(0xFF16A34A))),
            Expanded(
                child: _smallCount('Rejected', _dashboard['rejected'] ?? 0,
                    const Color(0xFFDC2626))),
          ])));

  Widget _smallCount(String title, dynamic value, Color color) =>
      Column(children: [
        Text('$value',
            style: TextStyle(
                fontSize: 19, fontWeight: FontWeight.w800, color: color)),
        Text(title,
            style: const TextStyle(fontSize: 10, color: Color(0xFF64748B)))
      ]);
  Widget _stat(String title, dynamic value, IconData icon, Color color) => Card(
      color: Colors.white,
      child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(children: [
            CircleAvatar(
                backgroundColor: color.withOpacity(.12),
                child: Icon(icon, color: color, size: 19)),
            const SizedBox(width: 9),
            Expanded(
                child: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('$value',
                      style: const TextStyle(
                          fontSize: 21,
                          fontWeight: FontWeight.w800,
                          color: Color(0xFF172033))),
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 11, color: Color(0xFF64748B)))
                ]))
          ])));

  Widget _balanceCard() => Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Leave balance',
                  style: TextStyle(
                      fontWeight: FontWeight.w700, color: Color(0xFF172033))),
              const SizedBox(height: 8),
              ..._balances.map((raw) {
                final item = raw as Map;
                return ListTile(
                  dense: true,
                  contentPadding: EdgeInsets.zero,
                  title: Text(item['leaveType'].toString()),
                  trailing: Text(
                      '${item['remaining']} / ${item['entitlement']} days',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
                );
              }),
            ],
          ),
        ),
      );

  Widget _quickAction(String label, IconData icon, VoidCallback onTap) =>
      InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(15),
          child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(15),
                  border: Border.all(color: const Color(0xFFE3E8F0))),
              child: Row(children: [
                Icon(icon, color: navy),
                const SizedBox(width: 8),
                Expanded(
                    child: Text(label,
                        style: const TextStyle(
                            fontWeight: FontWeight.w700,
                            color: Color(0xFF172033))))
              ])));

  Widget _filters() => Card(
        color: Colors.white,
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(children: [
            TextField(
              decoration: const InputDecoration(
                  prefixIcon: Icon(Icons.search),
                  hintText: 'Search name or ID',
                  border: OutlineInputBorder()),
              onChanged: (value) {
                _search = value;
                _searchDebounce?.cancel();
                _searchDebounce =
                    Timer(const Duration(milliseconds: 350), _load);
              },
            ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _roleFilter,
              decoration: const InputDecoration(labelText: 'Request group'),
              items: const [
                DropdownMenuItem(
                    value: 'ALL', child: Text('Students and employees')),
                DropdownMenuItem(value: 'STUDENT', child: Text('Students')),
                DropdownMenuItem(value: 'TEACHER', child: Text('Teachers')),
                DropdownMenuItem(value: 'STAFF', child: Text('Staff')),
              ],
              onChanged: (value) {
                setState(() => _roleFilter = value ?? 'ALL');
                _load();
              },
            ),
            if (_roleFilter == 'ALL' || _roleFilter == 'STUDENT')
              _dynamicFilter(
                'Class',
                _classFilter,
                _requests
                    .map((item) =>
                        (item['student'] as Map?)?['className']?.toString())
                    .whereType<String>()
                    .where((value) => value.isNotEmpty)
                    .toSet()
                    .toList(),
                (value) => _classFilter = value,
              ),
            if (_roleFilter == 'ALL' ||
                _roleFilter == 'STAFF' ||
                _roleFilter == 'TEACHER')
              _dynamicFilter(
                'Department',
                _departmentFilter,
                _requests
                    .map((item) => item['department']?.toString())
                    .whereType<String>()
                    .where((value) => value.isNotEmpty)
                    .toSet()
                    .toList(),
                (value) => _departmentFilter = value,
              ),
            if (_roleFilter == 'ALL' ||
                _roleFilter == 'STAFF' ||
                _roleFilter == 'TEACHER')
              _dynamicFilter(
                'Employee',
                _employeeFilter,
                _requests
                    .where((item) => item['applicantRole'] != 'STUDENT')
                    .map((item) => item['applicantName']?.toString())
                    .whereType<String>()
                    .where((value) => value.isNotEmpty)
                    .toSet()
                    .toList(),
                (value) => _employeeFilter = value,
              ),
            const SizedBox(height: 8),
            DropdownButtonFormField<String>(
              value: _leaveType,
              decoration: const InputDecoration(labelText: 'Leave type'),
              items: [
                const DropdownMenuItem(
                    value: 'ALL', child: Text('All leave types')),
                ..._policies
                    .map((raw) => raw['leaveType'].toString())
                    .toSet()
                    .map(
                      (value) =>
                          DropdownMenuItem(value: value, child: Text(value)),
                    ),
              ],
              onChanged: (value) {
                setState(() => _leaveType = value ?? 'ALL');
                _load();
              },
            ),
            const SizedBox(height: 6),
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: const Icon(Icons.date_range_outlined),
              title: Text(_filterFrom == null
                  ? 'Filter by date'
                  : '${_date(_filterFrom)} – ${_date(_filterTo)}'),
              trailing: _filterFrom == null
                  ? const Icon(Icons.chevron_right)
                  : IconButton(
                      tooltip: 'Clear date filter',
                      onPressed: () {
                        setState(() {
                          _filterFrom = null;
                          _filterTo = null;
                        });
                        _load();
                      },
                      icon: const Icon(Icons.close),
                    ),
              onTap: () async {
                final range = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(DateTime.now().year - 5),
                  lastDate: DateTime(DateTime.now().year + 2),
                  initialDateRange: _filterFrom != null && _filterTo != null
                      ? DateTimeRange(start: _filterFrom!, end: _filterTo!)
                      : null,
                );
                if (range != null) {
                  setState(() {
                    _filterFrom = range.start;
                    _filterTo = range.end;
                  });
                  _load();
                }
              },
            ),
            const SizedBox(height: 8),
            _statusTabs(),
          ]),
        ),
      );

  Widget _statusTabs() => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
          children: ['ALL', 'PENDING', 'APPROVED', 'REJECTED']
              .map((value) => Padding(
                  padding: const EdgeInsets.only(right: 7),
                  child: ChoiceChip(
                      label: Text(value == 'ALL'
                          ? 'All Requests'
                          : value[0] + value.substring(1).toLowerCase()),
                      selected: _status == value,
                      onSelected: (_) {
                        setState(() => _status = value);
                        _load();
                      })))
              .toList()));

  List<Map<String, dynamic>> get _visibleRequests => _requests
          .map((raw) => Map<String, dynamic>.from(raw as Map))
          .where((item) {
        final student = item['student'] as Map?;
        return (_classFilter == 'ALL' ||
                student?['className'] == _classFilter) &&
            (_departmentFilter == 'ALL' ||
                item['department'] == _departmentFilter) &&
            (_employeeFilter == 'ALL' ||
                item['applicantName'] == _employeeFilter);
      }).toList();

  Widget _dynamicFilter(String label, String value, List<String> values,
          ValueChanged<String> setValue) =>
      Padding(
        padding: const EdgeInsets.only(top: 8),
        child: DropdownButtonFormField<String>(
          value: values.contains(value) ? value : 'ALL',
          decoration: InputDecoration(labelText: label),
          items: [
            DropdownMenuItem(value: 'ALL', child: Text('All $label')),
            ...values.map(
                (entry) => DropdownMenuItem(value: entry, child: Text(entry))),
          ],
          onChanged: (next) {
            setState(() => setValue(next ?? 'ALL'));
          },
        ),
      );

  Widget _requestList() => _visibleRequests.isEmpty
      ? _empty()
      : Column(children: _visibleRequests.map(_requestCard).toList());

  Widget _requestCard(Map<String, dynamic> item) {
    final student = item['student'] as Map?;
    final status = item['status']?.toString() ?? 'PENDING';
    final isStudent = item['applicantRole'] == 'STUDENT';
    final history = item['auditHistory'] as List? ?? const [];
    final canCancel = !_admin && ['PENDING', 'APPROVED'].contains(status);
    return Card(
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 10),
        child: Padding(
            padding: const EdgeInsets.all(14),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text(item['leaveType']?.toString() ?? 'Leave',
                        style: const TextStyle(
                            fontSize: 16,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF172033)))),
                _badge(status)
              ]),
              const SizedBox(height: 7),
              Text(
                  '${item['applicantName'] ?? 'Applicant'} · ${isStudent ? 'Student' : item['applicantRole']}',
                  style: const TextStyle(
                      fontWeight: FontWeight.w700, color: Color(0xFF334155))),
              if (isStudent)
                Text(
                    'ID ${student?['admissionNo'] ?? '—'} · Class ${student?['className'] ?? '—'} · Section ${student?['section'] ?? '—'} · Roll ${student?['rollNo'] ?? '—'}',
                    style:
                        const TextStyle(fontSize: 12, color: Color(0xFF64748B)))
              else
                Text(
                    'Employee ${item['employeeNo'] ?? '—'} · ${item['designation'] ?? 'Teacher'} · ${item['department'] ?? 'School'}',
                    style: const TextStyle(
                        fontSize: 12, color: Color(0xFF64748B))),
              const SizedBox(height: 8),
              Wrap(spacing: 8, runSpacing: 6, children: [
                _pill(Icons.date_range,
                    '${_date(item['fromDate'])} – ${_date(item['toDate'])}'),
                _pill(Icons.timelapse, '${item['totalDays']} day(s)'),
                _pill(Icons.schedule, 'Applied ${_date(item['createdAt'])}')
              ]),
              const SizedBox(height: 8),
              Text(item['reason']?.toString() ?? '',
                  style: const TextStyle(color: Color(0xFF334155))),
              if ((item['approvalRemarks'] ?? item['rejectionRemarks']) != null)
                Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                        'Admin remarks: ${item['approvalRemarks'] ?? item['rejectionRemarks']}',
                        style: const TextStyle(
                            color: Color(0xFF64748B), fontSize: 12))),
              if (history.isNotEmpty)
                Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text(
                        'History: ${history.map((entry) => '${entry['action']} · ${_date(entry['createdAt'])}').join('  →  ')}',
                        style: const TextStyle(
                            color: Color(0xFF64748B), fontSize: 11))),
              if (item['attachmentUrl'] != null)
                Align(
                    alignment: Alignment.centerLeft,
                    child: TextButton.icon(
                        onPressed: () =>
                            _openAttachment(item['attachmentUrl'].toString()),
                        icon: const Icon(Icons.attach_file),
                        label: const Text('View supporting document'))),
              if ((_admin && status == 'PENDING') || canCancel) ...[
                const SizedBox(height: 7),
                Wrap(spacing: 8, children: [
                  if (_admin && status == 'PENDING')
                    OutlinedButton.icon(
                        onPressed: _working ? null : () => _review(item, false),
                        icon: const Icon(Icons.close),
                        label: const Text('Reject')),
                  if (_admin && status == 'PENDING')
                    FilledButton.icon(
                        style: FilledButton.styleFrom(backgroundColor: navy),
                        onPressed: _working ? null : () => _review(item, true),
                        icon: const Icon(Icons.check),
                        label: const Text('Approve')),
                  if (canCancel)
                    OutlinedButton.icon(
                        onPressed: () => _cancel(item),
                        icon: const Icon(Icons.cancel_outlined),
                        label: const Text('Cancel pending leave'))
                ])
              ],
            ])));
  }

  Widget _pill(IconData icon, String text) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: const Color(0xFF64748B)),
        const SizedBox(width: 4),
        Text(text,
            style: const TextStyle(fontSize: 11, color: Color(0xFF475569)))
      ]));
  Widget _badge(String status) {
    final color = status == 'APPROVED'
        ? const Color(0xFF16A34A)
        : status == 'REJECTED'
            ? const Color(0xFFDC2626)
            : status == 'CANCELLED'
                ? const Color(0xFF64748B)
                : const Color(0xFFF59E0B);
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
        decoration: BoxDecoration(
            color: color.withOpacity(.12),
            borderRadius: BorderRadius.circular(20)),
        child: Text(status,
            style: TextStyle(
                color: color, fontSize: 10, fontWeight: FontWeight.w800)));
  }

  Widget _empty() => Container(
      padding: const EdgeInsets.all(26),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: const Column(children: [
        Icon(Icons.event_busy_outlined, size: 40, color: Color(0xFF94A3B8)),
        SizedBox(height: 7),
        Text('No leave requests found.',
            style: TextStyle(color: Color(0xFF64748B)))
      ]));
  Widget _errorState() => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.cloud_off_outlined, size: 42),
        const SizedBox(height: 10),
        Text(_error!, textAlign: TextAlign.center),
        const SizedBox(height: 10),
        FilledButton(onPressed: _load, child: const Text('Retry'))
      ]));

  Future<void> _policiesDialog() async {
    await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
            child: Padding(
                padding: const EdgeInsets.all(16),
                child: SizedBox(
                    height: MediaQuery.of(context).size.height * .72,
                    child: Column(children: [
                      Row(children: [
                        const Expanded(
                            child: Text('Leave policies',
                                style: TextStyle(
                                    fontSize: 18,
                                    fontWeight: FontWeight.w800))),
                        IconButton(
                            onPressed: () {
                              Navigator.pop(context);
                              _savePolicy();
                            },
                            icon: const Icon(Icons.add_circle_outline))
                      ]),
                      Expanded(
                          child: _policies.isEmpty
                              ? const Center(
                                  child: Text(
                                      'No leave policies configured. Add one to allow applications.'))
                              : ListView(
                                  children: _policies.map((raw) {
                                  final policy =
                                      Map<String, dynamic>.from(raw as Map);
                                  return ListTile(
                                      leading:
                                          const Icon(Icons.policy_outlined),
                                      title: Text(
                                          '${policy['leaveType']} · ${policy['applicableRole']}'),
                                      subtitle: Text(
                                          'Maximum ${policy['maximumDays'] ?? 'not set'} days · Advance notice ${policy['advanceNoticeDays']} day(s)'),
                                      trailing: IconButton(
                                          onPressed: () {
                                            Navigator.pop(context);
                                            _savePolicy(policy);
                                          },
                                          icon:
                                              const Icon(Icons.edit_outlined)));
                                }).toList()))
                    ])))));
  }

  String _date(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '')?.toLocal();
    return date == null
        ? '—'
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Future<void> _openAttachment(String raw) async {
    final uri = Uri.tryParse(raw);
    if (uri == null ||
        !await launchUrl(uri, mode: LaunchMode.externalApplication))
      _message('Could not open the supporting document.', error: true);
  }

  void _message(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: error ? const Color(0xFFDC2626) : navy));
  }
}
