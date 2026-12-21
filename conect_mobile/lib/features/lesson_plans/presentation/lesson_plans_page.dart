import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'dart:typed_data';
import 'package:intl/intl.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:file_saver/file_saver.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import '../../../shared/widgets/admin/admin_scaffold.dart';
import '../../shell/presentation/shell_page.dart';
import '../data/lesson_plan_repository.dart';

final lessonPlanRepositoryProvider =
    Provider<LessonPlanRepository>((ref) => LessonPlanRepository());

class LessonPlansPage extends ConsumerStatefulWidget {
  const LessonPlansPage({super.key});
  @override
  ConsumerState<LessonPlansPage> createState() => _LessonPlansPageState();
}

class _LessonPlansPageState extends ConsumerState<LessonPlansPage> {
  static const _navy = Color(0xFF0F172A);
  final _search = TextEditingController();
  String? _filter;
  String? _yearFilter;
  String? _classFilter;
  String? _subjectFilter;
  String? _teacherFilter;
  String? _termFilter;
  String? _sectionFilter;
  String? _childFilter;
  int _activeView = 0;
  DateTime _calendarDate = DateTime.now();
  DateTimeRange? _dateRange;
  bool _loading = true;
  bool _loadingMore = false;
  bool _hasMore = false;
  int _page = 1;
  String? _error;
  List<Map<String, dynamic>> _plans = [];
  Map<String, dynamic> _summary = {};
  Map<String, dynamic> _options = {};

