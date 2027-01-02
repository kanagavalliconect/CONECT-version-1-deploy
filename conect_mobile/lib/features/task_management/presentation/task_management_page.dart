import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../core/network/dio_client.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';

class TaskManagementPage extends StatefulWidget {
  const TaskManagementPage({super.key, required this.role});
  final String role;
  @override
  State<TaskManagementPage> createState() => _TaskManagementPageState();
}

class _TaskManagementPageState extends State<TaskManagementPage> {
  static const navy = Color(0xFF0F172A),
      ink = Color(0xFF172033),
      muted = Color(0xFF64748B),
      line = Color(0xFFE2E8F0),
      blue = Color(0xFF2563EB),
      green = Color(0xFF16A34A),
      amber = Color(0xFFF59E0B),
      red = Color(0xFFDC2626),
      bg = Color(0xFFF8FAFC);
  final _dio = DioClient.instance.client;
  final _search = TextEditingController();
  Timer? _poll;
  bool _loading = true, _busy = false;
  int _page = 1, _pages = 1;
  String? _error;
  String _status = 'ALL', _priority = 'ALL', _category = 'ALL', _view = 'List';
  DateTime? _dateFrom, _dateTo;
  String? _selectedChild;
  Map<String, dynamic> _dashboard = {}, _recipients = {};
  List<dynamic> _tasks = [], _children = [], _templates = [];
  bool get _admin => widget.role.toUpperCase() == 'ADMIN';
  bool get _teacher => widget.role.toUpperCase() == 'TEACHER';
  bool get _parent => widget.role.toUpperCase() == 'PARENT';

  @override
  void initState() {
    super.initState();
    _load();
    _poll = Timer.periodic(
        const Duration(seconds: 30), (_) => _load(showLoading: false));
  }

