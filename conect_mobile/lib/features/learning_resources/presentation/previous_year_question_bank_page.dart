import 'dart:math' as math;

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:share_plus/share_plus.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../../shared/widgets/app_drawer.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';
import '../data/previous_year_papers_repository.dart';

class PreviousYearQuestionBankPage extends StatefulWidget {
  const PreviousYearQuestionBankPage({super.key, required this.role});
  final String role;

  @override
  State<PreviousYearQuestionBankPage> createState() => _PreviousYearQuestionBankPageState();
}

class _PreviousYearQuestionBankPageState extends State<PreviousYearQuestionBankPage> {
  static const _navy = Color(0xFF0F172A);
  static const _blue = Color(0xFF2563EB);
  static const _muted = Color(0xFF64748B);
  final _repo = PreviousYearPapersRepository();
  final _search = TextEditingController();
  bool _loading = true;
  bool _uploading = false;
  double _uploadProgress = 0;
  String? _error;
  String? _childId;
  String? _classRoomId;
  String? _subjectId;
  String? _examYear;
  String? _examType;
  String? _academicYear;
  Map<String, dynamic> _dashboard = {};
  List<Map<String, dynamic>> _classSubjects = [];
  List<Map<String, dynamic>> _children = [];
  List<Map<String, dynamic>> _papers = [];

  String get _role => widget.role.toUpperCase();
  bool get _admin => _role == 'ADMIN';
  bool get _teacher => _role == 'TEACHER';
  bool get _parent => _role == 'PARENT';
  bool get _canManage => _admin || _teacher;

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

  String _text(dynamic value, [String fallback = '']) => value?.toString() ?? fallback;
  String _errorText(Object error) {
    if (error is DioException) {
      final body = error.response?.data;
      final message = body is Map ? body['message']?.toString() : null;
      return message ?? error.message ?? 'The question paper request failed.';
    }
    return error.toString();
  }

  List<Map<String, dynamic>> get _classes {
    final result = <String, Map<String, dynamic>>{};
    for (final pair in _classSubjects) {
      final row = Map<String, dynamic>.from(pair['classRoom'] as Map? ?? {});
      final id = _text(row['id']);
      if (id.isNotEmpty) result[id] = row;
    }
    return result.values.toList();
  }

  List<Map<String, dynamic>> get _subjects {
    final result = <String, Map<String, dynamic>>{};
    for (final pair in _classSubjects) {
      if (_classRoomId != null && _text(pair['classRoomId']) != _classRoomId) continue;
      final row = Map<String, dynamic>.from(pair['subject'] as Map? ?? {});
      final id = _text(row['id']);
      if (id.isNotEmpty) result[id] = row;
    }
    return result.values.toList();
  }

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      final options = await _repo.options(childId: _parent ? _childId : null);
      final pairs = (options['classSubjects'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      final children = (options['children'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)).toList();
      if (_parent && _childId == null && children.isNotEmpty) {
        _childId = _text(children.first['id']);
        final selectedOptions = await _repo.options(childId: _childId);
        pairs
          ..clear()
          ..addAll((selectedOptions['classSubjects'] as List? ?? []).map((e) => Map<String, dynamic>.from(e as Map)));
      }
      final classes = <String, Map<String, dynamic>>{};
      for (final pair in pairs) {
        final room = Map<String, dynamic>.from(pair['classRoom'] as Map? ?? {});
        final id = _text(room['id']);
        if (id.isNotEmpty) classes[id] = room;
      }
      if (_classRoomId == null || !classes.containsKey(_classRoomId)) {
        _classRoomId = classes.isEmpty ? null : classes.keys.first;
      }
      final subjects = <String, Map<String, dynamic>>{};
      for (final pair in pairs.where((row) => _text(row['classRoomId']) == _classRoomId)) {
        final subject = Map<String, dynamic>.from(pair['subject'] as Map? ?? {});
        final id = _text(subject['id']);
        if (id.isNotEmpty) subjects[id] = subject;
      }
      if (_subjectId != null && !subjects.containsKey(_subjectId)) _subjectId = null;
      final query = {
        if (_parent && _childId != null) 'childId': _childId!,
        if (_classRoomId != null) 'classRoomId': _classRoomId!,
        if (_subjectId != null) 'subjectId': _subjectId!,
        if (_academicYear != null) 'academicYear': _academicYear!,
        if (_examYear != null) 'examYear': _examYear!,
        if (_examType != null) 'examType': _examType!,
        'search': _search.text,
      };
      final values = await Future.wait([
        _repo.dashboard(childId: _parent ? _childId : null),
        _repo.papers(
          childId: query['childId'],
          classRoomId: query['classRoomId'],
          subjectId: query['subjectId'],
          academicYear: query['academicYear'],
          examYear: query['examYear'],
          examType: query['examType'],
          search: query['search']!,
        ),
      ]);
      if (!mounted) return;
      setState(() {
        _classSubjects = pairs;
        _children = children;
        _dashboard = values[0] as Map<String, dynamic>;
        _papers = values[1] as List<Map<String, dynamic>>;
        _loading = false;
      });
    } catch (error) {
      if (mounted) setState(() { _error = _errorText(error); _loading = false; });
    }
  }