  String get _role => ref.read(authProvider).user?.role.toUpperCase() ?? '';
  bool get _isAdmin => _role == 'ADMIN' || _role == 'SUPER_ADMIN';
  bool get _isTeacher => _role == 'TEACHER';
  String get _title => _isAdmin
      ? 'Academic Lesson Plans'
      : _isTeacher
          ? 'My Lesson Planner'
          : _role == 'PARENT'
              ? "Child's Learning Plan"
              : 'My Learning Plan';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final repo = ref.read(lessonPlanRepositoryProvider);
      final results = await Future.wait([
        repo.loadPlans(
          search: _search.text,
          status: _filter,
          academicYear: _yearFilter,
          classRoomId: _classFilter,
          subjectId: _subjectFilter,
          teacherId: _teacherFilter,
          term: _termFilter,
          section: _sectionFilter,
          fromDate: _dateRange?.start.toUtc().toIso8601String(),
          toDate: _dateRange == null
              ? null
              : DateTime(_dateRange!.end.year, _dateRange!.end.month,
                      _dateRange!.end.day, 23, 59, 59)
                  .toUtc()
                  .toIso8601String(),
          childId: _childFilter,
        ),
        repo.summary(childId: _childFilter),
        repo.options()
      ]);
      if (!mounted) return;
      final pageMeta =
          Map<String, dynamic>.from(results[0]['meta'] as Map? ?? {});
      setState(() {
        _plans = (results[0]['items'] as List).cast<Map<String, dynamic>>();
        _page = 1;
        _hasMore = ((pageMeta['pages'] as num?)?.toInt() ?? 1) > 1;
        _summary = results[1];
        _options = results[2];
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = _readableError(error);
        _loading = false;
      });
    }
  }

  String _readableError(Object error) {
    if (error is DioException) {
      final status = error.response?.statusCode;
      final data = error.response?.data;
      final message = data is Map
          ? (data['message'] ?? data['error'])?.toString()
          : data?.toString();
      final endpoint = error.requestOptions.path;
      return [
        if (status != null) 'HTTP $status',
        if (message?.isNotEmpty == true) message!,
        if (endpoint.isNotEmpty) 'Endpoint: $endpoint',
        if (status == 403)
          'Check that this account is a School account with access to Lesson Plans.',
      ].join('\n');
    }
    return error.toString();
  }

  void _openSchoolDrawer() {
    final scaffold = _isAdmin
        ? AdminScaffold.scaffoldKey.currentState
        : ShellPage.shellScaffoldKey.currentState;
    if (scaffold?.hasDrawer ?? false) {
      scaffold!.openDrawer();
      return;
    }
    _message('School navigation drawer is unavailable on this screen.');
  }

  Future<void> _showFilters() async {
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => FractionallySizedBox(
        heightFactor: .78,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 18, 18, 28),
          children: [
            Row(children: [
              const Expanded(
                child: Text('Filter lesson plans',
                    style:
                        TextStyle(fontSize: 19, fontWeight: FontWeight.w800)),
              ),
              TextButton(
                onPressed: () {
                  setState(() {
                    _filter = null;
                    _yearFilter = null;
                    _classFilter = null;
                    _subjectFilter = null;
                    _teacherFilter = null;
                    _termFilter = null;
                    _sectionFilter = null;
                    _dateRange = null;
                    _childFilter = null;
                  });
                },
                child: const Text('Clear'),
              ),
            ]),
            const SizedBox(height: 12),
            _filters(),
            const SizedBox(height: 20),
            FilledButton(
              onPressed: () {
                Navigator.pop(context);
                _load();
              },
              child: const Text('Show lesson plans'),
            ),
          ],
        ),
      ),
    );
  }

  List<Map<String, dynamic>> get _visiblePlans {
    var plans = [..._plans];
    if (_filter != null) {
      plans = plans
          .where((plan) => plan['approvalStatus']?.toString() == _filter)
          .toList();
    }
    if (_activeView == 0) {
      plans.sort((a, b) =>
          (DateTime.tryParse(b['createdAt']?.toString() ?? '') ?? DateTime(0))
              .compareTo(DateTime.tryParse(a['createdAt']?.toString() ?? '') ??
                  DateTime(0)));
      return plans.take(5).toList();
    }
    if (_activeView == 2) {
      return plans.where((plan) {
        final date =
            DateTime.tryParse(plan['plannedStartDate']?.toString() ?? '')
                ?.toLocal();
        return date != null &&
            date.year == _calendarDate.year &&
            date.month == _calendarDate.month &&
            date.day == _calendarDate.day;
      }).toList();
    }
    if (_activeView == 3) {
      if (_isAdmin || _isTeacher) {
        return plans
            .where((plan) => const {
                  'SUBMITTED',
                  'UNDER_REVIEW',
                  'REVISION_REQUESTED'
                }.contains(plan['approvalStatus']?.toString()))
            .toList();
      }
      return plans.where((plan) {
        final date =
            DateTime.tryParse(plan['plannedStartDate']?.toString() ?? '');
        return plan['approvalStatus'] == 'APPROVED' &&
            date != null &&
            date.isAfter(DateTime.now());
      }).toList();
    }
    if (_activeView == 4) {
      return plans.where((plan) => plan['approvalStatus'] != 'DRAFT').toList();
    }
    return plans;
  }

  Future<void> _loadMore() async {
    if (_loading || _loadingMore || !_hasMore) return;
    setState(() => _loadingMore = true);
    try {
      final page = _page + 1;
      final result = await ref.read(lessonPlanRepositoryProvider).loadPlans(
            search: _search.text,
            status: _filter,
            academicYear: _yearFilter,
            classRoomId: _classFilter,
            subjectId: _subjectFilter,
            teacherId: _teacherFilter,
            term: _termFilter,
            section: _sectionFilter,
            fromDate: _dateRange?.start.toUtc().toIso8601String(),
            toDate: _dateRange == null
                ? null
                : DateTime(_dateRange!.end.year, _dateRange!.end.month,
                        _dateRange!.end.day, 23, 59, 59)
                    .toUtc()
                    .toIso8601String(),
            childId: _childFilter,
            page: page,
          );
      if (!mounted) return;
      final meta = Map<String, dynamic>.from(result['meta'] as Map? ?? {});
      setState(() {
        _plans = [
          ..._plans,
          ...(result['items'] as List).cast<Map<String, dynamic>>()
        ];
        _page = page;
        _hasMore = _page < ((meta['pages'] as num?)?.toInt() ?? _page);
      });
    } catch (error) {
      if (mounted) _message('Could not load more lesson plans: $error');
    } finally {
      if (mounted) setState(() => _loadingMore = false);
    }
  }

  Future<void> _createOrEdit([Map<String, dynamic>? initial]) async {
    final assignmentRows = (_options['assignments'] as List? ?? []).cast<Map>();
    if (assignmentRows.isEmpty) {
      _message(
          'No active class and subject assignments were found for your account.');
      return;
    }
    final result = await showModalBottomSheet<Map<String, dynamic>>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      builder: (context) => _LessonPlanForm(
          assignments: assignmentRows,
          templates: (_options['templates'] as List? ?? []).cast<Map>(),
          terms: (_options['terms'] as List? ?? []).cast<Map>(),
          academicYear: _options['academicYear']?.toString() ?? '',
          uploadFile: (file) =>
              ref.read(lessonPlanRepositoryProvider).uploadFile(file),
          initial: initial),
    );
    if (result == null || !mounted) return;
    try {
      await ref
          .read(lessonPlanRepositoryProvider)
          .save(result, id: initial?['id']?.toString());
      await _load();
      if (mounted) _message('Lesson plan saved as draft.');
    } catch (error) {
      if (mounted) _message('Could not save lesson plan: $error');
    }
  }

  Future<String?> _remarksDialog(String title) async {
    final controller = TextEditingController();
    final value = await showDialog<String>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(title),
              content: TextField(
                  controller: controller,
                  maxLines: 4,
                  decoration: const InputDecoration(
                      labelText: 'Remarks (required)',
                      border: OutlineInputBorder())),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () =>
                        Navigator.pop(context, controller.text.trim()),
                    child: const Text('Continue'))
              ],
            ));
    controller.dispose();
    if (value?.isEmpty == true) {
      _message('Please enter remarks.');
      return null;
    }
    return value;
  }

  Future<void> _review(String id, String decision) async {
    final remarks = decision == 'APPROVED'
        ? null
        : await _remarksDialog(decision == 'REJECTED'
            ? 'Reject lesson plan'
            : 'Request corrections');
    if (decision != 'APPROVED' && remarks == null) return;
    try {
      await ref
          .read(lessonPlanRepositoryProvider)
          .review(id, decision, remarks: remarks);
      await _load();
    } catch (error) {
      if (mounted) _message('Review failed: $error');
    }
  }

  Future<void> _progress(Map<String, dynamic> plan, String status) async {
    final notes = TextEditingController();
    final understanding = TextEditingController();
    final difficulties = TextEditingController();
    final details = await showDialog<Map<String, String>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(status == 'COMPLETED' ? 'Complete lesson' : 'Start lesson'),
        content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: notes,
              maxLines: 2,
              decoration: const InputDecoration(labelText: 'Teaching notes')),
          if (status == 'COMPLETED') ...[
            TextField(
                controller: understanding,
                maxLines: 2,
                decoration:
                    const InputDecoration(labelText: 'Student understanding')),
            TextField(
                controller: difficulties,
                maxLines: 2,
                decoration:
                    const InputDecoration(labelText: 'Learning difficulties')),
          ],
        ])),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel')),
          FilledButton(
              onPressed: () => Navigator.pop(context, {
                    'notes': notes.text.trim(),
                    'understanding': understanding.text.trim(),
                    'difficulties': difficulties.text.trim()
                  }),
              child: const Text('Save'))
        ],
      ),
    );
    notes.dispose();
    understanding.dispose();
    difficulties.dispose();
    if (details == null) return;
    try {
      await ref.read(lessonPlanRepositoryProvider).progress(
          plan['id'].toString(), status,
          notes: details['notes'],
          studentUnderstanding: details['understanding'],
          learningDifficulties: details['difficulties']);
      await _load();
    } catch (error) {
      if (mounted) _message('Could not update lesson progress: $error');
    }
  }

  Future<void> _showHistory(String id) async {
    try {
      final entries = await ref.read(lessonPlanRepositoryProvider).history(id);
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        builder: (context) => ListView(
          padding: const EdgeInsets.all(20),
          children: [
            const Text('Revision and approval history',
                style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            if (entries.isEmpty) const Text('No history recorded yet.'),
            for (final entry in entries)
              ListTile(
                contentPadding: EdgeInsets.zero,
                leading: const Icon(Icons.history),
                title: Text(
                    '${entry['action'] ?? 'Update'} · ${entry['actor'] is Map ? entry['actor']['name'] : 'User'}'),
                subtitle: Text([
                  if (entry['remarks']?.toString().isNotEmpty == true)
                    entry['remarks'].toString(),
                  if (entry['createdAt'] != null) _date(entry['createdAt']),
                ].join('\n')),
              ),
          ],
        ),
      );
    } catch (error) {
      if (mounted) _message('Could not load lesson history: $error');
    }
  }

  Future<void> _createHomework(Map<String, dynamic> plan) async {
    final title = TextEditingController();
    final description = TextEditingController();
    var dueDate = DateTime.now().add(const Duration(days: 7));
    final payload = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: const Text('Assign homework for this lesson'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              TextField(
                  controller: title,
                  decoration:
                      const InputDecoration(labelText: 'Homework title')),
              TextField(
                  controller: description,
                  minLines: 2,
                  maxLines: 5,
                  decoration: const InputDecoration(labelText: 'Instructions')),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await showDatePicker(
                      context: context,
                      initialDate: dueDate,
                      firstDate: DateTime.now(),
                      lastDate: DateTime.now().add(const Duration(days: 365)));
                  if (picked != null) setDialogState(() => dueDate = picked);
                },
                icon: const Icon(Icons.event),
                label: Text('Due ${DateFormat('d MMM yyyy').format(dueDate)}'),
              ),
            ]),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () {
                  if (title.text.trim().isEmpty ||
                      description.text.trim().isEmpty) {
                    return;
                  }
                  Navigator.pop(context, {
                    'title': title.text.trim(),
                    'description': description.text.trim(),
                    'dueDate': DateTime(
                            dueDate.year, dueDate.month, dueDate.day, 23, 59)
                        .toUtc()
                        .toIso8601String()
                  });
                },
                child: const Text('Assign')),
          ],
        ),
      ),
    );
    title.dispose();
    description.dispose();
    if (payload == null) return;
    try {
      await ref
          .read(lessonPlanRepositoryProvider)
          .createHomework(plan['id'].toString(), payload);
      await _load();
      if (mounted) _message('Homework assigned to this class.');
    } catch (error) {
      if (mounted) _message('Could not assign homework: $error');
    }
  }

  void _message(String value) => ScaffoldMessenger.of(context)
      .showSnackBar(SnackBar(content: Text(value)));

  Future<void> _openResource(String value) async {
    final uri = Uri.tryParse(value);
    if (uri == null || !const {'http', 'https'}.contains(uri.scheme)) {
      _message('This resource link is invalid.');
      return;
    }
    if (!await launchUrl(uri, mode: LaunchMode.externalApplication) &&
        mounted) {
      _message('Could not open this resource.');
    }
  }

  Future<void> _adminAction(String action) async {
    switch (action) {
      case 'reports':
        await _showReports();
        break;
      case 'terms':
        await _showTerms();
        break;
      case 'templates':
        await _showTemplates();
        break;
      case 'pdf':
        await _downloadReport('pdf');
        break;
      case 'excel':
        await _downloadReport('xlsx');
        break;
    }
  }

  Map<String, dynamic> _reportFilters() => {
        if (_search.text.trim().isNotEmpty) 'search': _search.text.trim(),
        if (_filter != null) 'status': _filter,
        if (_yearFilter != null) 'academicYear': _yearFilter,
        if (_termFilter != null) 'term': _termFilter,
        if (_classFilter != null) 'classRoomId': _classFilter,
        if (_sectionFilter != null) 'section': _sectionFilter,
        if (_subjectFilter != null) 'subjectId': _subjectFilter,
        if (_teacherFilter != null) 'teacherId': _teacherFilter,
        if (_dateRange != null)
          'fromDate': _dateRange!.start.toUtc().toIso8601String(),
        if (_dateRange != null)
          'toDate': DateTime(_dateRange!.end.year, _dateRange!.end.month,
                  _dateRange!.end.day, 23, 59, 59)
              .toUtc()
              .toIso8601String(),
      };

  Future<void> _downloadReport(String format) async {
    try {
      final bytes = await ref
          .read(lessonPlanRepositoryProvider)
          .exportReport(format, _reportFilters());
      if (bytes.isEmpty) throw const FormatException('The report was empty.');
      final date = DateFormat('yyyyMMdd').format(DateTime.now());
      await FileSaver.instance.saveFile(
        name: 'lesson-plans-$date',
        bytes: Uint8List.fromList(bytes),
        fileExtension: format,
        mimeType: format == 'pdf' ? MimeType.pdf : MimeType.other,
      );
      if (mounted) _message('Lesson plan $format report saved.');
    } catch (error) {
      if (mounted) _message('Could not export report: $error');
    }
  }

  Future<void> _showReports() async {
    try {
      final report = await ref
          .read(lessonPlanRepositoryProvider)
          .reports(_reportFilters());
      if (!mounted) return;
      final totals = Map<String, dynamic>.from(report['totals'] as Map? ?? {});
      final upcoming = (report['upcoming'] as List? ?? []).cast<Map>();
      final overdue = totals['overdue'] ?? 0;
      final yetToSubmit =
          (report['teachersYetToSubmit'] as List? ?? []).cast<Map>();
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        useSafeArea: true,
        builder: (context) => FractionallySizedBox(
          heightFactor: .9,
          child: ListView(padding: const EdgeInsets.all(18), children: [
            const Text('Academic monitoring and reports',
                style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold)),
            const SizedBox(height: 12),
            Text(
                'Plans: ${totals['total'] ?? 0}   Submitted: ${totals['submitted'] ?? 0}   Approved: ${totals['approved'] ?? 0}   Completed: ${totals['completed'] ?? 0}   Overdue: $overdue'),
            const SizedBox(height: 16),
            const Text('Class-wise plans',
                style: TextStyle(fontWeight: FontWeight.bold)),
            for (final row in (report['classWise'] as List? ?? []).cast<Map>())
              ListTile(
                  dense: true,
                  title: Text('${row['name'] ?? ''} ${row['section'] ?? ''}'),
                  trailing: Text('${row['plans'] ?? 0}')),
            const Text('Subject-wise coverage',
                style: TextStyle(fontWeight: FontWeight.bold)),
            for (final row
                in (report['subjectWise'] as List? ?? []).cast<Map>())
              ListTile(
                  dense: true,
                  title: Text(row['name']?.toString() ?? 'Subject'),
                  trailing: Text(
                      '${row['coveragePercent'] ?? 0}% · ${row['completed'] ?? 0}/${row['plans'] ?? 0}')),
            const Text('Teacher-wise progress',
                style: TextStyle(fontWeight: FontWeight.bold)),
            for (final row
                in (report['teacherWise'] as List? ?? []).cast<Map>())
              ListTile(
                  dense: true,
                  title: Text(row['teacher']?.toString() ?? 'Teacher'),
                  trailing: Text('${row['plans'] ?? 0} plans')),
            const Text('Teachers yet to submit',
                style: TextStyle(fontWeight: FontWeight.bold)),
            if (yetToSubmit.isEmpty)
              const Text(
                  'No overdue teacher submissions for a configured term.'),
            for (final teacher in yetToSubmit)
              ListTile(
                  dense: true,
                  title: Text(teacher['name']?.toString() ?? 'Teacher')),
            const Text('Upcoming lessons',
                style: TextStyle(fontWeight: FontWeight.bold)),
            if (upcoming.isEmpty) const Text('No upcoming approved lessons.'),
            for (final plan in upcoming)
              ListTile(
                  dense: true,
                  title: Text(plan['title']?.toString() ?? ''),
                  subtitle: Text(
                      '${(plan['subject'] as Map?)?['name'] ?? ''} · ${(plan['classRoom'] as Map?)?['name'] ?? ''} ${(plan['classRoom'] as Map?)?['section'] ?? ''} · ${_date(plan['plannedStartDate'])}')),
          ]),
        ),
      );
    } catch (error) {
      if (mounted) _message('Could not load academic report: $error');
    }
  }

  Future<void> _showTerms() async {
    try {
      final terms = await ref.read(lessonPlanRepositoryProvider).terms();
      if (!mounted) return;
      await showModalBottomSheet<void>(
        context: context,
        useSafeArea: true,
        builder: (context) =>
            ListView(padding: const EdgeInsets.all(18), children: [
          Row(children: [
            const Expanded(
                child: Text('Academic terms and deadlines',
                    style:
                        TextStyle(fontSize: 18, fontWeight: FontWeight.bold))),
            IconButton(
                onPressed: () {
                  Navigator.pop(context);
                  _editTerm();
                },
                icon: const Icon(Icons.add))
          ]),
          if (terms.isEmpty) const Text('No terms configured yet.'),
          for (final term in terms)
            ListTile(
                title: Text('${term['name']} · ${term['academicYear']}'),
                subtitle: Text(
                    '${_date(term['startDate'])} – ${_date(term['endDate'])} · Deadline ${_date(term['submissionDeadline'])}'),
                trailing: IconButton(
                    icon: const Icon(Icons.edit),
                    onPressed: () {
                      Navigator.pop(context);
                      _editTerm(term);
                    })),
        ]),
      );
    } catch (error) {
      if (mounted) _message('Could not load academic terms: $error');
    }
  }

  Future<void> _editTerm([Map<String, dynamic>? initial]) async {
    final year = TextEditingController(
        text: initial?['academicYear']?.toString() ??
            _options['academicYear']?.toString() ??
            '');
    final name =
        TextEditingController(text: initial?['name']?.toString() ?? 'Term 1');
    DateTime? start =
        DateTime.tryParse(initial?['startDate']?.toString() ?? '');
    DateTime? end = DateTime.tryParse(initial?['endDate']?.toString() ?? '');
    DateTime? deadline =
        DateTime.tryParse(initial?['submissionDeadline']?.toString() ?? '');
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (dialogContext) =>
          StatefulBuilder(builder: (context, setDialogState) {
        Future<void> pick(String field) async {
          final current = field == 'start'
              ? start
              : field == 'end'
                  ? end
                  : deadline;
          final selected = await showDatePicker(
              context: context,
              initialDate: current ?? DateTime.now(),
              firstDate: DateTime(2020),
              lastDate: DateTime(2100));
          if (selected != null) {
            setDialogState(() {
              if (field == 'start') start = selected;
              if (field == 'end') end = selected;
              if (field == 'deadline') deadline = selected;
            });
          }
        }

        return AlertDialog(
          title: Text(initial == null
              ? 'Configure academic term'
              : 'Edit academic term'),
          content: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
            TextField(
                controller: year,
                decoration: const InputDecoration(labelText: 'Academic year')),
            TextField(
                controller: name,
                decoration: const InputDecoration(labelText: 'Term name')),
            for (final item in [
              ('start', 'Start date', start),
              ('end', 'End date', end),
              ('deadline', 'Submission deadline', deadline)
            ])
              ListTile(
                  contentPadding: EdgeInsets.zero,
                  title: Text(item.$2),
                  subtitle: Text(item.$3 == null
                      ? 'Not set'
                      : _date(item.$3!.toIso8601String())),
                  trailing: IconButton(
                      onPressed: () => pick(item.$1),
                      icon: const Icon(Icons.calendar_month))),
          ])),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(dialogContext),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () {
                  if (year.text.trim().isEmpty ||
                      name.text.trim().isEmpty ||
                      start == null ||
                      end == null) {
                    return;
                  }
                  Navigator.pop(dialogContext, {
                    'academicYear': year.text.trim(),
                    'name': name.text.trim(),
                    'startDate': start!.toUtc().toIso8601String(),
                    'endDate': end!.toUtc().toIso8601String(),
                    if (deadline != null)
                      'submissionDeadline': deadline!.toUtc().toIso8601String()
                  });
                },
                child: const Text('Save'))
          ],
        );
      }),
    );
    year.dispose();
    name.dispose();
    if (result == null) return;
    try {
      await ref
          .read(lessonPlanRepositoryProvider)
          .saveTerm(result, id: initial?['id']?.toString());
      await _showTerms();
    } catch (error) {
      if (mounted) _message('Could not save academic term: $error');
    }
  }

  Future<void> _showTemplates() async {
    try {
      final templates =
          await ref.read(lessonPlanRepositoryProvider).templates();
      if (!mounted) return;
      await showModalBottomSheet<void>(
          context: context,
          useSafeArea: true,
          builder: (context) =>
              ListView(padding: const EdgeInsets.all(18), children: [
                Row(children: [
                  const Expanded(
                      child: Text('Lesson plan templates',
                          style: TextStyle(
                              fontSize: 18, fontWeight: FontWeight.bold))),
                  IconButton(
                      onPressed: () {
                        Navigator.pop(context);
                        _createTemplate();
                      },
                      icon: const Icon(Icons.add))
                ]),
                if (templates.isEmpty) const Text('No templates created yet.'),
                for (final template in templates)
                  ListTile(
                      leading: const Icon(Icons.description_outlined),
                      title: Text(template['name']?.toString() ?? ''),
                      subtitle: Text(template['description']?.toString() ??
                          'School lesson template')),
              ]));
    } catch (error) {
      if (mounted) _message('Could not load templates: $error');
    }
  }

  Future<void> _createTemplate() async {
    final name = TextEditingController();
    final description = TextEditingController();
    final result = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Create lesson template'),
                content: Column(mainAxisSize: MainAxisSize.min, children: [
                  TextField(
                      controller: name,
                      decoration:
                          const InputDecoration(labelText: 'Template name')),
                  TextField(
                      controller: description,
                      decoration:
                          const InputDecoration(labelText: 'Description'))
                ]),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Save'))
                ]));
    if (result == true && name.text.trim().isNotEmpty) {
      try {
        await ref.read(lessonPlanRepositoryProvider).createTemplate({
          'name': name.text.trim(),
          'description': description.text.trim(),
          'content': {
            'learningObjectives': '',
            'previousKnowledge': '',
            'teachingMethodology': '',
            'teachingAids': '',
            'learningMaterials': '',
            'classroomActivities': '',
            'studentActivities': '',
            'homework': '',
            'assessmentMethod': '',
            'expectedLearningOutcomes': '',
            'referenceMaterials': ''
          }
        });
        await _showTemplates();
      } catch (error) {
        if (mounted) _message('Could not save template: $error');
      }
    }
    name.dispose();
    description.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1100
        ? 4
        : width >= 650
            ? 2
            : 1;
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      appBar: AppBar(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          toolbarHeight: 58,
          shape: const RoundedRectangleBorder(
            borderRadius: BorderRadius.vertical(bottom: Radius.circular(16)),
          ),
          leading: IconButton(
            tooltip: 'Open school navigation',
            icon: const Icon(Icons.menu_rounded),
            onPressed: _openSchoolDrawer,
          ),
          title: Text(_title),
          actions: [
            IconButton(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                tooltip: 'Refresh'),
            if (_isAdmin)
              PopupMenuButton<String>(
                onSelected: _adminAction,
                itemBuilder: (context) => const [
                  PopupMenuItem(
                      value: 'reports', child: Text('Academic reports')),
                  PopupMenuItem(value: 'pdf', child: Text('Export PDF')),
                  PopupMenuItem(value: 'excel', child: Text('Export Excel')),
                  PopupMenuItem(
                      value: 'terms',
                      child: Text('Academic terms and deadlines')),
                  PopupMenuItem(
                      value: 'templates', child: Text('Lesson templates')),
                ],
              ),
          ],
          bottom: PreferredSize(
            preferredSize: const Size.fromHeight(62),
            child: _searchAndFilter(),
          )),
      floatingActionButton: _isTeacher
          ? FloatingActionButton.extended(
              onPressed: () => _createOrEdit(),
              backgroundColor: _navy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Create plan'))
          : null,
      body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? _failure()
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: NotificationListener<ScrollNotification>(
                        onNotification: (notification) {
                          if (notification.metrics.pixels >=
                              notification.metrics.maxScrollExtent - 300) {
                            unawaited(_loadMore());
                          }
                          return false;
                        },
                        child: CustomScrollView(slivers: [
                          SliverToBoxAdapter(child: _viewTabs()),
                          if (_isAdmin)
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                              sliver:
                                  SliverToBoxAdapter(child: _academicContext()),
                            ),
                          if (_activeView == 0)
                            SliverPadding(
                                padding: EdgeInsets.fromLTRB(
                                    16, _isAdmin ? 0 : 16, 16, 8),
                                sliver: SliverToBoxAdapter(
                                    child: _summaryCards(columns))),
                          if (_activeView == 0 && _isTeacher)
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              sliver:
                                  SliverToBoxAdapter(child: _teacherSchedule()),
                            ),
                          if (_activeView == 0 && !_isTeacher && !_isAdmin)
                            SliverPadding(
                              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
                              sliver:
                                  SliverToBoxAdapter(child: _learnerOverview()),
                            ),
                          if (_activeView == 2)
                            SliverToBoxAdapter(child: _calendarPicker()),
                          SliverPadding(
                            padding: const EdgeInsets.fromLTRB(18, 8, 18, 12),
                            sliver: SliverToBoxAdapter(
                              child: Row(children: [
                                Expanded(
                                  child: Text(
                                    _activeView == 0
                                        ? 'Recent plans'
                                        : _activeView == 1
                                            ? (_isTeacher
                                                ? 'My lesson plans'
                                                : 'Lesson plans')
                                            : _activeView == 2
                                                ? DateFormat('EEEE, d MMMM')
                                                    .format(_calendarDate)
                                                : _activeView == 3
                                                    ? 'Pending review'
                                                    : 'Plan history',
                                    style: const TextStyle(
                                        fontSize: 17,
                                        fontWeight: FontWeight.w800,
                                        color: _navy),
                                  ),
                                ),
                                if (_activeView == 0 && _plans.length > 5)
                                  TextButton(
                                    onPressed: () =>
                                        setState(() => _activeView = 1),
                                    child: const Text('View all'),
                                  ),
                              ]),
                            ),
                          ),
                          if (_visiblePlans.isEmpty)
                            SliverFillRemaining(
                                hasScrollBody: false,
                                child: Center(
                                    child: Text(
                                        _activeView == 2
                                            ? 'No lessons planned for this day'
                                            : _activeView == 3
                                                ? 'No plans are waiting for review'
                                                : 'No lesson plans found',
                                        style: TextStyle(
                                            color: Colors.blueGrey.shade600))))
                          else
                            SliverPadding(
                                padding:
                                    const EdgeInsets.fromLTRB(16, 4, 16, 96),
                                sliver: SliverList.builder(
                                    itemCount: _visiblePlans.length,
                                    itemBuilder: (context, index) =>
                                        _planCard(_visiblePlans[index]))),
                          if (_loadingMore)
                            const SliverToBoxAdapter(
                                child: Padding(
                                    padding: EdgeInsets.all(16),
                                    child: Center(
                                        child: CircularProgressIndicator()))),
                        ]),
                      ),
                    )),
    );
  }

  Widget _failure() => ListView(padding: const EdgeInsets.all(28), children: [
        const Icon(Icons.cloud_off, size: 48),
        const SizedBox(height: 12),
        Text('Could not load lesson plans.\n$_error',
            textAlign: TextAlign.center),
        const SizedBox(height: 12),
        Center(
            child: FilledButton(onPressed: _load, child: const Text('Retry')))
      ]);

  Widget _summaryCards(int columns) {
    final visibleKeys = _isAdmin
        ? const [
            ('Total plans', 'total'),
            ('Submitted', 'submitted'),
            ('Pending drafts', 'drafts'),
            ('Approved', 'approved'),
            ('Rejected', 'rejected'),
            ('Revisions', 'revisions'),
            ('Completed', 'completed'),
            ('Overdue', 'overdue'),
            ('Teachers yet to submit', 'teachersYetToSubmit')
          ]
        : _isTeacher
            ? const [
                ('My plans', 'total'),
                ('Drafts', 'drafts'),
                ('Submitted', 'submitted'),
                ('Approved', 'approved'),
                ('Upcoming lessons', 'upcoming'),
                ('Revisions', 'revisions'),
                ('Completed', 'completed')
              ]
            : const [
                ('Today’s lessons', 'today'),
                ('Upcoming lessons', 'upcoming'),
                ('Completed topics', 'completed'),
                ('Pending homework', 'pendingHomework'),
              ];
    return LayoutBuilder(
        builder: (context, constraints) => Wrap(
            spacing: 10,
            runSpacing: 10,
            children: visibleKeys
                .map((item) => SizedBox(
                    width:
                        (constraints.maxWidth - 10 * (columns - 1)) / columns,
                    child: _metric(item.$1, _summary[item.$2] ?? 0)))
                .toList()));
  }

  Widget _academicContext() {
    final now = DateTime.now();
    final terms = (_options['terms'] as List? ?? []).whereType<Map>();
    Map? currentTerm;
    for (final term in terms) {
      final start = DateTime.tryParse(term['startDate']?.toString() ?? '');
      final end = DateTime.tryParse(term['endDate']?.toString() ?? '');
      if (start != null &&
          end != null &&
          !now.isBefore(start) &&
          !now.isAfter(end)) {
        currentTerm = term;
        break;
      }
    }
    final year = _options['academicYear']?.toString();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFE2E8F0)),
        borderRadius: BorderRadius.circular(10),
      ),
      child: Wrap(spacing: 18, runSpacing: 8, children: [
        _overviewItem('Academic year',
            year?.isNotEmpty == true ? year! : 'Not configured'),
        _overviewItem('Current term',
            currentTerm?['name']?.toString() ?? 'No active term'),
        _overviewItem('Month', DateFormat('MMMM yyyy').format(now)),
      ]),
    );
  }

  Widget _overviewItem(String label, String value) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(label,
              style: TextStyle(color: Colors.blueGrey.shade600, fontSize: 12)),
          const SizedBox(height: 3),
          Text(value, style: const TextStyle(fontWeight: FontWeight.w700)),
        ],
      );

  Widget _metric(String label, dynamic count) {
    final (icon, color) = switch (label.toLowerCase()) {
      final value when value.contains('draft') => (
          Icons.edit_note_rounded,
          const Color(0xFFF59E0B)
        ),
      final value when value.contains('submitted') => (
          Icons.send_rounded,
          const Color(0xFF7C3AED)
        ),
      final value when value.contains('approved') => (
          Icons.check_circle_outline_rounded,
          const Color(0xFF10B981)
        ),
      final value when value.contains('revision') || value.contains('reject') =>
        (Icons.restart_alt_rounded, const Color(0xFFF97316)),
      final value when value.contains('completed') => (
          Icons.verified_rounded,
          const Color(0xFF2563EB)
        ),
      final value when value.contains('upcoming') || value.contains('today') =>
        (Icons.calendar_month_rounded, const Color(0xFF14B8A6)),
      final value when value.contains('overdue') || value.contains('pending') =>
        (Icons.hourglass_bottom_rounded, const Color(0xFFEF4444)),
      _ => (Icons.auto_stories_rounded, const Color(0xFF3B82F6)),
    };
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: const Color(0xFFEAECF1)),
        borderRadius: BorderRadius.circular(16),
        boxShadow: const [
          BoxShadow(
              color: Color(0x080F172A), blurRadius: 14, offset: Offset(0, 5)),
        ],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
            child: Text(label,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: Color(0xFF667085))),
          ),
          Container(
            width: 31,
            height: 31,
            decoration: BoxDecoration(
                color: color.withValues(alpha: .12),
                borderRadius: BorderRadius.circular(9)),
            child: Icon(icon, size: 18, color: color),
          ),
        ]),
        const SizedBox(height: 5),
        Text('$count',
            style: const TextStyle(
                fontSize: 27,
                height: 1.1,
                fontWeight: FontWeight.w800,
                color: _navy)),
        const SizedBox(height: 11),
        ClipRRect(
          borderRadius: BorderRadius.circular(9),
          child: LinearProgressIndicator(
            minHeight: 4,
            value:
                (count is num && count > 0) ? (count / 12).clamp(.12, 1) : .05,
            backgroundColor: const Color(0xFFEDF0F5),
            valueColor: AlwaysStoppedAnimation(color),
          ),
        ),
      ]),
    );
  }

  Widget _teacherSchedule() {
    final today = DateTime.now().weekday;
    final schedule = (_options['schedule'] as List? ?? [])
        .where((entry) =>
            entry is Map && (entry['dayOfWeek'] as num?)?.toInt() == today)
        .toList()
      ..sort((a, b) =>
          ((a as Map)['period'] as num).compareTo((b as Map)['period'] as num));
    final planned = _plans
        .where((plan) => plan['approvalStatus'] == 'APPROVED')
        .take(5)
        .toList();
    if (schedule.isEmpty && planned.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (schedule.isNotEmpty)
        const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text("Today's teaching schedule",
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700))),
      if (schedule.isNotEmpty)
        SizedBox(
            height: 112,
            child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: schedule.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, index) {
                  final item =
                      Map<String, dynamic>.from(schedule[index] as Map);
                  final classroom = Map<String, dynamic>.from(
                      item['classRoom'] as Map? ?? {});
                  return Container(
                      width: 220,
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          borderRadius: BorderRadius.circular(10)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                                'Period ${item['period'] ?? ''} · ${item['subject'] ?? ''}',
                                style: const TextStyle(
                                    fontWeight: FontWeight.w700)),
                            const Spacer(),
                            Text(
                                '${classroom['name'] ?? ''} ${classroom['section'] ?? ''}'),
                            Text(
                                '${item['startTime'] ?? ''} – ${item['endTime'] ?? ''}',
                                style: TextStyle(
                                    color: Colors.blueGrey.shade700,
                                    fontSize: 12))
                          ]));
                })),
      if (planned.isNotEmpty) ...[
        const SizedBox(height: 12),
        const Text('Planned lesson topics',
            style: TextStyle(fontSize: 15, fontWeight: FontWeight.w700)),
        for (final plan in planned)
          ListTile(
            contentPadding: EdgeInsets.zero,
            dense: true,
            leading: const Icon(Icons.auto_stories_outlined),
            title: Text(plan['topic']?.toString() ??
                plan['title']?.toString() ??
                'Lesson'),
            subtitle: Text(
                '${(plan['subject'] as Map?)?['name'] ?? 'Subject'} · ${_date(plan['plannedStartDate'])}'),
          ),
      ],
    ]);
  }

  Widget _learnerOverview() {
    final classRoom =
        Map<String, dynamic>.from(_options['classRoom'] as Map? ?? {});
    final children = (_options['children'] as List? ?? []).cast<Map>();
    final selectedChild = children
        .where((child) => child['id']?.toString() == _childFilter)
        .toList();
    final selectedName = selectedChild.isNotEmpty
        ? '${selectedChild.first['name']} · ${selectedChild.first['class']}'
        : null;
    final coverage = (_summary['coverageBySubject'] as List? ?? []).cast<Map>();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      if (_role == 'STUDENT' && classRoom.isNotEmpty)
        Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(
                'Class ${classRoom['name']} · Section ${classRoom['section']}',
                style: const TextStyle(fontWeight: FontWeight.w600))),
      if (selectedName != null)
        Padding(
            padding: const EdgeInsets.only(bottom: 8),
            child: Text(selectedName,
                style: const TextStyle(fontWeight: FontWeight.w600))),
      if (coverage.isNotEmpty) ...[
        const Padding(
            padding: EdgeInsets.only(bottom: 8),
            child: Text('Subject coverage',
                style: TextStyle(fontWeight: FontWeight.w700))),
        Wrap(
            spacing: 8,
            runSpacing: 8,
            children: coverage.map((item) {
              final percent =
                  ((item['coveragePercent'] as num?)?.toDouble() ?? 0)
                      .clamp(0, 100);
              final width = MediaQuery.sizeOf(context).width >= 650
                  ? 260.0
                  : MediaQuery.sizeOf(context).width - 32;
              return SizedBox(
                  width: width,
                  child: Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          border: Border.all(color: const Color(0xFFE2E8F0)),
                          borderRadius: BorderRadius.circular(10)),
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Row(children: [
                              Expanded(
                                  child: Text(
                                      item['subject']?.toString() ?? 'Subject',
                                      style: const TextStyle(
                                          fontWeight: FontWeight.w600))),
                              Text('${percent.toStringAsFixed(0)}%')
                            ]),
                            const SizedBox(height: 8),
                            LinearProgressIndicator(value: percent / 100),
                            const SizedBox(height: 4),
                            Text(
                                '${item['completed'] ?? 0} of ${item['planned'] ?? 0} lessons completed',
                                style: TextStyle(
                                    color: Colors.blueGrey.shade700,
                                    fontSize: 12))
                          ])));
            }).toList()),
      ],
    ]);
  }

  Widget _filters() => LayoutBuilder(
      builder: (context, box) => Wrap(
              spacing: 10,
              runSpacing: 8,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                if (_isAdmin)
                  DropdownButton<String?>(
                      value: _filter,
                      hint: const Text('All statuses'),
                      items: const [
                        DropdownMenuItem(
                            value: null, child: Text('All statuses')),
                        DropdownMenuItem(
                            value: 'SUBMITTED', child: Text('Submitted')),
                        DropdownMenuItem(
                            value: 'APPROVED', child: Text('Approved')),
                        DropdownMenuItem(
                            value: 'REVISION_REQUESTED',
                            child: Text('Revision requested')),
                        DropdownMenuItem(
                            value: 'REJECTED', child: Text('Rejected'))
                      ],
                      onChanged: (value) {
                        setState(() => _filter = value);
                        _load();
                      }),
                if (_isTeacher)
                  DropdownButton<String?>(
                    value: _filter,
                    hint: const Text('All statuses'),
                    items: const [
                      DropdownMenuItem(
                          value: null, child: Text('All statuses')),
                      DropdownMenuItem(value: 'DRAFT', child: Text('Draft')),
                      DropdownMenuItem(
                          value: 'SUBMITTED', child: Text('Submitted')),
                      DropdownMenuItem(
                          value: 'APPROVED', child: Text('Approved')),
                      DropdownMenuItem(
                          value: 'REVISION_REQUESTED',
                          child: Text('Revision requested')),
                      DropdownMenuItem(
                          value: 'REJECTED', child: Text('Rejected')),
                    ],
                    onChanged: (value) => setState(() => _filter = value),
                  ),
                if (_isAdmin)
                  _filterDropdown(
                    'Academic year',
                    _yearFilter,
                    (_options['academicYears'] as List? ?? [])
                        .map((value) =>
                            {'id': value.toString(), 'name': value.toString()})
                        .toList(),
                    (value) => setState(() {
                      _yearFilter = value;
                      _termFilter = null;
                    }),
                  ),
                if (_isAdmin)
                  _filterDropdown(
                    'Term',
                    _selectedTermKey(),
                    (_options['terms'] as List? ?? [])
                        .cast<Map>()
                        .map((term) => {
                              'id': '${term['academicYear']}|${term['name']}',
                              'name':
                                  '${term['name']} · ${term['academicYear']}'
                            })
                        .toList(),
                    (value) {
                      if (value == null) {
                        setState(() => _termFilter = null);
                      } else {
                        final parts = value.split('|');
                        setState(() {
                          _yearFilter = parts.first;
                          _termFilter = parts.last;
                        });
                      }
                    },
                  ),
                if (_isAdmin)
                  _filterDropdown(
                    'Class',
                    _classFilter,
                    (_options['classes'] as List? ?? []).cast<Map>(),
                    (value) => setState(() => _classFilter = value),
                  ),
                if (_isAdmin)
                  _filterDropdown(
                    'Section',
                    _sectionFilter,
                    (_options['classes'] as List? ?? [])
                        .cast<Map>()
                        .map((classRoom) => classRoom['section']?.toString())
                        .where((section) =>
                            section != null &&
                            (_classFilter == null ||
                                (_options['classes'] as List).cast<Map>().any(
                                    (item) =>
                                        item['id'] == _classFilter &&
                                        item['section'] == section)))
                        .toSet()
                        .map((section) => {'id': section!, 'name': section})
                        .toList(),
                    (value) => setState(() => _sectionFilter = value),
                  ),
                if (_isAdmin)
                  _filterDropdown(
                    'Subject',
                    _subjectFilter,
                    (_options['subjects'] as List? ?? []).cast<Map>(),
                    (value) => setState(() => _subjectFilter = value),
                  ),
                if (_isAdmin)
                  _filterDropdown(
                    'Teacher',
                    _teacherFilter,
                    (_options['teachers'] as List? ?? []).cast<Map>(),
                    (value) => setState(() => _teacherFilter = value),
                  ),
                if (_isAdmin)
                  OutlinedButton.icon(
                    onPressed: () async {
                      final selection = await showDateRangePicker(
                        context: context,
                        firstDate: DateTime(2020),
                        lastDate: DateTime(2100),
                        initialDateRange: _dateRange,
                      );
                      if (selection != null && mounted) {
                        setState(() => _dateRange = selection);
                        _load();
                      }
                    },
                    icon: const Icon(Icons.date_range),
                    label: Text(_dateRange == null
                        ? 'Date range'
                        : '${_date(_dateRange!.start.toIso8601String())} – ${_date(_dateRange!.end.toIso8601String())}'),
                  ),
                if (_isAdmin &&
                    (_yearFilter != null ||
                        _termFilter != null ||
                        _classFilter != null ||
                        _sectionFilter != null ||
                        _subjectFilter != null ||
                        _teacherFilter != null ||
                        _dateRange != null))
                  TextButton(
                      onPressed: () {
                        setState(() {
                          _yearFilter = null;
                          _termFilter = null;
                          _classFilter = null;
                          _sectionFilter = null;
                          _subjectFilter = null;
                          _teacherFilter = null;
                          _dateRange = null;
                        });
                        _load();
                      },
                      child: const Text('Clear filters')),
                if (_role == 'PARENT')
                  _filterDropdown(
                      'Child',
                      _childFilter,
                      (_options['children'] as List? ?? []).cast<Map>(),
                      (value) => setState(() => _childFilter = value)),
              ]));

  Widget _searchAndFilter() => Padding(
        padding: const EdgeInsets.fromLTRB(16, 2, 16, 14),
        child: Row(children: [
          Expanded(
            child: TextField(
              controller: _search,
              textInputAction: TextInputAction.search,
              onSubmitted: (_) => _load(),
              style: const TextStyle(color: Color(0xFF172554), fontSize: 14),
              decoration: InputDecoration(
                hintText: _isTeacher
                    ? 'Search by title, subject, chapter...'
                    : 'Search lessons...',
                hintStyle: const TextStyle(color: Color(0xFF8792A7)),
                prefixIcon: const Icon(Icons.search, color: Color(0xFF64748B)),
                suffixIcon: IconButton(
                  tooltip: 'Clear search',
                  onPressed: () {
                    _search.clear();
                    _load();
                  },
                  icon: const Icon(Icons.close, size: 18),
                ),
                filled: true,
                fillColor: Colors.white,
                contentPadding: const EdgeInsets.symmetric(vertical: 13),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(13),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          const SizedBox(width: 10),
          Material(
            color: Colors.white,
            borderRadius: BorderRadius.circular(13),
            child: IconButton(
              tooltip: 'Filter lesson plans',
              onPressed: _showFilters,
              icon: const Icon(Icons.tune_rounded, color: _navy),
            ),
          ),
        ]),
      );

  Widget _viewTabs() {
    final labels = [
      'Overview',
      _isTeacher
          ? 'My Plans'
          : _isAdmin
              ? 'All Plans'
              : 'Learning Plans',
      'Calendar',
      _isAdmin
          ? 'Pending Reviews'
          : _isTeacher
              ? 'Pending'
              : 'Upcoming',
      'History',
    ];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 9),
      child: Row(
        children: [
          for (var index = 0; index < labels.length; index++) ...[
            if (index > 0) const SizedBox(width: 8),
            ChoiceChip(
              label: Text(labels[index]),
              selected: _activeView == index,
              showCheckmark: false,
              selectedColor: _navy,
              backgroundColor: Colors.white,
              side: BorderSide(
                color: _activeView == index ? _navy : const Color(0xFFE7EAF0),
              ),
              labelStyle: TextStyle(
                color: _activeView == index ? Colors.white : _navy,
                fontSize: 12,
                fontWeight: FontWeight.w700,
              ),
              onSelected: (_) => setState(() => _activeView = index),
            ),
          ],
        ],
      ),
    );
  }

  Widget _calendarPicker() {
    final monday =
        _calendarDate.subtract(Duration(days: _calendarDate.weekday - 1));
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 8, 16, 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE9ECF2)),
      ),
      child: Column(children: [
        Row(children: [
          IconButton(
            onPressed: () => setState(() => _calendarDate =
                _calendarDate.subtract(const Duration(days: 7))),
            icon: const Icon(Icons.chevron_left_rounded),
          ),
          Expanded(
            child: Text(DateFormat('MMMM yyyy').format(_calendarDate),
                textAlign: TextAlign.center,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, color: _navy)),
          ),
          IconButton(
            onPressed: () => setState(() =>
                _calendarDate = _calendarDate.add(const Duration(days: 7))),
            icon: const Icon(Icons.chevron_right_rounded),
          ),
        ]),
        Row(
          children: List.generate(7, (index) {
            final date = monday.add(Duration(days: index));
            final selected = date.year == _calendarDate.year &&
                date.month == _calendarDate.month &&
                date.day == _calendarDate.day;
            final hasPlan = _plans.any((plan) {
              final planned =
                  DateTime.tryParse(plan['plannedStartDate']?.toString() ?? '')
                      ?.toLocal();
              return planned?.year == date.year &&
                  planned?.month == date.month &&
                  planned?.day == date.day;
            });
            return Expanded(
              child: InkWell(
                borderRadius: BorderRadius.circular(12),
                onTap: () => setState(() => _calendarDate = date),
                child: Container(
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: selected ? _navy : Colors.transparent,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Column(children: [
                    Text(DateFormat('E').format(date).substring(0, 1),
                        style: TextStyle(
                            fontSize: 11,
                            color:
                                selected ? Colors.white70 : Colors.blueGrey)),
                    const SizedBox(height: 4),
                    Text('${date.day}',
                        style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: selected ? Colors.white : _navy)),
                    const SizedBox(height: 4),
                    Container(
                        width: 4,
                        height: 4,
                        decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: hasPlan
                                ? (selected
                                    ? Colors.white
                                    : const Color(0xFF2563EB))
                                : Colors.transparent)),
                  ]),
                ),
              ),
            );
          }),
        ),
      ]),
    );
  }

  String? _selectedTermKey() {
    final terms = (_options['terms'] as List? ?? []).cast<Map>();
    final matching = terms
        .where((term) =>
            term['name']?.toString() == _termFilter &&
            (_yearFilter == null ||
                _yearFilter!.isEmpty ||
                term['academicYear']?.toString() == _yearFilter))
        .toList();
    return matching.isEmpty
        ? null
        : '${matching.first['academicYear']}|${matching.first['name']}';
  }

  Widget _filterDropdown(String label, String? current, List<Map> rows,
      ValueChanged<String?> onChanged) {
    final validRows = rows.where((row) => row['id'] != null).toList();
    final selectedExists =
        validRows.any((row) => row['id'].toString() == current);
    return InputDecorator(
      decoration: const InputDecoration(
          contentPadding: EdgeInsets.symmetric(horizontal: 10, vertical: 2),
          border: OutlineInputBorder()),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          value: selectedExists ? current : null,
          hint: Text(label),
          isDense: true,
          items: validRows.map((row) {
            final title = label == 'Class'
                ? '${row['name'] ?? ''} ${row['section'] ?? ''}'
                : label == 'Child'
                    ? '${row['name'] ?? ''}${(row['class'] ?? '').toString().isEmpty ? '' : ' · ${row['class']}'}'
                    : row['name']?.toString() ?? '';
            return DropdownMenuItem(
                value: row['id'].toString(),
                child: Text(title, overflow: TextOverflow.ellipsis));
          }).toList(),
          onChanged: (value) {
            onChanged(value);
            _load();
          },
        ),
      ),
    );
  }

  Widget _planCard(Map<String, dynamic> plan) {
    final classRoom = plan['classRoom'] is Map
        ? Map<String, dynamic>.from(plan['classRoom'] as Map)
        : <String, dynamic>{};
    final subject = plan['subject'] is Map
        ? Map<String, dynamic>.from(plan['subject'] as Map)
        : <String, dynamic>{};
    final teacher = plan['teacher'] is Map
        ? Map<String, dynamic>.from(plan['teacher'] as Map)
        : <String, dynamic>{};
    final approval = plan['approvalStatus']?.toString() ?? 'DRAFT';
    final execution = plan['executionStatus']?.toString() ?? 'NOT_STARTED';
    final content = plan['content'] is Map
        ? Map<String, dynamic>.from(plan['content'] as Map)
        : <String, dynamic>{};
    return Card(
        margin: const EdgeInsets.only(bottom: 14),
        color: Colors.white,
        elevation: 1,
        shadowColor: const Color(0x110F172A),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE9ECF2))),
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: const Color(0xFFEEF2FF),
                    borderRadius: BorderRadius.circular(13),
                  ),
                  child: const Icon(Icons.auto_stories_rounded,
                      color: Color(0xFF4F46E5), size: 23),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Wrap(spacing: 7, runSpacing: 6, children: [
                        Text(
                          plan['title']?.toString() ??
                              plan['topic']?.toString() ??
                              'Lesson',
                          style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w800,
                              color: _navy),
                        ),
                        _statusChip(approval),
                        if (approval == 'APPROVED') _statusChip(execution),
                      ]),
                      const SizedBox(height: 5),
                      Text(
                        '${subject['name'] ?? 'Subject'}  ·  ${classRoom['name'] ?? ''} ${classRoom['section'] ?? ''}${_isAdmin ? '  ·  ${teacher['name'] ?? ''}' : ''}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            color: Colors.blueGrey.shade700, fontSize: 12),
                      ),
                    ],
                  ),
                ),
                if (_isAdmin || _isTeacher)
                  IconButton(
                    tooltip: 'View plan history',
                    visualDensity: VisualDensity.compact,
                    onPressed: () => _showHistory(plan['id'].toString()),
                    icon: const Icon(Icons.more_vert_rounded),
                  ),
              ]),
              const SizedBox(height: 5),
              Text(
                  '${plan['chapterName'] ?? plan['unitName'] ?? 'Topic'}: ${plan['topic'] ?? ''}',
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style:
                      const TextStyle(fontSize: 13, color: Color(0xFF344054))),
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.calendar_today_rounded,
                    size: 14, color: Color(0xFF667085)),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    '${_date(plan['plannedStartDate'])} – ${_date(plan['plannedEndDate'])}',
                    style:
                        const TextStyle(fontSize: 12, color: Color(0xFF475467)),
                  ),
                ),
              ]),
              if ((content['learningObjectives'] ?? content['objectives'])
                      ?.toString()
                      .isNotEmpty ==
                  true) ...[
                const SizedBox(height: 8),
                Text(
                    'Objectives: ${content['learningObjectives'] ?? content['objectives']}',
                    maxLines: 3,
                    overflow: TextOverflow.ellipsis)
              ],
              const SizedBox(height: 9),
              Row(children: [
                Text(
                  execution == 'COMPLETED'
                      ? '100%'
                      : execution == 'IN_PROGRESS'
                          ? '50%'
                          : '0%',
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w700, color: _navy),
                ),
                const SizedBox(width: 9),
                Expanded(
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(8),
                    child: LinearProgressIndicator(
                      minHeight: 4,
                      value: execution == 'COMPLETED'
                          ? 1
                          : execution == 'IN_PROGRESS'
                              ? .5
                              : 0,
                      backgroundColor: const Color(0xFFEDF0F5),
                      valueColor:
                          const AlwaysStoppedAnimation(Color(0xFF10B981)),
                    ),
                  ),
                ),
              ]),
              if ((plan['reviewRemarks'] ?? '').toString().isNotEmpty) ...[
                const SizedBox(height: 8),
                Text('Review: ${plan['reviewRemarks']}',
                    style: const TextStyle(color: Colors.deepOrange))
              ],
              if (!_isAdmin && !_isTeacher) ...[
                for (final key in const [
                  'previousKnowledge',
                  'teachingMethodology',
                  'teachingAids',
                  'learningMaterials',
                  'classroomActivities',
                  'studentActivities',
                  'homework',
                  'assessmentMethod',
                  'expectedLearningOutcomes',
                  'referenceMaterials'
                ])
                  if ((content[key] ?? '').toString().trim().isNotEmpty)
                    Padding(
                        padding: const EdgeInsets.only(top: 5),
                        child: Text('${_label(key)}: ${content[key]}')),
                if ((plan['attachmentUrls'] as List? ?? []).isNotEmpty)
                  ...((plan['attachmentUrls'] as List).asMap().entries.map(
                        (entry) => Align(
                          alignment: Alignment.centerLeft,
                          child: TextButton.icon(
                            onPressed: () =>
                                _openResource(entry.value.toString()),
                            icon: const Icon(Icons.attach_file),
                            label: Text('Learning resource ${entry.key + 1}'),
                          ),
                        ),
                      )),
                if ((plan['homeworkAssignments'] as List? ?? [])
                    .isNotEmpty) ...[
                  const SizedBox(height: 8),
                  const Text('Homework',
                      style: TextStyle(fontWeight: FontWeight.w700)),
                  for (final homework
                      in (plan['homeworkAssignments'] as List).whereType<Map>())
                    ListTile(
                      contentPadding: EdgeInsets.zero,
                      leading: const Icon(Icons.assignment_outlined),
                      title: Text(homework['title']?.toString() ?? 'Homework'),
                      subtitle: Text(
                          '${homework['description'] ?? ''}\nDue ${_date(homework['dueDate'])}'),
                    ),
                ],
              ],
              if (_isAdmin && approval == 'SUBMITTED')
                Wrap(spacing: 8, children: [
                  TextButton.icon(
                      onPressed: () =>
                          _review(plan['id'].toString(), 'REVISION_REQUESTED'),
                      icon: const Icon(Icons.edit_note),
                      label: const Text('Request changes')),
                  TextButton(
                      onPressed: () =>
                          _review(plan['id'].toString(), 'REJECTED'),
                      child: const Text('Reject')),
                  FilledButton.icon(
                      onPressed: () =>
                          _review(plan['id'].toString(), 'APPROVED'),
                      icon: const Icon(Icons.check),
                      label: const Text('Approve'))
                ]),
              if (_isTeacher)
                Wrap(spacing: 8, children: [
                  if (approval == 'DRAFT' ||
                      approval == 'REVISION_REQUESTED') ...[
                    TextButton.icon(
                        onPressed: () => _createOrEdit(plan),
                        icon: const Icon(Icons.edit),
                        label: const Text('Edit')),
                    FilledButton(
                        onPressed: () async {
                          try {
                            await ref
                                .read(lessonPlanRepositoryProvider)
                                .submit(plan['id'].toString());
                            await _load();
                          } catch (error) {
                            _message('Submission failed: $error');
                          }
                        },
                        child: const Text('Submit for approval'))
                  ],
                  if (approval == 'APPROVED' && execution != 'COMPLETED') ...[
                    OutlinedButton.icon(
                        onPressed: () => _createHomework(plan),
                        icon: const Icon(Icons.assignment_add),
                        label: const Text('Assign homework')),
                    if (execution != 'IN_PROGRESS')
                      TextButton(
                          onPressed: () => _progress(plan, 'IN_PROGRESS'),
                          child: const Text('Start lesson')),
                    FilledButton(
                        onPressed: () => _progress(plan, 'COMPLETED'),
                        child: const Text('Mark completed'))
                  ]
                ]),
            ])));
  }

  Widget _statusChip(String status) {
    final color = switch (status) {
      'APPROVED' || 'COMPLETED' => Colors.green,
      'SUBMITTED' || 'IN_PROGRESS' => Colors.blue,
      'REVISION_REQUESTED' || 'REJECTED' || 'OVERDUE' => Colors.deepOrange,
      _ => Colors.blueGrey
    };
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
            color: color.withValues(alpha: .1),
            borderRadius: BorderRadius.circular(20)),
        child: Text(status.replaceAll('_', ' '),
            style: TextStyle(
                color: color.shade700,
                fontSize: 11,
                fontWeight: FontWeight.w700)));
  }

  String _date(dynamic date) {
    if (date == null) return '—';
    final parsed = DateTime.tryParse(date.toString());
    return parsed == null
        ? '—'
        : DateFormat('d MMM yyyy').format(parsed.toLocal());
  }

  String _label(String key) => key
      .replaceAllMapped(
          RegExp(r'[A-Z]'), (match) => ' ${match.group(0)!.toLowerCase()}')
      .replaceFirstMapped(
          RegExp(r'^.'), (match) => match.group(0)!.toUpperCase());
}