  @override
  void dispose() {
    _poll?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load({bool showLoading = true, bool append = false}) async {
    if (showLoading && mounted)
      setState(() {
        _loading = true;
        _error = null;
      });
    try {
      final results = await Future.wait([
        _dio.get('/tasks/dashboard'),
        _dio.get('/tasks', queryParameters: {
          'limit': 100,
          'page': _page,
          if (_status != 'ALL' &&
              _status != 'OVERDUE' &&
              _status != 'DUE_TODAY')
            'status': _status,
          if (_priority != 'ALL') 'priority': _priority,
          if (_category != 'ALL') 'category': _category,
          if (_dateFrom != null) 'from': _dateParameter(_dateFrom!),
          if (_dateTo != null) 'to': _dateParameter(_dateTo!),
          if (_search.text.trim().isNotEmpty) 'search': _search.text.trim(),
        }),
        if (_admin || _teacher) _dio.get('/tasks/recipients'),
        if (_parent) _dio.get('/tasks/children'),
      ]);
      if (!mounted) return;
      List<dynamic> templates = [];
      if (_admin || _teacher) {
        try {
          final response = await _dio.get('/tasks/templates');
          templates = (response.data as List?) ?? [];
        } on DioException {
          templates = [];
        }
      }
      setState(() {
        _dashboard = Map<String, dynamic>.from(results[0].data as Map);
        final list = results[1].data;
        final items = list is Map
            ? (list['items'] as List? ?? [])
            : (list as List? ?? []);
        _tasks = append ? [..._tasks, ...items] : items;
        _pages = list is Map ? (list['pages'] as int? ?? 1) : 1;
        var index = 2;
        if (_admin || _teacher)
          _recipients = Map<String, dynamic>.from(results[index++].data as Map);
        _templates = templates;
        if (_parent) {
          _children = (results[index].data as List? ?? [])
              .map((item) => item['child'])
              .whereType<Map>()
              .toList();
          if (_selectedChild == null && _children.isNotEmpty)
            _selectedChild = '${_children.first['id']}';
        }
        _loading = false;
        _error = null;
      });
    } on DioException catch (error) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = DioClient.handleError(error).toString();
        });
    } catch (error) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = '$error';
        });
    }
  }

  Future<void> _action(Future<dynamic> Function() run, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await run();
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(success)));
      await _load(showLoading: false);
    } on DioException catch (error) {
      if (mounted) _toast(DioClient.handleError(error).toString());
    } catch (error) {
      if (mounted) _toast('$error');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: bg,
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        elevation: 0,
        title: const Text('Task Management',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
        actions: const [NotificationBell(), SizedBox(width: 10)],
      ),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? Center(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text(_error!, textAlign: TextAlign.center),
                  const SizedBox(height: 12),
                  FilledButton(onPressed: _load, child: const Text('Try again'))
                ]))
              : RefreshIndicator(
                  onRefresh: () => _load(showLoading: false),
                  child: ListView(
                      padding: EdgeInsets.symmetric(
                          horizontal: width < 600 ? 14 : 28, vertical: 18),
                      children: [
                        _intro(width),
                        if (_parent && _children.length > 1) ...[
                          const SizedBox(height: 14),
                          _childPicker()
                        ],
                        const SizedBox(height: 16),
                        _stats(width),
                        const SizedBox(height: 18),
                        _controls(width),
                        const SizedBox(height: 12),
                        if (_view == 'Kanban')
                          _kanban(width)
                        else if (_view == 'Calendar')
                          _calendar()
                        else if (_view == 'Reports')
                          _reports()
                        else
                          ..._visibleTasks().map((raw) =>
                              _taskCard(Map<String, dynamic>.from(raw as Map))),
                        if (_view == 'List' && _page < _pages)
                          Center(
                              child: Padding(
                                  padding: const EdgeInsets.only(bottom: 24),
                                  child: OutlinedButton.icon(
                                      onPressed: _busy
                                          ? null
                                          : () {
                                              setState(() => _page += 1);
                                              _load(
                                                  showLoading: false,
                                                  append: true);
                                            },
                                      icon:
                                          const Icon(Icons.expand_more_rounded),
                                      label: const Text('Load more tasks')))),
                        if (_visibleTasks().isEmpty) _empty(),
                      ]),
                ),
      floatingActionButton: (_admin || _teacher)
          ? FloatingActionButton.extended(
              onPressed: _busy ? null : _createTask,
              backgroundColor: navy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add_rounded),
              label: const Text('New task'))
          : null,
    );
  }

  Widget _intro(double width) =>
      Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(
              _admin
                  ? 'Institutional task workspace'
                  : _teacher
                      ? 'Your teaching task workspace'
                      : _parent
                          ? 'Your children’s task progress'
                          : 'Your task workspace',
              style: const TextStyle(
                  color: ink, fontSize: 23, fontWeight: FontWeight.w800)),
          const SizedBox(height: 4),
          const Text('Assign, track, monitor and complete school tasks.',
              style: TextStyle(color: muted)),
        ])),
        if (_admin || _teacher)
          IconButton(
              onPressed: _load,
              tooltip: 'Refresh',
              icon: const Icon(Icons.refresh_rounded, color: navy)),
      ]);

  Widget _stats(double width) {
    final data = <(String, String, String, Color)>[
      (
        'Total tasks',
        '${_dashboard['totalTasks'] ?? _dashboard['total'] ?? 0}',
        'ALL',
        blue
      ),
      ('Assigned', '${_dashboard['assigned'] ?? 0}', 'ASSIGNED', amber),
      ('In progress', '${_dashboard['inProgress'] ?? 0}', 'IN_PROGRESS', blue),
      ('Completed', '${_dashboard['completed'] ?? 0}', 'COMPLETED', green),
      ('Overdue', '${_dashboard['overdue'] ?? 0}', 'OVERDUE', red),
      ('Due today', '${_dashboard['dueToday'] ?? 0}', 'DUE_TODAY', amber),
      (
        'Completion',
        '${_dashboard['completionPercent'] ?? 0}%',
        'COMPLETED',
        green
      ),
    ];
    final cols = width >= 1100
        ? 4
        : width >= 700
            ? 3
            : 2;
    return LayoutBuilder(
        builder: (context, box) => GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: data.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: cols,
                  crossAxisSpacing: 10,
                  mainAxisSpacing: 10,
                  childAspectRatio: width < 380 ? 1.8 : 2.15),
              itemBuilder: (_, index) {
                final item = data[index];
                return InkWell(
                    onTap: () => setState(() => _status = item.$3),
                    borderRadius: BorderRadius.circular(16),
                    child: Container(
                        padding: const EdgeInsets.all(13),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: line)),
                        child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(item.$1,
                                  style: const TextStyle(
                                      color: muted,
                                      fontSize: 12,
                                      fontWeight: FontWeight.w600)),
                              Row(children: [
                                Expanded(
                                    child: Text(item.$2,
                                        style: TextStyle(
                                            color: item.$4,
                                            fontSize: 21,
                                            fontWeight: FontWeight.w800))),
                                Icon(Icons.arrow_outward_rounded,
                                    size: 16, color: item.$4)
                              ])
                            ])));
              },
            ));
  }

  Widget _controls(double width) => Column(children: [
        TextField(
            controller: _search,
            onChanged: (_) {
              _page = 1;
              _debounceLoad();
            },
            decoration: InputDecoration(
                prefixIcon: const Icon(Icons.search_rounded),
                hintText: 'Search tasks, IDs or details',
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: line)),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(13),
                    borderSide: const BorderSide(color: line)))),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: DropdownButtonFormField<String>(
                  value: _status,
                  decoration: _decoration('Status'),
                  items: [
                    'ALL',
                    'ASSIGNED',
                    'ACKNOWLEDGED',
                    'IN_PROGRESS',
                    'SUBMITTED',
                    'UNDER_REVIEW',
                    'REVISION_REQUIRED',
                    'COMPLETED',
                    'REJECTED',
                    'CANCELLED',
                    'OVERDUE',
                    'DUE_TODAY'
                  ]
                      .map((value) => DropdownMenuItem(
                          value: value,
                          child: Text(value.replaceAll('_', ' '),
                              overflow: TextOverflow.ellipsis)))
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _status = value ?? 'ALL';
                      _page = 1;
                    });
                    _load(showLoading: false);
                  })),
          const SizedBox(width: 8),
          Expanded(
              child: DropdownButtonFormField<String>(
                  value: _priority,
                  decoration: _decoration('Priority'),
                  items: ['ALL', 'LOW', 'MEDIUM', 'HIGH', 'URGENT']
                      .map((value) =>
                          DropdownMenuItem(value: value, child: Text(value)))
                      .toList(),
                  onChanged: (value) {
                    setState(() {
                      _priority = value ?? 'ALL';
                      _page = 1;
                    });
                    _load(showLoading: false);
                  })),
        ]),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: _decoration('Category'),
            items: [
              'ALL',
              'GENERAL',
              'ACADEMIC',
              'ADMINISTRATIVE',
              'EXAMINATION',
              'EVENT',
              'MAINTENANCE'
            ]
                .map((value) => DropdownMenuItem(
                    value: value, child: Text(value.replaceAll('_', ' '))))
                .toList(),
            onChanged: (value) {
              setState(() {
                _category = value ?? 'ALL';
                _page = 1;
              });
              _load(showLoading: false);
            }),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 6, children: [
          OutlinedButton.icon(
              onPressed: () => _pickFilterDate(true),
              icon: const Icon(Icons.date_range_outlined, size: 16),
              label: Text(_dateFrom == null ? 'From date' : _date(_dateFrom!))),
          OutlinedButton.icon(
              onPressed: () => _pickFilterDate(false),
              icon: const Icon(Icons.date_range_outlined, size: 16),
              label: Text(_dateTo == null ? 'To date' : _date(_dateTo!))),
          if (_dateFrom != null || _dateTo != null)
            TextButton(
                onPressed: () {
                  setState(() {
                    _dateFrom = null;
                    _dateTo = null;
                    _page = 1;
                  });
                  _load(showLoading: false);
                },
                child: const Text('Clear dates')),
        ]),
        const SizedBox(height: 10),
        SegmentedButton<String>(segments: const [
          ButtonSegment(
              value: 'List',
              icon: Icon(Icons.view_list_rounded),
              label: Text('List')),
          ButtonSegment(
              value: 'Kanban',
              icon: Icon(Icons.view_kanban_outlined),
              label: Text('Board')),
          ButtonSegment(
              value: 'Calendar',
              icon: Icon(Icons.calendar_month_outlined),
              label: Text('Calendar')),
          ButtonSegment(
              value: 'Reports',
              icon: Icon(Icons.bar_chart_rounded),
              label: Text('Reports'))
        ], selected: {
          _view
        }, onSelectionChanged: (value) => setState(() => _view = value.first)),
      ]);

  List<dynamic> _visibleTasks() {
    final today = DateTime.now();
    return _tasks.where((task) {
      final assignments = task['assignments'] as List? ?? [];
      if (_parent &&
          _selectedChild != null &&
          !assignments.any((item) => item['assigneeId'] == _selectedChild))
        return false;
      if (_status != 'ALL' &&
          _status != 'OVERDUE' &&
          _status != 'DUE_TODAY' &&
          !assignments.any((item) => item['status'] == _status)) return false;
      if (_status == 'OVERDUE') {
        final due = DateTime.tryParse('${task['dueAt']}');
        return due != null &&
            due.isBefore(today) &&
            assignments.any((item) => !['COMPLETED', 'CANCELLED', 'REJECTED']
                .contains(item['status']));
      }
      if (_status == 'DUE_TODAY') {
        final due = DateTime.tryParse('${task['dueAt']}');
        return due != null &&
            due.year == today.year &&
            due.month == today.month &&
            due.day == today.day;
      }
      return true;
    }).toList();
  }

  Widget _childPicker() => DropdownButtonFormField<String>(
      value: _selectedChild,
      decoration: _decoration('Child'),
      items: _children
          .map((child) => DropdownMenuItem<String>(
              value: '${child['id']}',
              child: Text(
                  '${child['name']} · ${child['studentProfile']?['classRoom']?['name'] ?? ''} ${child['studentProfile']?['classRoom']?['section'] ?? ''}')))
          .toList(),
      onChanged: (value) => setState(() => _selectedChild = value));

  Widget _taskCard(Map<String, dynamic> task) {
    final all = task['assignments'] as List? ?? [];
    final assignments = _parent && _selectedChild != null
        ? all.where((item) => item['assigneeId'] == _selectedChild).toList()
        : all;
    final assignment = assignments.isEmpty
        ? null
        : Map<String, dynamic>.from(assignments.first as Map);
    final status = '${assignment?['status'] ?? task['status'] ?? 'ASSIGNED'}';
    final due = DateTime.tryParse('${assignment?['dueAt'] ?? task['dueAt']}');
    final overdue = due != null &&
        due.isBefore(DateTime.now()) &&
        !['COMPLETED', 'CANCELLED', 'REJECTED'].contains(status);
    final latest = (assignment?['submissions'] as List? ?? []).isNotEmpty
        ? assignment!['submissions'][0]
        : null;
    return Card(
        margin: const EdgeInsets.only(bottom: 11),
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
            side: const BorderSide(color: line)),
        child: Padding(
            padding: const EdgeInsets.all(15),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('${task['title']}',
                          style: const TextStyle(
                              color: ink,
                              fontSize: 16,
                              fontWeight: FontWeight.w800)),
                      const SizedBox(height: 3),
                      Text(
                          '${task['taskCode']} · ${task['category'] ?? 'General'}${task['subject'] == null ? '' : ' · ${task['subject']}'}',
                          style: const TextStyle(color: muted, fontSize: 12))
                    ])),
                _badge(overdue ? 'OVERDUE' : status,
                    overdue ? red : _statusColor(status)),
              ]),
              const SizedBox(height: 8),
              Text('${task['description'] ?? ''}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, height: 1.35)),
              const SizedBox(height: 10),
              Wrap(spacing: 12, runSpacing: 7, children: [
                Text('Priority: ${task['priority']}',
                    style: TextStyle(
                        color: _priorityColor('${task['priority']}'),
                        fontWeight: FontWeight.w700,
                        fontSize: 12)),
                if (due != null)
                  Text('Due ${_date(due)}',
                      style: TextStyle(
                          color: overdue ? red : muted,
                          fontSize: 12,
                          fontWeight:
                              overdue ? FontWeight.w700 : FontWeight.normal)),
                Text('${task['assignmentCount'] ?? all.length} assignee(s)',
                    style: const TextStyle(color: muted, fontSize: 12))
              ]),
              if (assignment != null) ...[
                const SizedBox(height: 10),
                LinearProgressIndicator(
                    value: ((assignment['progress'] as num?)?.toDouble() ?? 0) /
                        100,
                    minHeight: 5,
                    borderRadius: BorderRadius.circular(8),
                    color: blue,
                    backgroundColor: line),
                Align(
                    alignment: Alignment.centerRight,
                    child: Text('${assignment['progress'] ?? 0}% complete',
                        style: const TextStyle(color: muted, fontSize: 11)))
              ],
              if (latest != null && latest['feedback'] != null)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Text('Teacher feedback: ${latest['feedback']}',
                        style: const TextStyle(color: muted))),
              const SizedBox(height: 9),
              Wrap(spacing: 7, runSpacing: 7, children: [
                OutlinedButton.icon(
                    onPressed: () => _details(task),
                    icon: const Icon(Icons.open_in_new_rounded, size: 16),
                    label: const Text('Details')),
                if (assignment != null &&
                    !_parent &&
                    !_admin &&
                    !_teacher &&
                    !['COMPLETED', 'CANCELLED', 'REJECTED']
                        .contains(status)) ...[
                  if (status == 'ASSIGNED')
                    OutlinedButton(
                        onPressed: () =>
                            _setStatus(assignment['id'], 'ACKNOWLEDGED'),
                        child: const Text('Acknowledge')),
                  if (status == 'ASSIGNED' || status == 'ACKNOWLEDGED')
                    OutlinedButton(
                        onPressed: () =>
                            _setStatus(assignment['id'], 'IN_PROGRESS'),
                        child: const Text('Start task')),
                  if (!_admin && !_teacher)
                    OutlinedButton(
                        onPressed: () => _setProgress(assignment),
                        child: const Text('Update progress')),
                  if (!_admin && !_teacher && task['allowSubmission'] == true)
                    FilledButton.icon(
                        onPressed: () => _submit(assignment),
                        icon: const Icon(Icons.upload_file_rounded, size: 16),
                        label: Text(status == 'REVISION_REQUIRED'
                            ? 'Resubmit'
                            : 'Submit')),
                  if ((_admin || _teacher) && latest != null)
                    FilledButton.icon(
                        onPressed: () => _review(latest),
                        icon: const Icon(Icons.rate_review_outlined, size: 16),
                        label: const Text('Review')),
                ],
                if (_admin || (_teacher && task['canEdit'] == true))
                  OutlinedButton.icon(
                      onPressed: () => _editTask(task),
                      icon: const Icon(Icons.edit_outlined, size: 16),
                      label: const Text('Edit')),
                if (_admin || (_teacher && task['canEdit'] == true))
                  OutlinedButton.icon(
                      onPressed: () => _reassign(task),
                      icon:
                          const Icon(Icons.person_add_alt_1_rounded, size: 16),
                      label: const Text('Reassign')),
                if (_admin && !['CANCELLED'].contains(task['status']))
                  OutlinedButton.icon(
                      onPressed: () => _cancelTask(task),
                      icon: const Icon(Icons.archive_outlined, size: 16),
                      label: const Text('Archive')),
              ]),
            ])));
  }

  Widget _kanban(double width) {
    const columns = ['ASSIGNED', 'IN_PROGRESS', 'SUBMITTED', 'COMPLETED'];
    return SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: columns.map((column) {
              final cards = _visibleTasks()
                  .where((task) => (task['assignments'] as List? ?? [])
                      .any((assignment) => assignment['status'] == column))
                  .toList();
              return DragTarget<Map<String, dynamic>>(
                onAcceptWithDetails: (details) =>
                    _setStatus(details.data['id'], column),
                builder: (context, candidate, rejected) => Container(
                  width: width < 500 ? 270 : 310,
                  margin: const EdgeInsets.only(right: 10),
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                      color: candidate.isNotEmpty
                          ? const Color(0xFFEFF6FF)
                          : const Color(0xFFE9EEF5),
                      borderRadius: BorderRadius.circular(16)),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${column.replaceAll('_', ' ')} · ${cards.length}',
                            style: const TextStyle(
                                color: ink, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 10),
                        ...cards.map((raw) {
                          final task = Map<String, dynamic>.from(raw as Map);
                          final assignments =
                              task['assignments'] as List? ?? [];
                          if (assignments.isEmpty) return _taskCard(task);
                          final assignment = Map<String, dynamic>.from(
                              assignments.first as Map);
                          final card = _taskCard(task);
                          if (_parent) return card;
                          return Draggable<Map<String, dynamic>>(
                            data: assignment,
                            feedback: Material(
                                color: Colors.transparent,
                                child: SizedBox(width: 250, child: card)),
                            childWhenDragging:
                                Opacity(opacity: .35, child: card),
                            child: card,
                          );
                        }),
                      ]),
                ),
              );
            }).toList()));
  }

  Widget _calendar() {
    final tasks = [..._visibleTasks()]
      ..sort((a, b) => '${a['dueAt']}'.compareTo('${b['dueAt']}'));
    if (tasks.isEmpty) return _empty();
    return Column(
        children: tasks.map((task) {
      final due = DateTime.tryParse('${task['dueAt']}');
      return Card(
          color: Colors.white,
          elevation: 0,
          child: ListTile(
              leading: const Icon(Icons.event_outlined, color: blue),
              title: Text('${task['title']}'),
              subtitle: Text(due == null ? 'No deadline' : _date(due)),
              trailing: Text('${task['priority'] ?? ''}',
                  style:
                      TextStyle(color: _priorityColor('${task['priority']}'))),
              onTap: () => _details(Map<String, dynamic>.from(task as Map))));
    }).toList());
  }

  Widget _reports() => Column(children: [
        _reportMetric(
            'Assignments tracked', '${_dashboard['total'] ?? 0}', blue),
        _reportMetric('Completed', '${_dashboard['completed'] ?? 0}', green),
        _reportMetric('Overdue', '${_dashboard['overdue'] ?? 0}', red),
        _reportMetric('Completion rate',
            '${_dashboard['completionPercent'] ?? 0}%', navy),
        const SizedBox(height: 10),
        Wrap(spacing: 8, runSpacing: 8, children: [
          OutlinedButton.icon(
              onPressed: () => _export('pdf'),
              icon: const Icon(Icons.picture_as_pdf_outlined),
              label: const Text('Download PDF')),
          OutlinedButton.icon(
              onPressed: () => _export('xlsx'),
              icon: const Icon(Icons.table_view_outlined),
              label: const Text('Download Excel')),
        ]),
      ]);

  Widget _reportMetric(String label, String value, Color color) => Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: line)),
      child: Row(children: [
        Expanded(
            child: Text(label,
                style:
                    const TextStyle(color: ink, fontWeight: FontWeight.w600))),
        Text(value,
            style: TextStyle(
                color: color, fontSize: 20, fontWeight: FontWeight.w800))
      ]));

  Future<void> _export(String format) async {
    try {
      final response = await _dio.get<List<int>>('/tasks/reports/export',
          queryParameters: {'format': format},
          options: Options(responseType: ResponseType.bytes));
      if (response.data == null || response.data!.isEmpty)
        throw Exception('The report contains no task data.');
      await FilePicker.saveFile(
          fileName: 'school-task-report.$format',
          bytes: Uint8List.fromList(response.data!),
          type: FileType.custom,
          allowedExtensions: [format]);
    } on DioException catch (error) {
      _toast(DioClient.handleError(error).toString());
    } catch (error) {
      _toast('$error');
    }
  }

  Future<void> _createTask() async => _taskForm();
  Future<void> _editTask(Map<String, dynamic> task) async => _taskForm(task);

  Future<void> _cancelTask(Map<String, dynamic> task) async {
    final confirm = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Archive task?'),
                content: Text(
                    'Cancel ${task['title']} for all open assignees? Task history will remain available.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Keep task')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      child: const Text('Archive'))
                ]));
    if (confirm == true)
      await _action(
          () =>
              _dio.patch('/tasks/${task['id']}', data: {'status': 'CANCELLED'}),
          'Task archived');
  }

  Future<void> _pickFilterDate(bool start) async {
    final today = DateTime.now();
    final selected = await showDatePicker(
        context: context,
        firstDate: DateTime(today.year - 5),
        lastDate: DateTime(today.year + 10),
        initialDate: (start ? _dateFrom : _dateTo) ?? today);
    if (selected == null) return;
    setState(() {
      if (start) {
        _dateFrom = selected;
      } else {
        _dateTo = selected;
      }
      _page = 1;
    });
    _load(showLoading: false);
  }

  Future<void> _reassign(Map<String, dynamic> task) async {
    final users = <String>{};
    final classes = <String>{};
    final groups = [
      ('Students', _recipients['students'] as List? ?? []),
      if (_admin) ('Teachers', _recipients['teachers'] as List? ?? []),
      if (_admin) ('Staff', _recipients['staff'] as List? ?? [])
    ];
    final accepted = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                    title: const Text('Reassign task'),
                    content: SizedBox(
                        width: 480,
                        child: SingleChildScrollView(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                              ...(_recipients['classRooms'] as List? ?? []).map(
                                  (room) => CheckboxListTile(
                                      contentPadding: EdgeInsets.zero,
                                      value: classes.contains('${room['id']}'),
                                      title: Text(
                                          '${room['name']} ${room['section']}'),
                                      onChanged: (value) => refresh(() {
                                            if (value == true)
                                              classes.add('${room['id']}');
                                            else
                                              classes.remove('${room['id']}');
                                          }))),
                              ...groups
                                  .expand((group) => group.$2.map((person) {
                                        final id =
                                            '${group.$1 == 'Students' ? person['userId'] : person['id']}';
                                        return CheckboxListTile(
                                            contentPadding: EdgeInsets.zero,
                                            value: users.contains(id),
                                            title: Text(
                                                '${person['name'] ?? person['user']?['name'] ?? 'User'}'),
                                            onChanged: (value) => refresh(() {
                                                  if (value == true)
                                                    users.add(id);
                                                  else
                                                    users.remove(id);
                                                }));
                                      }))
                            ]))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Assign'))
                    ])));
    if (accepted != true) return;
    await _action(
        () => _dio.patch('/tasks/${task['id']}/assignments', data: {
              'classRoomIds': classes.toList(),
              'assigneeIds': users.toList()
            }),
        'Task reassigned');
  }

  Future<void> _taskForm([Map<String, dynamic>? existing]) async {
    final title = TextEditingController(text: existing?['title']?.toString());
    final description =
        TextEditingController(text: existing?['description']?.toString());
    final subject =
        TextEditingController(text: existing?['subject']?.toString());
    final instructions =
        TextEditingController(text: existing?['instructions']?.toString());
    final checklist = TextEditingController(
        text: (existing?['checklist'] as List? ?? [])
            .map((item) => item is Map ? item['title'] ?? '' : item)
            .join('\n'));
    final due = TextEditingController(
        text: existing?['dueAt'] == null
            ? ''
            : '${existing!['dueAt']}'.substring(0, 10));
    String priority = '${existing?['priority'] ?? 'MEDIUM'}';
    String category = '${existing?['category'] ?? 'GENERAL'}';
    String type = '${existing?['taskType'] ?? 'GENERAL'}';
    String? selectedTemplate;
    final selectedUsers = <String>{};
    final selectedClasses = <String>{
      ...((existing?['classRoomIds'] as List? ?? []).map((x) => '$x'))
    };
    final attachments = <dynamic>[...(existing?['attachments'] as List? ?? [])];
    bool allowSubmission = existing?['allowSubmission'] != false;
    bool allowComments = existing?['allowComments'] != false;
    bool enableReminder = existing?['enableReminder'] != false;
    String recurringRule = '${existing?['recurringRule'] ?? 'NONE'}';
    final recipientGroups = [
      ('Students', _recipients['students'] as List? ?? []),
      if (_admin) ('Teachers', _recipients['teachers'] as List? ?? []),
      if (_admin) ('Staff', _recipients['staff'] as List? ?? []),
    ];
    final result = await showDialog<String>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                    title: Text(existing == null
                        ? 'Create and assign task'
                        : 'Edit task'),
                    content: SizedBox(
                        width: 560,
                        child: SingleChildScrollView(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                              if (existing == null && _templates.isNotEmpty)
                                DropdownButtonFormField<String>(
                                    initialValue: selectedTemplate,
                                    decoration:
                                        _decoration('Start from a template'),
                                    items: _templates
                                        .map((template) =>
                                            DropdownMenuItem<String>(
                                                value: '${template['id']}',
                                                child: Text(
                                                    '${template['name']}',
                                                    overflow:
                                                        TextOverflow.ellipsis)))
                                        .toList(),
                                    onChanged: (value) {
                                      Map? template;
                                      for (final item in _templates) {
                                        if (item['id'] == value) {
                                          template = item as Map;
                                          break;
                                        }
                                      }
                                      final selected = template;
                                      if (selected == null) return;
                                      refresh(() {
                                        selectedTemplate = value;
                                        title.text =
                                            '${selected['title'] ?? ''}';
                                        description.text =
                                            '${selected['description'] ?? ''}';
                                        subject.text =
                                            '${selected['subject'] ?? ''}';
                                        instructions.text =
                                            '${selected['instructions'] ?? ''}';
                                        checklist.text =
                                            (selected['checklist'] as List? ??
                                                    [])
                                                .join('\n');
                                        priority =
                                            '${selected['priority'] ?? 'MEDIUM'}';
                                        category =
                                            '${selected['category'] ?? 'GENERAL'}';
                                        type =
                                            '${selected['taskType'] ?? 'GENERAL'}';
                                      });
                                    }),
                              TextField(
                                  controller: title,
                                  decoration: _decoration('Task title')),
                              const SizedBox(height: 9),
                              TextField(
                                  controller: description,
                                  minLines: 2,
                                  maxLines: 4,
                                  decoration: _decoration('Description')),
                              const SizedBox(height: 9),
                              Row(children: [
                                Expanded(
                                    child: DropdownButtonFormField<String>(
                                        value: priority,
                                        decoration: _decoration('Priority'),
                                        items: [
                                          'LOW',
                                          'MEDIUM',
                                          'HIGH',
                                          'URGENT'
                                        ]
                                            .map((x) => DropdownMenuItem(
                                                value: x, child: Text(x)))
                                            .toList(),
                                        onChanged: (v) => refresh(
                                            () => priority = v ?? priority))),
                                const SizedBox(width: 8),
                                Expanded(
                                    child: DropdownButtonFormField<String>(
                                        value: category,
                                        decoration: _decoration('Category'),
                                        items: [
                                          'GENERAL',
                                          'ACADEMIC',
                                          'ADMINISTRATIVE',
                                          'EXAMINATION',
                                          'EVENT',
                                          'MAINTENANCE'
                                        ]
                                            .map((x) => DropdownMenuItem(
                                                value: x,
                                                child: Text(
                                                    x.replaceAll('_', ' '))))
                                            .toList(),
                                        onChanged: (v) => refresh(
                                            () => category = v ?? category)))
                              ]),
                              const SizedBox(height: 9),
                              DropdownButtonFormField<String>(
                                  value: type,
                                  decoration: _decoration('Task type'),
                                  items: [
                                    'GENERAL',
                                    'ACADEMIC',
                                    'ADMINISTRATIVE',
                                    'EXAMINATION',
                                    'EVENT',
                                    'MAINTENANCE'
                                  ]
                                      .map((x) => DropdownMenuItem(
                                          value: x,
                                          child: Text(x.replaceAll('_', ' '))))
                                      .toList(),
                                  onChanged: (v) =>
                                      refresh(() => type = v ?? type)),
                              const SizedBox(height: 9),
                              TextField(
                                  controller: subject,
                                  decoration:
                                      _decoration('Subject (optional)')),
                              const SizedBox(height: 9),
                              TextField(
                                  controller: due,
                                  readOnly: true,
                                  decoration: _decoration('Due date').copyWith(
                                      suffixIcon: const Icon(
                                          Icons.calendar_today_outlined)),
                                  onTap: () async {
                                    final value = await showDatePicker(
                                        context: ctx,
                                        firstDate: DateTime.now().subtract(
                                            const Duration(days: 365)),
                                        lastDate: DateTime.now()
                                            .add(const Duration(days: 3650)),
                                        initialDate:
                                            DateTime.tryParse(due.text) ??
                                                DateTime.now().add(
                                                    const Duration(days: 7)));
                                    if (value != null)
                                      refresh(() => due.text =
                                          '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}');
                                  }),
                              const SizedBox(height: 9),
                              TextField(
                                  controller: instructions,
                                  minLines: 2,
                                  maxLines: 4,
                                  decoration: _decoration('Instructions')),
                              const SizedBox(height: 9),
                              TextField(
                                  controller: checklist,
                                  minLines: 2,
                                  maxLines: 4,
                                  decoration: _decoration(
                                      'Checklist (one item per line)')),
                              const SizedBox(height: 9),
                              DropdownButtonFormField<String>(
                                  value: recurringRule,
                                  decoration: _decoration('Repeat task'),
                                  items: const [
                                    DropdownMenuItem(
                                        value: 'NONE',
                                        child: Text('Does not repeat')),
                                    DropdownMenuItem(
                                        value: 'DAILY', child: Text('Daily')),
                                    DropdownMenuItem(
                                        value: 'WEEKLY', child: Text('Weekly')),
                                    DropdownMenuItem(
                                        value: 'MONTHLY',
                                        child: Text('Monthly'))
                                  ],
                                  onChanged: (value) => refresh(
                                      () => recurringRule = value ?? 'NONE')),
                              if (existing == null) ...[
                                const SizedBox(height: 12),
                                const Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text('Assign to classes',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700))),
                                ...(_recipients['classRooms'] as List? ?? [])
                                    .map((room) => CheckboxListTile(
                                        contentPadding: EdgeInsets.zero,
                                        dense: true,
                                        value: selectedClasses
                                            .contains('${room['id']}'),
                                        title: Text(
                                            '${room['name']} ${room['section']}'),
                                        onChanged: (v) => refresh(() {
                                              if (v == true)
                                                selectedClasses
                                                    .add('${room['id']}');
                                              else
                                                selectedClasses
                                                    .remove('${room['id']}');
                                            }))),
                                const Align(
                                    alignment: Alignment.centerLeft,
                                    child: Text('Or choose individual people',
                                        style: TextStyle(
                                            fontWeight: FontWeight.w700))),
                                ...recipientGroups
                                    .expand((group) => group.$2.map((person) {
                                          final id =
                                              '${group.$1 == 'Students' ? person['userId'] : person['id']}';
                                          return CheckboxListTile(
                                              contentPadding: EdgeInsets.zero,
                                              dense: true,
                                              value: selectedUsers.contains(id),
                                              title: Text(
                                                  '${person['name'] ?? person['user']?['name'] ?? 'User'}',
                                                  overflow:
                                                      TextOverflow.ellipsis),
                                              subtitle: group.$1 == 'Students'
                                                  ? Text(
                                                      '${person['classRoom']?['name'] ?? ''} ${person['classRoom']?['section'] ?? ''}')
                                                  : Text(group.$1),
                                              onChanged: (v) => refresh(() {
                                                    if (v == true)
                                                      selectedUsers.add(id);
                                                    else
                                                      selectedUsers.remove(id);
                                                  }));
                                        })),
                              ],
                              SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Allow file submission'),
                                  value: allowSubmission,
                                  onChanged: (v) =>
                                      refresh(() => allowSubmission = v)),
                              SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Allow comments'),
                                  value: allowComments,
                                  onChanged: (v) =>
                                      refresh(() => allowComments = v)),
                              SwitchListTile(
                                  contentPadding: EdgeInsets.zero,
                                  title: const Text('Send deadline reminders'),
                                  value: enableReminder,
                                  onChanged: (v) =>
                                      refresh(() => enableReminder = v)),
                              if (attachments.isNotEmpty)
                                ...attachments.map((file) => ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading:
                                        const Icon(Icons.attach_file_rounded),
                                    title: Text(
                                        '${file['name'] ?? 'Attachment'}',
                                        overflow: TextOverflow.ellipsis),
                                    trailing: IconButton(
                                        onPressed: () => refresh(
                                            () => attachments.remove(file)),
                                        icon:
                                            const Icon(Icons.close_rounded)))),
                              OutlinedButton.icon(
                                  onPressed: () async {
                                    try {
                                      final picked = await FilePicker.pickFiles(
                                          withData: true,
                                          type: FileType.custom,
                                          allowedExtensions: [
                                            'pdf',
                                            'png',
                                            'jpg',
                                            'jpeg',
                                            'doc',
                                            'docx',
                                            'xls',
                                            'xlsx',
                                            'txt'
                                          ]);
                                      final file = picked?.files.single;
                                      if (file?.bytes == null ||
                                          file!.bytes!.isEmpty) return;
                                      final response = await _dio.post(
                                          '/tasks/attachments',
                                          data: FormData.fromMap({
                                            'file': MultipartFile.fromBytes(
                                                file.bytes!,
                                                filename: file.name)
                                          }));
                                      attachments.add(response.data);
                                      refresh(() {});
                                    } catch (e) {
                                      _toast('$e');
                                    }
                                  },
                                  icon: const Icon(Icons.upload_file_outlined),
                                  label: const Text('Add attachment')),
                            ]))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, 'cancel'),
                          child: const Text('Cancel')),
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, 'template'),
                          child: const Text('Save template')),
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, 'draft'),
                          child: const Text('Save draft')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, 'assign'),
                          child: Text(existing == null
                              ? 'Assign task'
                              : 'Save changes'))
                    ])));
    if (result == null || result == 'cancel') return;
    if (title.text.trim().isEmpty || description.text.trim().isEmpty) {
      _toast('Enter a task title and description.');
      return;
    }
    final body = {
      'title': title.text.trim(),
      'description': description.text.trim(),
      'priority': priority,
      'category': category,
      'taskType': type,
      'subject': subject.text.trim(),
      'instructions': instructions.text.trim(),
      'checklist': checklist.text
          .split('\n')
          .map((item) => item.trim())
          .where((item) => item.isNotEmpty)
          .toList(),
      'recurringRule': recurringRule == 'NONE' ? null : recurringRule,
      'dueAt': due.text.isEmpty ? null : '${due.text}T23:59:00',
      'classRoomIds': selectedClasses.toList(),
      'assigneeIds': selectedUsers.toList(),
      'attachments': attachments,
      'allowSubmission': allowSubmission,
      'allowComments': allowComments,
      'enableReminder': enableReminder,
      'status': result == 'draft' ? 'DRAFT' : 'ASSIGNED'
    };
    if (result == 'template') {
      await _action(
          () => _dio.post('/tasks/templates',
              data: {'name': title.text.trim(), ...body, 'status': null}),
          'Task template saved');
      return;
    }
    await _action(
        () => existing == null
            ? _dio.post('/tasks', data: body)
            : _dio.patch('/tasks/${existing['id']}', data: body),
        result == 'draft' ? 'Task draft saved' : 'Task assigned');
  }

  Future<void> _setStatus(String? id, String status) async {
    if (id == null) return;
    await _action(
        () => _dio.patch('/tasks/assignments/$id/status', data: {
              'status': status,
              'progress': status == 'COMPLETED' ? 100 : null
            }),
        'Task updated');
  }

  Future<void> _setProgress(Map<String, dynamic> assignment) async {
    double progress =
        ((assignment['progress'] as num?)?.toDouble() ?? 0).clamp(0, 100);
    final value = await showDialog<int>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                    title: const Text('Update task progress'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      Text('${progress.round()}% complete'),
                      Slider(
                          value: progress,
                          min: 0,
                          max: 100,
                          divisions: 20,
                          label: '${progress.round()}%',
                          onChanged: (v) => refresh(() => progress = v))
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, progress.round()),
                          child: const Text('Save'))
                    ])));
    if (value == null) return;
    await _action(
        () => _dio.patch('/tasks/assignments/${assignment['id']}/status',
                data: {
                  'status': value == 100 ? 'COMPLETED' : 'IN_PROGRESS',
                  'progress': value
                }),
        'Progress saved');
  }

  Future<void> _submit(Map<String, dynamic> assignment) async {
    final comment = TextEditingController();
    final files = <dynamic>[];
    final okay = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                    title: const Text('Submit task'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      TextField(
                          controller: comment,
                          minLines: 2,
                          maxLines: 4,
                          decoration: _decoration('Submission note')),
                      ...files.map((file) => ListTile(
                          dense: true, title: Text('${file['name']}'))),
                      OutlinedButton.icon(
                          onPressed: () async {
                            try {
                              final picked = await FilePicker.pickFiles(
                                  withData: true,
                                  type: FileType.custom,
                                  allowedExtensions: [
                                    'pdf',
                                    'png',
                                    'jpg',
                                    'jpeg',
                                    'doc',
                                    'docx',
                                    'xls',
                                    'xlsx',
                                    'txt'
                                  ]);
                              final file = picked?.files.single;
                              if (file?.bytes == null || file!.bytes!.isEmpty)
                                return;
                              final response = await _dio.post(
                                  '/tasks/attachments',
                                  data: FormData.fromMap({
                                    'file': MultipartFile.fromBytes(file.bytes!,
                                        filename: file.name)
                                  }));
                              files.add(response.data);
                              refresh(() {});
                            } catch (e) {
                              _toast('$e');
                            }
                          },
                          icon: const Icon(Icons.upload_file_outlined),
                          label: const Text('Attach work'))
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Submit'))
                    ])));
    if (okay != true) return;
    await _action(
        () => _dio.post('/tasks/assignments/${assignment['id']}/submissions',
            data: {'files': files, 'comment': comment.text}),
        'Task submitted');
  }

  Future<void> _review(dynamic raw) async {
    final submission = Map<String, dynamic>.from(raw as Map);
    final feedback = TextEditingController();
    final marks = TextEditingController();
    String status = 'COMPLETED';
    final result = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                    title: const Text('Review submission'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                          value: status,
                          items: const [
                            DropdownMenuItem(
                                value: 'COMPLETED',
                                child: Text('Approve and complete')),
                            DropdownMenuItem(
                                value: 'REVISION_REQUIRED',
                                child: Text('Request revision')),
                            DropdownMenuItem(
                                value: 'REJECTED', child: Text('Reject'))
                          ],
                          onChanged: (value) =>
                              refresh(() => status = value ?? status)),
                      TextField(
                          controller: marks,
                          keyboardType: TextInputType.number,
                          decoration: _decoration('Marks (optional)')),
                      TextField(
                          controller: feedback,
                          minLines: 2,
                          maxLines: 4,
                          decoration: _decoration('Feedback'))
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Save review'))
                    ])));
    if (result != true) return;
    await _action(
        () =>
            _dio.patch('/tasks/submissions/${submission['id']}/review', data: {
              'status': status,
              'marks': marks.text.isEmpty ? null : double.tryParse(marks.text),
              'feedback': feedback.text
            }),
        'Submission reviewed');
  }

  Future<void> _details(Map<String, dynamic> task) async {
    try {
      final response = await _dio.get('/tasks/${task['id']}');
      final data = Map<String, dynamic>.from(response.data as Map);
      final historyResponse = await _dio.get('/tasks/${task['id']}/history');
      final history = (historyResponse.data as List?) ?? [];
      if (!mounted) return;
      await showDialog<void>(
          context: context,
          builder: (ctx) => StatefulBuilder(
              builder: (ctx, refresh) => AlertDialog(
                      title: Text('${data['title']}'),
                      content: SizedBox(
                          width: 540,
                          child: SingleChildScrollView(
                              child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                Text(
                                    '${data['taskCode']} · ${data['priority']} · ${data['status']}',
                                    style: const TextStyle(color: muted)),
                                const SizedBox(height: 10),
                                Text('${data['description']}'),
                                if (data['instructions'] != null)
                                  Padding(
                                      padding: const EdgeInsets.only(top: 10),
                                      child: Text(
                                          'Instructions: ${data['instructions']}')),
                                const SizedBox(height: 12),
                                const Text('Assignments',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w800)),
                                ...(data['assignments'] as List? ?? [])
                                    .map((assignment) {
                                  final submissions =
                                      assignment['submissions'] as List? ?? [];
                                  final latest = submissions.isEmpty
                                      ? null
                                      : submissions.first;
                                  return Card(
                                      color: bg,
                                      child: ListTile(
                                          title: Text(
                                              '${assignment['assignee']?['name'] ?? 'Assignee'}'),
                                          subtitle: Text(
                                              '${assignment['status']} · ${assignment['progress']}%${latest?['feedback'] == null ? '' : '\nFeedback: ${latest['feedback']}'}'),
                                          trailing: (_admin || _teacher) &&
                                                  latest != null
                                              ? IconButton(
                                                  onPressed: () {
                                                    Navigator.pop(ctx);
                                                    _review(latest);
                                                  },
                                                  icon: const Icon(Icons
                                                      .rate_review_outlined))
                                              : null));
                                }),
                                const SizedBox(height: 8),
                                const Text('Attachments',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w800)),
                                ...(data['attachments'] as List? ?? []).map(
                                    (file) => TextButton.icon(
                                        onPressed: () => _openFile(file),
                                        icon: const Icon(
                                            Icons.attach_file_rounded),
                                        label: Text(
                                            '${file['name'] ?? 'Open file'}'))),
                                const SizedBox(height: 8),
                                const Text('Comments',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w800)),
                                ...(data['comments'] as List? ?? []).map(
                                    (comment) => ListTile(
                                        dense: true,
                                        contentPadding: EdgeInsets.zero,
                                        title: Text('${comment['body']}'),
                                        subtitle:
                                            Text('${comment['createdAt']}'))),
                                if (data['allowComments'] == true && !_parent)
                                  TextButton.icon(
                                      onPressed: () async {
                                        final text = TextEditingController();
                                        final ok = await showDialog<bool>(
                                            context: ctx,
                                            builder: (commentCtx) =>
                                                AlertDialog(
                                                    title: const Text(
                                                        'Add comment'),
                                                    content: TextField(
                                                        controller: text,
                                                        minLines: 2,
                                                        maxLines: 4),
                                                    actions: [
                                                      TextButton(
                                                          onPressed: () =>
                                                              Navigator.pop(
                                                                  commentCtx,
                                                                  false),
                                                          child: const Text(
                                                              'Cancel')),
                                                      FilledButton(
                                                          onPressed: () =>
                                                              Navigator.pop(
                                                                  commentCtx,
                                                                  true),
                                                          child: const Text(
                                                              'Post'))
                                                    ]));
                                        if (ok == true &&
                                            text.text.trim().isNotEmpty) {
                                          await _action(
                                              () => _dio.post(
                                                  '/tasks/${data['id']}/comments',
                                                  data: {'body': text.text}),
                                              'Comment added');
                                          Navigator.pop(ctx);
                                        }
                                      },
                                      icon: const Icon(
                                          Icons.add_comment_outlined),
                                      label: const Text('Add comment')),
                                const SizedBox(height: 8),
                                const Text('Activity',
                                    style:
                                        TextStyle(fontWeight: FontWeight.w800)),
                                ...history.take(12).map((event) => ListTile(
                                    dense: true,
                                    contentPadding: EdgeInsets.zero,
                                    leading: const Icon(Icons.circle,
                                        size: 9, color: blue),
                                    title: Text('${event['action']}'
                                        .replaceAll('_', ' ')),
                                    subtitle: Text('${event['createdAt']}')))
                              ]))),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(ctx),
                            child: const Text('Close'))
                      ])));
    } on DioException catch (error) {
      _toast(DioClient.handleError(error).toString());
    }
  }

  Future<void> _openFile(dynamic file) async {
    try {
      final uri = Uri.parse(
          '${_dio.options.baseUrl}/tasks/files/link?key=${Uri.encodeComponent('${file['key']}')}');
      final response = await _dio.getUri(uri);
      final link = Uri.tryParse('${response.data['url']}');
      if (link != null)
        await launchUrl(link, mode: LaunchMode.externalApplication);
    } on DioException catch (error) {
      _toast(DioClient.handleError(error).toString());
    }
  }

  Widget _badge(String value, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(30)),
      child: Text(value.replaceAll('_', ' '),
          style: TextStyle(
              color: color, fontWeight: FontWeight.w800, fontSize: 10)));
  Color _statusColor(String value) => switch (value) {
        'COMPLETED' => green,
        'REJECTED' || 'CANCELLED' => red,
        'IN_PROGRESS' || 'SUBMITTED' || 'UNDER_REVIEW' => blue,
        'REVISION_REQUIRED' => amber,
        _ => muted
      };
  Color _priorityColor(String value) => switch (value) {
        'URGENT' => red,
        'HIGH' => amber,
        'LOW' => muted,
        _ => blue
      };
  InputDecoration _decoration(String label) => InputDecoration(
      labelText: label,
      isDense: true,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: line)));
  String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
  String _dateParameter(DateTime value) =>
      '${value.year}-${value.month.toString().padLeft(2, '0')}-${value.day.toString().padLeft(2, '0')}';
  Widget _empty() => Container(
      margin: const EdgeInsets.only(top: 28),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: line)),
      child: const Column(children: [
        Icon(Icons.task_alt_rounded, size: 42, color: muted),
        SizedBox(height: 10),
        Text('No tasks found',
            style: TextStyle(color: ink, fontWeight: FontWeight.w800)),
        SizedBox(height: 4),
        Text('Tasks assigned to you will appear here.',
            textAlign: TextAlign.center, style: TextStyle(color: muted))
      ]));
  void _debounceLoad() {
    _poll?.cancel();
    _poll = Timer(const Duration(milliseconds: 350), () {
      _load(showLoading: false);
      _poll = Timer.periodic(
          const Duration(seconds: 30), (_) => _load(showLoading: false));
    });
  }

  void _toast(String message) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(message)));
  }
}