  Future<void> _openUpload() async {
    final classes = _classes;
    if (classes.isEmpty) {
      _message('No class and subject folders are assigned to this account.');
      return;
    }
    final title = TextEditingController();
    final description = TextEditingController();
    final year = TextEditingController(text: (DateTime.now().year - 1).toString());
    final term = TextEditingController();
    final marks = TextEditingController();
    String? classId = _classRoomId ?? _text(classes.first['id']);
    final initialPairs = _classSubjects.where((pair) => _text(pair['classRoomId']) == classId).toList();
    String? subjectId = initialPairs.isEmpty ? null : _text((initialPairs.first['subject'] as Map?)?['id']);
    String examType = 'Annual Exam';
    bool publishNow = _admin;
    String? academicYear = classes.firstWhere((row) => _text(row['id']) == classId, orElse: () => classes.first)['academicYear']?.toString();
    List<PlatformFile> files = [];
    final result = await showDialog<bool>(
      context: context,
      barrierDismissible: !_uploading,
      builder: (dialogContext) => StatefulBuilder(
        builder: (dialogContext, dialogSetState) => AlertDialog(
          title: const Text('Upload previous-year papers'),
          content: SizedBox(
            width: 520,
            child: SingleChildScrollView(
              child: Column(mainAxisSize: MainAxisSize.min, children: [
                DropdownButtonFormField<String>(
                  value: classId,
                  decoration: _input('Class / Standard'),
                  items: classes.map((row) => DropdownMenuItem(value: _text(row['id']), child: Text('${_text(row['name'])} ${_text(row['section'])}'))).toList(),
                  onChanged: (value) => dialogSetState(() {
                    classId = value;
                    final room = classes.firstWhere((row) => _text(row['id']) == value, orElse: () => classes.first);
                    academicYear = _text(room['academicYear']);
                    final choices = _classSubjects.where((pair) => _text(pair['classRoomId']) == value).toList();
                    subjectId = choices.isEmpty ? null : _text((choices.first['subject'] as Map?)?['id']);
                  }),
                ),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: subjectId,
                  decoration: _input('Subject'),
                  items: _classSubjects.where((pair) => _text(pair['classRoomId']) == classId).map((pair) { final subject = pair['subject'] as Map? ?? {}; return DropdownMenuItem(value: _text(subject['id']), child: Text(_text(subject['name']))); }).toList(),
                  onChanged: (value) => dialogSetState(() => subjectId = value),
                ),
                const SizedBox(height: 10),
                TextFormField(initialValue: academicYear, decoration: _input('Academic year (e.g. 2026-2027)'), onChanged: (value) => academicYear = value),
                const SizedBox(height: 10),
                TextField(controller: year, keyboardType: TextInputType.number, decoration: _input('Question paper year')),
                const SizedBox(height: 10),
                DropdownButtonFormField<String>(
                  value: examType,
                  decoration: _input('Examination type'),
                  items: const ['Quarterly Exam', 'Half-Yearly Exam', 'Annual Exam', 'Unit Test', 'Model Exam', 'Public Exam', 'Other'].map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(),
                  onChanged: (value) => dialogSetState(() => examType = value ?? examType),
                ),
                const SizedBox(height: 10),
                TextField(controller: term, decoration: _input('Term / Semester (optional)')),
                const SizedBox(height: 10),
                TextField(controller: title, decoration: _input('Paper title (optional; defaults to file name)')),
                const SizedBox(height: 10),
                TextField(controller: description, maxLines: 2, decoration: _input('Description (optional)')),
                const SizedBox(height: 10),
                TextField(controller: marks, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: _input('Maximum marks (optional)')),
                const SizedBox(height: 10),
                OutlinedButton.icon(
                  onPressed: _uploading ? null : () async {
                    final picked = await FilePicker.pickFiles(allowMultiple: true, withData: false, type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt', 'rtf', 'odt', 'ods']);
                    if (picked != null) dialogSetState(() => files = picked.files);
                  },
                  icon: const Icon(Icons.attach_file),
                  label: Text(files.isEmpty ? 'Choose one or more files' : '${files.length} file(s) selected'),
                ),
                if (files.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  ...files.take(4).map((file) => Align(alignment: Alignment.centerLeft, child: Text(file.name, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 12)))),
                  if (files.length > 4) Text('and ${files.length - 4} more', style: const TextStyle(color: _muted, fontSize: 12)),
                ],
                if (_teacher) CheckboxListTile(
                  contentPadding: EdgeInsets.zero,
                  value: publishNow,
                  title: const Text('Publish after upload'),
                  subtitle: const Text('Published papers become visible to assigned students and parents.'),
                  onChanged: (value) => dialogSetState(() => publishNow = value ?? false),
                ),
                if (_uploading) ...[
                  const SizedBox(height: 12),
                  LinearProgressIndicator(value: _uploadProgress <= 0 ? null : _uploadProgress),
                  const SizedBox(height: 4),
                  Text(_uploadProgress <= 0 ? 'Uploading…' : 'Uploading ${(_uploadProgress * 100).round()}%'),
                ],
              ]),
            ),
          ),
          actions: [
            TextButton(onPressed: _uploading ? null : () => Navigator.pop(dialogContext, false), child: const Text('Cancel')),
            FilledButton(onPressed: _uploading ? null : () async {
              if (files.isEmpty || classId == null || subjectId == null || int.tryParse(year.text.trim()) == null || academicYear?.trim().isEmpty == true) {
                _message('Choose files, class, subject, academic year and a valid paper year.');
                return;
              }
              dialogSetState(() { _uploading = true; _uploadProgress = 0; });
              try {
                await _repo.upload(files: files, metadata: {
                  'classRoomId': classId,
                  'subjectId': subjectId,
                  'academicYear': academicYear!.trim(),
                  'examYear': int.parse(year.text.trim()),
                  'examType': examType,
                  'term': term.text.trim(),
                  'title': title.text.trim(),
                  'description': description.text.trim(),
                  'maximumMarks': marks.text.trim(),
                  'publish': publishNow ? 'true' : 'false',
                }, onProgress: (sent, total) {
                  if (dialogContext.mounted && total > 0) dialogSetState(() => _uploadProgress = sent / total);
                });
                if (dialogContext.mounted) Navigator.pop(dialogContext, true);
              } catch (error) {
                dialogSetState(() => _uploading = false);
                _message(_errorText(error));
              } finally {
                if (mounted) setState(() { _uploading = false; _uploadProgress = 0; });
              }
            }, child: Text(publishNow ? 'Upload and publish' : 'Upload as draft')),
          ],
        ),
      ),
    );
    title.dispose(); description.dispose(); year.dispose(); term.dispose(); marks.dispose();
    if (result == true) {
      if (_admin) _message('Question papers uploaded and published.'); else _message('Papers uploaded as drafts. Review and publish them when ready.');
      await _load();
    }
  }

  Future<void> _edit(Map<String, dynamic> paper) async {
    final title = TextEditingController(text: _text(paper['title']));
    final description = TextEditingController(text: _text(paper['description']));
    final year = TextEditingController(text: _text(paper['examYear']));
    final marks = TextEditingController(text: _text(paper['maximumMarks']));
    final term = TextEditingController(text: _text(paper['term']));
    final academicYear = TextEditingController(text: _text(paper['academicYear']));
    String classId = _text(paper['classRoomId']);
    String subjectId = _text(paper['subjectId']);
    String examType = _text(paper['examType'], 'Annual Exam');
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        title: const Text('Edit paper details'),
        content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: title, decoration: _input('Paper title')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(value: classId, decoration: _input('Class / Standard'), items: _classes.map((row) => DropdownMenuItem(value: _text(row['id']), child: Text('${_text(row['name'])} ${_text(row['section'])}'))).toList(), onChanged: (value) => setDialog(() {
            if (value == null) return;
            classId = value;
            final room = _classes.firstWhere((row) => _text(row['id']) == value);
            academicYear.text = _text(room['academicYear']);
            final pairs = _classSubjects.where((pair) => _text(pair['classRoomId']) == value).toList();
            if (pairs.isNotEmpty) subjectId = _text((pairs.first['subject'] as Map?)?['id']);
          })),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(value: subjectId, decoration: _input('Subject'), items: _classSubjects.where((pair) => _text(pair['classRoomId']) == classId).map((pair) { final subject = pair['subject'] as Map? ?? {}; return DropdownMenuItem(value: _text(subject['id']), child: Text(_text(subject['name']))); }).toList(), onChanged: (value) => setDialog(() { if (value != null) subjectId = value; })),
          const SizedBox(height: 10),
          TextField(controller: academicYear, decoration: _input('Academic year')),
          const SizedBox(height: 10),
          TextField(controller: description, maxLines: 2, decoration: _input('Description')),
          const SizedBox(height: 10),
          TextField(controller: year, keyboardType: TextInputType.number, decoration: _input('Question paper year')),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(value: examType, decoration: _input('Examination type'), items: const ['Quarterly Exam', 'Half-Yearly Exam', 'Annual Exam', 'Unit Test', 'Model Exam', 'Public Exam', 'Other'].map((value) => DropdownMenuItem(value: value, child: Text(value))).toList(), onChanged: (value) => setDialog(() => examType = value ?? examType)),
          const SizedBox(height: 10),
          TextField(controller: term, decoration: _input('Term / Semester')),
          const SizedBox(height: 10),
          TextField(controller: marks, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: _input('Maximum marks')),
        ]))),
        actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, {'title': title.text.trim(), 'description': description.text.trim(), 'classRoomId': classId, 'subjectId': subjectId, 'academicYear': academicYear.text.trim(), 'examYear': int.tryParse(year.text.trim()), 'examType': examType, 'term': term.text.trim(), 'maximumMarks': marks.text.trim()}), child: const Text('Save'))],
      )),
    );
    title.dispose(); description.dispose(); year.dispose(); marks.dispose(); term.dispose(); academicYear.dispose();
    if (result == null) return;
    if (result['examYear'] == null || _text(result['title']).isEmpty) { _message('Enter a paper title and valid year.'); return; }
    try {
      await _repo.update(_text(paper['id']), result);
      _message('Paper details updated.');
      await _load();
    } catch (error) { _message(_errorText(error)); }
  }

  Future<void> _replace(Map<String, dynamic> paper) async {
    final picked = await FilePicker.pickFiles(type: FileType.custom, allowedExtensions: ['pdf', 'jpg', 'jpeg', 'png', 'webp', 'doc', 'docx', 'ppt', 'pptx', 'xls', 'xlsx', 'txt', 'rtf', 'odt', 'ods']);
    final file = picked?.files.firstOrNull;
    if (file == null) return;
    try { await _repo.replace(_text(paper['id']), file); _message('Paper file replaced.'); await _load(); } catch (error) { _message(_errorText(error)); }
  }

  Future<void> _delete(Map<String, dynamic> paper) async {
    final confirmed = await showDialog<bool>(context: context, builder: (ctx) => AlertDialog(title: const Text('Delete question paper?'), content: Text('“${_text(paper['fileName'])}” will be removed permanently.'), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Delete'))]));
    if (confirmed != true) return;
    try { await _repo.remove(_text(paper['id'])); _message('Question paper deleted.'); await _load(); } catch (error) { _message(_errorText(error)); }
  }

  Future<String?> _urlFor(Map<String, dynamic> paper) async {
    try { return await _repo.fileUrl(_text(paper['id']), childId: _parent ? _childId : null); } catch (error) { _message(_errorText(error)); return null; }
  }

  Future<void> _preview(Map<String, dynamic> paper) async {
    final url = await _urlFor(paper);
    if (url == null || !mounted) return;
    final mime = _text(paper['mimeType']);
    if (mime.startsWith('image/')) {
      await showDialog<void>(
        context: context,
        builder: (ctx) => Dialog(
          backgroundColor: _navy,
          insetPadding: const EdgeInsets.all(12),
          child: Stack(
            children: [
              InteractiveViewer(
                minScale: .5,
                maxScale: 6,
                child: Center(
                  child: Image.network(
                    url,
                    fit: BoxFit.contain,
                    errorBuilder: (_, __, ___) => const Padding(
                      padding: EdgeInsets.all(24),
                      child: Text(
                        'Could not load image preview.',
                        style: TextStyle(color: Colors.white),
                      ),
                    ),
                  ),
                ),
              ),
              Positioned(
                right: 4,
                top: 4,
                child: IconButton(
                  onPressed: () => Navigator.pop(ctx),
                  icon: const Icon(Icons.close, color: Colors.white),
                ),
              ),
            ],
          ),
        ),
      );
    } else {
      final uri = Uri.tryParse(url);
      if (uri != null) await launchUrl(uri, mode: LaunchMode.inAppBrowserView);
    }
  }

  Future<void> _download(Map<String, dynamic> paper) async {
    final url = await _urlFor(paper);
    final uri = url == null ? null : Uri.tryParse(url);
    if (uri != null) await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _share(Map<String, dynamic> paper) async {
    final url = await _urlFor(paper);
    if (url != null) await Share.share('$url\n${_text(paper['title'])}');
  }

  void _message(String value) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(value), behavior: SnackBarBehavior.floating)); }
  InputDecoration _input(String label) => InputDecoration(labelText: label, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)));

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    final columns = width >= 1100 ? 4 : width >= 700 ? 3 : width >= 460 ? 2 : 1;
    final subjects = _subjects;
    final visiblePapers = _subjectId == null ? _papers : _papers.where((row) => _text(row['subjectId']) == _subjectId).toList();
    Widget content;
    if (_loading) {
      content = const Center(child: CircularProgressIndicator());
    } else if (_error != null) {
      content = Center(
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                _error!,
                textAlign: TextAlign.center,
                style: const TextStyle(color: Color(0xFFB91C1C)),
              ),
              const SizedBox(height: 12),
              FilledButton.icon(
                onPressed: _load,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      );
    } else {
      content = RefreshIndicator(
        onRefresh: _load,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
          children: [
            if (_parent && _children.length > 1) _childPicker(),
            if (_parent) ...[
              const SizedBox(height: 4),
              Text(
                'Viewing ${_children.where((child) => _text(child['id']) == _childId).map((child) => _text(child['name'])).firstOrNull ?? 'linked child'}',
                style: const TextStyle(color: _muted),
              ),
            ],
            const SizedBox(height: 5),
            const Text(
              'Browse papers by class, subject, year and examination type.',
              style: TextStyle(color: _muted),
            ),
            const SizedBox(height: 14),
            _stats(columns),
            const SizedBox(height: 16),
            _searchAndFilters(),
            const SizedBox(height: 12),
            if (_subjectId != null) _breadcrumb(),
            if (_subjectId == null) ...[
              Text(
                _classRoomId == null
                    ? 'Subject folders'
                    : 'Subject folders · ${_className(_classRoomId)}',
                style: const TextStyle(
                  fontSize: 17,
                  fontWeight: FontWeight.w800,
                  color: _navy,
                ),
              ),
              const SizedBox(height: 9),
              if (subjects.isEmpty)
                _empty(
                  'No subject folders available',
                  _admin || _teacher
                      ? 'Assign subjects to classes to create paper folders.'
                      : 'Your class does not have any active subject assignments yet.',
                ),
              if (subjects.isNotEmpty)
                GridView.builder(
                  shrinkWrap: true,
                  physics: const NeverScrollableScrollPhysics(),
                  itemCount: subjects.length,
                  gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                    crossAxisCount: columns,
                    mainAxisSpacing: 10,
                    crossAxisSpacing: 10,
                    childAspectRatio: width < 460 ? 2.8 : 2.2,
                  ),
                  itemBuilder: (_, index) {
                    final subject = subjects[index];
                    final subjectId = _text(subject['id']);
                    final count = _papers
                        .where((row) => _text(row['subjectId']) == subjectId)
                        .length;
                    final years = _papers
                        .where((row) => _text(row['subjectId']) == subjectId)
                        .map((row) => _text(row['examYear']))
                        .toSet()
                        .length;
                    return Card(
                      elevation: 0,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                        side: const BorderSide(color: Color(0xFFE2E8F0)),
                      ),
                      child: InkWell(
                        borderRadius: BorderRadius.circular(16),
                        onTap: () => setState(() => _subjectId = subjectId),
                        child: Padding(
                          padding: const EdgeInsets.all(14),
                          child: Row(
                            children: [
                              const Icon(Icons.folder_rounded,
                                  color: _blue, size: 32),
                              const SizedBox(width: 12),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Text(
                                      _text(subject['name']),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontWeight: FontWeight.w800,
                                        color: _navy,
                                      ),
                                    ),
                                    const SizedBox(height: 3),
                                    Text(
                                      '$count papers · $years years',
                                      style: const TextStyle(
                                          color: _muted, fontSize: 12),
                                    ),
                                  ],
                                ),
                              ),
                              const Icon(Icons.chevron_right, color: _muted),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              const SizedBox(height: 16),
              _recentUploads(),
            ] else ...[
              _yearFolders(visiblePapers),
            ],
          ],
        ),
      );
    }

    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      drawer: _admin ? null : const AppDrawer(),
      appBar: _admin ? null : AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        title: const Text('Previous Year Question Bank', style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        leading: Builder(builder: (drawerContext) => IconButton(tooltip: 'Open navigation menu', icon: const Icon(Icons.menu_rounded), onPressed: () => Scaffold.of(drawerContext).openDrawer())),
        actions: [const NotificationBell(iconColor: Colors.white, buttonColor: Colors.transparent), IconButton(onPressed: _load, tooltip: 'Refresh', icon: const Icon(Icons.refresh))],
      ),
      floatingActionButton: _canManage ? FloatingActionButton.extended(onPressed: _openUpload, backgroundColor: _navy, foregroundColor: Colors.white, icon: const Icon(Icons.upload_file), label: const Text('Upload papers')) : null,
      body: SafeArea(child: content),
    );
  }

  Widget _childPicker() => Padding(padding: const EdgeInsets.only(bottom: 14), child: DropdownButtonFormField<String>(value: _childId, decoration: _input('Viewing child'), items: _children.map((row) => DropdownMenuItem(value: _text(row['id']), child: Text(_text(row['name'])))).toList(), onChanged: (value) { _childId = value; _classRoomId = null; _subjectId = null; _load(); }));

  Widget _stats(int columns) {
    final values = [
      ('Papers', _text(_dashboard['totalPapers'], '0'), Icons.description_outlined),
      ('Subjects', _text(_dashboard['totalSubjects'], '0'), Icons.folder_open_outlined),
      ('Classes', _text(_dashboard['totalClasses'], '0'), Icons.class_outlined),
      ('Academic years', _text(_dashboard['totalAcademicYears'], '0'), Icons.calendar_month_outlined),
      if (_canManage) ('Drafts', _papers.where((paper) => paper['isPublished'] != true).length.toString(), Icons.edit_note_outlined),
      if (_canManage) ('Published', _papers.where((paper) => paper['isPublished'] == true).length.toString(), Icons.public_outlined),
      if (_admin || _teacher) ('Teacher uploads', _text(_dashboard['totalTeacherUploads'], '0'), Icons.person_outline),
    ];
    return Wrap(spacing: 9, runSpacing: 9, children: values.map((item) => SizedBox(width: math.max(140, (MediaQuery.sizeOf(context).width - 32 - 9 * (columns - 1)) / columns).toDouble(), child: Card(elevation: 0, margin: EdgeInsets.zero, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))), child: Padding(padding: const EdgeInsets.all(12), child: Row(children: [Icon(item.$3, color: _blue, size: 20), const SizedBox(width: 9), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.$2, style: const TextStyle(color: _navy, fontWeight: FontWeight.w800, fontSize: 18)), Text(item.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _muted, fontSize: 11))]))]))))).toList());
  }

  Widget _searchAndFilters() {
    final classes = _classes;
    final years = _papers.map((row) => _text(row['examYear'])).where((year) => year.isNotEmpty).toSet().toList()..sort((a, b) => b.compareTo(a));
    final academicYears = _papers.map((row) => _text(row['academicYear'])).where((year) => year.isNotEmpty).toSet().toList()..sort((a, b) => b.compareTo(a));
    return Column(children: [
      TextField(controller: _search, onSubmitted: (_) => _load(), decoration: InputDecoration(hintText: 'Search papers, exam types or descriptions', prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(onPressed: _load, icon: const Icon(Icons.arrow_forward)), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
      const SizedBox(height: 9),
      Wrap(spacing: 9, runSpacing: 9, children: [
        if (_canManage && classes.length > 1) SizedBox(width: 190, child: DropdownButtonFormField<String?>(value: _classRoomId, decoration: _input('Class'), items: [const DropdownMenuItem(value: null, child: Text('All assigned classes')), ...classes.map((row) => DropdownMenuItem(value: _text(row['id']), child: Text('${_text(row['name'])} ${_text(row['section'])}')))], onChanged: (value) { _classRoomId = value; _subjectId = null; _load(); })),
        if (academicYears.isNotEmpty) SizedBox(width: 170, child: DropdownButtonFormField<String?>(value: _academicYear, decoration: _input('Academic year'), items: [const DropdownMenuItem(value: null, child: Text('All academic years')), ...academicYears.map((year) => DropdownMenuItem(value: year, child: Text(year)))], onChanged: (value) { _academicYear = value; _load(); })),
        if (years.isNotEmpty) SizedBox(width: 150, child: DropdownButtonFormField<String?>(value: _examYear, decoration: _input('Paper year'), items: [const DropdownMenuItem(value: null, child: Text('All years')), ...years.map((year) => DropdownMenuItem(value: year, child: Text(year)))], onChanged: (value) { _examYear = value; _load(); })),
        SizedBox(width: 190, child: DropdownButtonFormField<String?>(value: _examType, decoration: _input('Exam type'), items: [const DropdownMenuItem(value: null, child: Text('All exam types')), ...const ['Quarterly Exam', 'Half-Yearly Exam', 'Annual Exam', 'Unit Test', 'Model Exam', 'Public Exam', 'Other'].map((value) => DropdownMenuItem(value: value, child: Text(value)))], onChanged: (value) { _examType = value; _load(); })),
      ]),
    ]);
  }

  Widget _breadcrumb() => Padding(padding: const EdgeInsets.only(bottom: 10), child: Row(children: [TextButton.icon(onPressed: () => setState(() => _subjectId = null), icon: const Icon(Icons.arrow_back), label: const Text('Folders')), const Icon(Icons.chevron_right, color: _muted), Flexible(child: Text('${_className(_classRoomId)}  ›  ${_subjectName(_subjectId)}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(color: _navy, fontWeight: FontWeight.w700)))]));

  Widget _yearFolders(List<Map<String, dynamic>> papers) {
    final years = <String, List<Map<String, dynamic>>>{};
    for (final paper in papers) {
      final key = _text(paper['examYear'], 'Unknown year');
      years.putIfAbsent(key, () => []).add(paper);
    }
    final sortedYears = years.keys.toList()..sort((a, b) => b.compareTo(a));
    if (sortedYears.isEmpty) return _empty('No question papers found', 'Try a different year, exam type or search term.');
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      for (final year in sortedYears) ...[
        Padding(padding: const EdgeInsets.only(top: 8, bottom: 5), child: Row(children: [const Icon(Icons.folder_rounded, color: _blue), const SizedBox(width: 8), Text(year, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _navy)), const SizedBox(width: 8), Text('${years[year]!.length} papers', style: const TextStyle(color: _muted, fontSize: 12))])),
        ...years[year]!.map(_paperCard),
      ],
    ]);
  }

  Widget _paperCard(Map<String, dynamic> paper) {
    final uploader = paper['createdBy'] as Map?;
    final room = paper['classRoom'] as Map?;
    final subject = paper['subject'] as Map?;
    final published = paper['isPublished'] == true;
    return Card(elevation: 0, margin: const EdgeInsets.only(bottom: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14), side: const BorderSide(color: Color(0xFFE2E8F0))), child: ListTile(
      leading: CircleAvatar(backgroundColor: const Color(0xFFEFF6FF), child: Icon(_fileIcon(_text(paper['mimeType'])), color: _blue)),
      title: Text(_text(paper['title']), maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontWeight: FontWeight.w700, color: _navy)),
      subtitle: Text('${_text(paper['examType'])}${_text(paper['term']).isNotEmpty ? ' · ${_text(paper['term'])}' : ''}${_text(paper['maximumMarks']).isNotEmpty ? ' · ${_text(paper['maximumMarks'])} marks' : ''}\n${_text(room?['name'])} ${_text(room?['section'])} · ${_text(subject?['name'])} · by ${_text(uploader?['name'], 'School')}', maxLines: 2, overflow: TextOverflow.ellipsis),
      isThreeLine: true,
      trailing: PopupMenuButton<String>(onSelected: (action) async {
        if (action == 'preview') await _preview(paper);
        if (action == 'download') await _download(paper);
        if (action == 'share') await _share(paper);
        if (action == 'edit') await _edit(paper);
        if (action == 'replace') await _replace(paper);
        if (action == 'publish') { try { await _repo.publish(_text(paper['id']), !published); await _load(); } catch (error) { _message(_errorText(error)); } }
        if (action == 'delete') await _delete(paper);
      }, itemBuilder: (_) => [
        const PopupMenuItem(value: 'preview', child: Text('Preview')),
        const PopupMenuItem(value: 'download', child: Text('Download')),
        const PopupMenuItem(value: 'share', child: Text('Share')),
        if (_canManage) ...[
          const PopupMenuDivider(),
          const PopupMenuItem(value: 'edit', child: Text('Edit details / move folder')),
          const PopupMenuItem(value: 'replace', child: Text('Replace file')),
          PopupMenuItem(value: 'publish', child: Text(published ? 'Unpublish' : 'Publish')),
          const PopupMenuItem(value: 'delete', child: Text('Delete')),
        ],
      ]),
      onTap: () => _preview(paper),
    ));
  }

  Widget _recentUploads() {
    final recent = (_dashboard['recentUploads'] as List? ?? []).map((row) => Map<String, dynamic>.from(row as Map)).toList();
    if (recent.isEmpty) return const SizedBox.shrink();
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [const Text('Recently uploaded', style: TextStyle(fontSize: 17, color: _navy, fontWeight: FontWeight.w800)), const SizedBox(height: 8), ...recent.map(_paperCard)]);
  }

  String _className(String? id) { for (final row in _classes) { if (_text(row['id']) == id) return '${_text(row['name'])} ${_text(row['section'])}'.trim(); } return 'All classes'; }
  String _subjectName(String? id) { for (final row in _subjects) { if (_text(row['id']) == id) return _text(row['name']); } return 'Subject'; }
  IconData _fileIcon(String mime) => mime.startsWith('image/') ? Icons.image_outlined : mime.contains('pdf') ? Icons.picture_as_pdf_outlined : mime.contains('word') || mime.contains('document') ? Icons.description_outlined : Icons.insert_drive_file_outlined;
  Widget _empty(String title, String message) => Container(margin: const EdgeInsets.only(top: 8), padding: const EdgeInsets.all(22), decoration: BoxDecoration(color: Colors.white, border: Border.all(color: const Color(0xFFE2E8F0)), borderRadius: BorderRadius.circular(16)), child: Column(children: [const Icon(Icons.folder_open_outlined, size: 38, color: Color(0xFF94A3B8)), const SizedBox(height: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.w800, color: _navy)), const SizedBox(height: 4), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _muted))]));
}