class _LessonPlanForm extends StatefulWidget {
  const _LessonPlanForm(
      {required this.assignments,
      required this.templates,
      required this.terms,
      required this.academicYear,
      required this.uploadFile,
      this.initial});
  final List<Map> assignments;
  final List<Map> templates;
  final List<Map> terms;
  final String academicYear;
  final Future<String> Function(PlatformFile file) uploadFile;
  final Map<String, dynamic>? initial;
  @override
  State<_LessonPlanForm> createState() => _LessonPlanFormState();
}

class _LessonPlanFormState extends State<_LessonPlanForm> {
  static const _navy = Color(0xFF0F172A);
  final _formKey = GlobalKey<FormState>();
  final _fields = <String, TextEditingController>{};
  int _formStep = 0;
  String? _classSubjectKey;
  bool _uploading = false;
  DateTime _start = DateTime.now();
  DateTime _end = DateTime.now();
  List<Map> get _assignments => widget.assignments;

  @override
  void initState() {
    super.initState();
    final initial = widget.initial ?? {};
    final content = initial['content'] is Map
        ? Map<String, dynamic>.from(initial['content'] as Map)
        : <String, dynamic>{};
    for (final key in const [
      'academicYear',
      'term',
      'unitName',
      'chapterName',
      'topic',
      'title',
      'learningObjectives',
      'previousKnowledge',
      'teachingMethodology',
      'teachingAids',
      'learningMaterials',
      'classroomActivities',
      'studentActivities',
      'homework',
      'assessmentMethod',
      'expectedLearningOutcomes',
      'referenceMaterials',
      'attachmentUrls',
      'periods',
    ]) {
      _fields[key] = TextEditingController(
          text: (key == 'academicYear' ||
                          key == 'term' ||
                          key == 'unitName' ||
                          key == 'chapterName' ||
                          key == 'topic' ||
                          key == 'title'
                      ? initial[key]
                      : content[key])
                  ?.toString() ??
              (key == 'academicYear'
                  ? widget.academicYear
                  : key == 'periods'
                      ? '1'
                      : ''));
    }
    if (initial['plannedStartDate'] != null) {
      _start =
          DateTime.tryParse(initial['plannedStartDate'].toString()) ?? _start;
    }
    if (initial['plannedEndDate'] != null) {
      _end = DateTime.tryParse(initial['plannedEndDate'].toString()) ?? _start;
    }
    final first = _assignments.isEmpty ? null : _assignments.first;
    final room = first?['classRoom'] as Map?;
    final subject = first?['subject'] as Map?;
    final desiredClassId = initial['classRoomId']?.toString();
    final desiredSubjectId = initial['subjectId']?.toString();
    final matchesInitial = _assignments.cast<Map>().where((row) {
      final assignedRoom = row['classRoom'] as Map;
      final assignedSubject = row['subject'] as Map;
      return assignedRoom['id'] == desiredClassId &&
          assignedSubject['id'] == desiredSubjectId;
    }).toList();
    if (matchesInitial.isNotEmpty) {
      _classSubjectKey = '$desiredClassId:$desiredSubjectId';
    } else {
      _classSubjectKey = '${room?['id']}:${subject?['id']}';
    }
  }

  @override
  void dispose() {
    for (final field in _fields.values) {
      field.dispose();
    }
    super.dispose();
  }

  Future<void> _pick(bool start) async {
    final picked = await showDatePicker(
        context: context,
        initialDate: start ? _start : _end,
        firstDate: DateTime(2020),
        lastDate: DateTime(2100));
    if (picked != null) {
      setState(() {
        if (start) {
          _start = picked;
          if (_end.isBefore(_start)) _end = picked;
        } else {
          _end = picked;
        }
      });
    }
  }

  Future<void> _pickAttachments() async {
    final selection = await FilePicker.pickFiles(
      allowMultiple: true,
      withData: true,
      type: FileType.custom,
      allowedExtensions: const [
        'pdf',
        'jpg',
        'jpeg',
        'png',
        'webp',
        'docx',
        'pptx'
      ],
    );
    if (selection == null || selection.files.isEmpty) return;
    setState(() => _uploading = true);
    try {
      final uploaded = <String>[];
      for (final file in selection.files) {
        uploaded.add(await widget.uploadFile(file));
      }
      final previous = _fields['attachmentUrls']!.text.trim();
      _fields['attachmentUrls']!.text =
          [if (previous.isNotEmpty) previous, ...uploaded].join(', ');
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('Upload failed: $error')));
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Widget _templatePicker() => DropdownButtonFormField<String>(
        initialValue: null,
        decoration: const InputDecoration(
          labelText: 'Start from template (optional)',
          border: OutlineInputBorder(),
        ),
        items: widget.templates
            .map((template) => DropdownMenuItem(
                  value: template['id']?.toString(),
                  child: Text(template['name']?.toString() ?? 'Template'),
                ))
            .toList(),
        onChanged: (id) {
          final match = widget.templates
              .where((item) => item['id']?.toString() == id)
              .firstOrNull;
          if (match == null || match['content'] is! Map) return;
          final content = Map<String, dynamic>.from(match['content'] as Map);
          for (final entry in content.entries) {
            if (_fields.containsKey(entry.key)) {
              _fields[entry.key]!.text = entry.value?.toString() ?? '';
            }
          }
          setState(() {});
        },
      );

  Widget _classSubjectPicker() => DropdownButtonFormField<String>(
        initialValue: _classSubjectKey,
        decoration: const InputDecoration(
          labelText: 'Assigned class and subject',
          border: OutlineInputBorder(),
        ),
        items: _assignments.map((row) {
          final room = row['classRoom'] as Map;
          final subject = row['subject'] as Map;
          final key = '${room['id']}:${subject['id']}';
          return DropdownMenuItem(
            value: key,
            child: Text(
                '${room['name']} ${room['section']} · ${subject['name']}',
                overflow: TextOverflow.ellipsis),
          );
        }).toList(),
        onChanged: (value) => setState(() => _classSubjectKey = value),
      );

  Widget _termPicker() {
    if (widget.terms.isEmpty) return _input('term');
    return DropdownButtonFormField<String>(
      initialValue: widget.terms.any((item) =>
              item['name'] == _fields['term']!.text &&
              item['academicYear'] == _fields['academicYear']!.text)
          ? '${_fields['academicYear']!.text}|${_fields['term']!.text}'
          : null,
      decoration: const InputDecoration(
          labelText: 'Academic term', border: OutlineInputBorder()),
      items: widget.terms
          .map((term) => DropdownMenuItem(
                value: '${term['academicYear']}|${term['name']}',
                child: Text('${term['name']} · ${term['academicYear']}'),
              ))
          .toList(),
      onChanged: (value) {
        final selected = value?.split('|') ?? const <String>[];
        if (selected.length != 2) return;
        _fields['academicYear']!.text = selected.first;
        _fields['term']!.text = selected.last;
        setState(() {});
      },
    );
  }

  Widget _basicStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          if (widget.templates.isNotEmpty) _templatePicker(),
          const SizedBox(height: 12),
          _classSubjectPicker(),
          for (final key in const [
            'academicYear',
            'unitName',
            'chapterName',
            'topic',
            'title',
          ])
            _input(key,
                required:
                    const ['academicYear', 'topic', 'title'].contains(key)),
          const SizedBox(height: 12),
          _termPicker(),
          _input('periods', required: true),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pick(true),
                icon: const Icon(Icons.calendar_today_rounded),
                label: Text('Start ${DateFormat('d MMM').format(_start)}'),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: () => _pick(false),
                icon: const Icon(Icons.event_rounded),
                label: Text('End ${DateFormat('d MMM').format(_end)}'),
              ),
            ),
          ]),
        ],
      );

  Widget _contentStep() => Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          for (final key in const [
            'learningObjectives',
            'previousKnowledge',
            'teachingMethodology',
            'teachingAids',
            'learningMaterials',
            'classroomActivities',
            'studentActivities',
            'homework',
            'assessmentMethod',
            'expectedLearningOutcomes',
            'referenceMaterials',
          ])
            _input(key, lines: 2),
          _input('attachmentUrls',
              hint: 'Paste resource URLs, separated by commas'),
          const SizedBox(height: 10),
          OutlinedButton.icon(
            onPressed: _uploading ? null : _pickAttachments,
            icon: _uploading
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2))
                : const Icon(Icons.upload_file_rounded),
            label:
                Text(_uploading ? 'Uploading resources…' : 'Upload resource'),
          ),
        ],
      );

  Widget _reviewStep() {
    final assignment = _assignments.where((row) {
      final room = row['classRoom'] as Map;
      final subject = row['subject'] as Map;
      return '${room['id']}:${subject['id']}' == _classSubjectKey;
    }).firstOrNull;
    final room = assignment?['classRoom'] as Map?;
    final subject = assignment?['subject'] as Map?;
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: const Color(0xFFF8FAFC),
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: const Color(0xFFE6EAF0)),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(
            _fields['title']!.text.trim().isEmpty
                ? 'Lesson plan preview'
                : _fields['title']!.text.trim(),
            style: const TextStyle(
                fontSize: 19, fontWeight: FontWeight.w800, color: _navy)),
        const SizedBox(height: 8),
        Text(
            '${subject?['name'] ?? 'Subject'} · ${room?['name'] ?? 'Class'} ${room?['section'] ?? ''}'),
        Text(
            '${DateFormat('d MMM yyyy').format(_start)} – ${DateFormat('d MMM yyyy').format(_end)} · ${_fields['periods']!.text} periods'),
        const Divider(height: 24),
        for (final key in const [
          'learningObjectives',
          'teachingMethodology',
          'teachingAids',
          'classroomActivities',
          'studentActivities',
          'homework',
          'assessmentMethod',
          'expectedLearningOutcomes',
          'referenceMaterials'
        ])
          if (_fields[key]!.text.trim().isNotEmpty) ...[
            Text(_label(key),
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w800,
                    color: Color(0xFF475467))),
            const SizedBox(height: 3),
            Text(_fields[key]!.text.trim()),
            const SizedBox(height: 12),
          ],
        if (_fields['attachmentUrls']!.text.trim().isNotEmpty)
          Text(
              '${_fields['attachmentUrls']!.text.split(',').where((value) => value.trim().isNotEmpty).length} learning resource(s) attached'),
      ]),
    );
  }

  void _nextStep() {
    if (_formStep == 0) {
      final valid = _formKey.currentState?.validate() ?? false;
      if (!valid) return;
      if (_classSubjectKey == null) {
        ScaffoldMessenger.of(context).showSnackBar(const SnackBar(
            content: Text('Select an assigned class and subject.')));
        return;
      }
    }
    setState(() => _formStep = (_formStep + 1).clamp(0, 2));
  }

  @override
  Widget build(BuildContext context) => Padding(
        padding: EdgeInsets.only(
          left: 18,
          right: 18,
          top: 16,
          bottom: MediaQuery.viewInsetsOf(context).bottom + 18,
        ),
        child: Form(
          key: _formKey,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Row(children: [
              const Expanded(
                child: Text('Create lesson plan',
                    style: TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: _navy)),
              ),
              IconButton(
                  onPressed: () => Navigator.pop(context),
                  icon: const Icon(Icons.close)),
            ]),
            const SizedBox(height: 8),
            Row(children: [
              for (var step = 0; step < 3; step++) ...[
                if (step > 0)
                  Expanded(
                      child: Container(
                          height: 2,
                          color: step <= _formStep
                              ? _navy
                              : const Color(0xFFE4E7EC))),
                Column(children: [
                  CircleAvatar(
                    radius: 14,
                    backgroundColor:
                        step <= _formStep ? _navy : const Color(0xFFE4E7EC),
                    child: Text('${step + 1}',
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight: FontWeight.w800,
                            color: step <= _formStep
                                ? Colors.white
                                : const Color(0xFF667085))),
                  ),
                  const SizedBox(height: 4),
                  Text(['Basic info', 'Content', 'Review'][step],
                      style: const TextStyle(
                          fontSize: 10, color: Color(0xFF667085))),
                ]),
              ],
            ]),
            const SizedBox(height: 14),
            Flexible(
              child: SingleChildScrollView(
                child: AnimatedSwitcher(
                  duration: const Duration(milliseconds: 180),
                  child: KeyedSubtree(
                    key: ValueKey(_formStep),
                    child: _formStep == 0
                        ? _basicStep()
                        : _formStep == 1
                            ? _contentStep()
                            : _reviewStep(),
                  ),
                ),
              ),
            ),
            const SizedBox(height: 14),
            Row(children: [
              if (_formStep > 0) ...[
                Expanded(
                  child: OutlinedButton(
                    onPressed: () => setState(() => _formStep--),
                    child: const Text('Back'),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              if (_formStep == 2) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: _preview,
                    icon: const Icon(Icons.visibility_outlined),
                    label: const Text('Preview'),
                  ),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: FilledButton.icon(
                  onPressed: _formStep < 2 ? _nextStep : _save,
                  icon: Icon(_formStep < 2
                      ? Icons.arrow_forward_rounded
                      : Icons.save_rounded),
                  label: Text(_formStep < 2 ? 'Next' : 'Save draft'),
                ),
              ),
            ]),
          ]),
        ),
      );

  Widget _input(String key,
          {bool required = false, int lines = 1, String? hint}) =>
      Padding(
          padding: const EdgeInsets.only(top: 11),
          child: TextFormField(
              controller: _fields[key],
              maxLines: lines,
              decoration: InputDecoration(
                  labelText: _label(key),
                  hintText: hint,
                  border: const OutlineInputBorder()),
              keyboardType:
                  key == 'periods' ? TextInputType.number : TextInputType.text,
              validator: required
                  ? (value) => value == null || value.trim().isEmpty
                      ? 'Required'
                      : key == 'periods' &&
                              (int.tryParse(value.trim()) ?? 0) < 1
                          ? 'Enter at least one period'
                          : null
                  : null));

  Future<void> _preview() async {
    final content = _fields.entries
        .where((entry) => entry.value.text.trim().isNotEmpty)
        .map((entry) => '${_label(entry.key)}: ${entry.value.text.trim()}')
        .join('\n\n');
    await showDialog<void>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(_fields['title']!.text.trim().isEmpty
                  ? 'Lesson preview'
                  : _fields['title']!.text.trim()),
              content: SingleChildScrollView(
                  child: Text(
                      '$content\n\nPlanned: ${DateFormat('d MMM yyyy').format(_start)} – ${DateFormat('d MMM yyyy').format(_end)}')),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Close'))
              ],
            ));
  }

  String _label(String key) => key
      .replaceAllMapped(
          RegExp(r'[A-Z]'), (match) => ' ${match.group(0)!.toLowerCase()}')
      .replaceFirstMapped(
          RegExp(r'^.'), (match) => match.group(0)!.toUpperCase());

  void _save() {
    if (!_formKey.currentState!.validate() || _classSubjectKey == null) return;
    final split = _classSubjectKey!.split(':');
    const topLevel = [
      'academicYear',
      'term',
      'unitName',
      'chapterName',
      'topic',
      'title',
      'periods'
    ];
    final content = <String, dynamic>{};
    for (final entry in _fields.entries) {
      if (!topLevel.contains(entry.key) && entry.key != 'attachmentUrls') {
        content[entry.key] = entry.value.text.trim();
      }
    }
    final attachments = _fields['attachmentUrls']!
        .text
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
    Navigator.pop(context, {
      'classRoomId': split.first,
      'subjectId': split.last,
      for (final key in topLevel) key: _fields[key]!.text.trim(),
      'content': content,
      'attachmentUrls': attachments,
      'plannedStartDate': _start.toUtc().toIso8601String(),
      'plannedEndDate': _end.toUtc().toIso8601String(),
      'periods': int.tryParse(_fields['periods']!.text.trim()) ?? 1,
    });
  }
}
