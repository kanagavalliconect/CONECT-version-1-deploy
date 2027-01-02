import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../data/learning_resources_repository.dart';

class LearningResourcesPage extends StatefulWidget {
  const LearningResourcesPage({super.key, required this.role});
  final String role;
  @override State<LearningResourcesPage> createState() => _LearningResourcesPageState();
}

class _LearningResourcesPageState extends State<LearningResourcesPage> {
  final _repo = LearningResourcesRepository();
  final _search = TextEditingController();
  int _tab = 0;
  bool _busy = false;
  String? _error;
  String? _childId;
  String? _subjectId;
  String? _difficulty;
  Map<String, dynamic> _summary = {};
  List<Map<String, dynamic>> _options = [], _children = [], _questions = [], _resources = [];
  bool get _canCreate => widget.role == 'ADMIN' || widget.role == 'TEACHER';
  bool get _isAdmin => widget.role == 'ADMIN';

  @override void initState() { super.initState(); _load(); }
  @override void dispose() { _search.dispose(); super.dispose(); }

  Future<void> _load() async {
    setState(() { _busy = true; _error = null; });
    try {
      if (widget.role == 'PARENT') {
        _children = await _repo.children();
        _childId ??= _children.isNotEmpty ? _children.first['id'] as String : null;
      }
      final values = await Future.wait([
        _repo.summary(childId: _childId), _repo.questions(search: _search.text.trim(), subjectId: _subjectId, difficulty: _difficulty, childId: _childId),
        _repo.resources(search: _search.text.trim(), subjectId: _subjectId, childId: _childId), _repo.options(childId: _childId),
      ]);
      _summary = values[0] as Map<String, dynamic>; _questions = values[1] as List<Map<String, dynamic>>;
      _resources = values[2] as List<Map<String, dynamic>>; _options = values[3] as List<Map<String, dynamic>>;
    } catch (e) { _error = e.toString(); }
    if (mounted) setState(() => _busy = false);
  }

  void _toast(String text) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating)); }
  String _s(dynamic value, [String fallback = '']) => value?.toString() ?? fallback;

  @override Widget build(BuildContext context) {
    const navy = Color(0xFF0F172A);
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      drawer: widget.role == 'ADMIN' ? null : const AppDrawer(),
      appBar: widget.role == 'ADMIN'
          ? null
          : AppBar(
              backgroundColor: navy,
              foregroundColor: Colors.white,
              title: const Text(
                'Learning Hub',
                style: TextStyle(fontWeight: FontWeight.w700),
              ),
              leading: Builder(
                builder: (drawerContext) => IconButton(
                  tooltip: 'Open navigation menu',
                  icon: const Icon(Icons.menu_rounded),
                  onPressed: () => Scaffold.of(drawerContext).openDrawer(),
                ),
              ),
              actions: [
                IconButton(
                  onPressed: _load,
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh),
                ),
              ],
            ),
      floatingActionButton: _canCreate ? FloatingActionButton.extended(onPressed: _create, backgroundColor: navy, foregroundColor: Colors.white, icon: const Icon(Icons.add), label: Text(_tab == 0 ? 'Question' : 'Resource')) : null,
      body: SafeArea(child: _busy && _questions.isEmpty && _resources.isEmpty ? const Center(child: CircularProgressIndicator()) : RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 100), children: [
        if (_error != null) _errorCard(),
        if (widget.role == 'PARENT' && _children.isNotEmpty) _childPicker(),
        if (widget.role == 'PARENT') const Padding(padding: EdgeInsets.only(bottom: 12), child: Text('Support your child’s learning by reviewing the available study materials and practice activities.', style: TextStyle(color: Color(0xFF475569)))),
        _summaryCards(),
        const SizedBox(height: 18),
        TextField(controller: _search, onSubmitted: (_) => _load(), decoration: InputDecoration(hintText: 'Search questions and resources', prefixIcon: const Icon(Icons.search), suffixIcon: IconButton(onPressed: _load, icon: const Icon(Icons.arrow_forward)), filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(16), borderSide: BorderSide.none))),
        const SizedBox(height: 12),
        _filters(),
        const SizedBox(height: 14),
        SegmentedButton<int>(segments: const [ButtonSegment(value: 0, label: Text('Questions'), icon: Icon(Icons.quiz_outlined)), ButtonSegment(value: 1, label: Text('Resources'), icon: Icon(Icons.menu_book_outlined))], selected: {_tab}, onSelectionChanged: (v) => setState(() => _tab = v.first)),
        const SizedBox(height: 10),
        if (_tab == 0) ..._questionList() else ..._resourceList(),
      ]))),
    );
  }

  Widget _childPicker() => Padding(padding: const EdgeInsets.only(bottom: 12), child: DropdownButtonFormField<String>(value: _childId, decoration: _decoration('Viewing child'), items: _children.map((c) => DropdownMenuItem(value: c['id'] as String, child: Text(_s(c['name'])))).toList(), onChanged: (v) { _childId = v; _load(); }));
  Widget _summaryCards() {
    final cards = widget.role == 'STUDENT' || widget.role == 'PARENT' ? [('Questions', _s(_summary['published'], '0'), Icons.quiz_outlined), ('Resources', _s(_summary['resources'], '0'), Icons.menu_book_outlined), ('Practiced', _s(_summary['practiceCount'], '0'), Icons.check_circle_outline), ('Accuracy', '${_s(_summary['accuracy'], '0')}%', Icons.insights_outlined)] : [('Questions', _s(_summary['questions'], '0'), Icons.quiz_outlined), ('Resources', _s(_summary['resources'], '0'), Icons.menu_book_outlined), ('Pending', _s(_summary['pending'], '0'), Icons.pending_actions), ('Published', _s(_summary['published'], '0'), Icons.public)];
    return GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: cards.length, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 2.45, mainAxisSpacing: 10, crossAxisSpacing: 10), itemBuilder: (_, i) => _metric(cards[i].$1, cards[i].$2, cards[i].$3));
  }
  Widget _metric(String title, String value, IconData icon) => Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x090F172A), blurRadius: 12, offset: Offset(0, 4))]), child: Row(children: [Container(width: 36, height: 36, decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(11)), child: Icon(icon, color: const Color(0xFF2563EB), size: 19)), const SizedBox(width: 9), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, mainAxisAlignment: MainAxisAlignment.center, children: [Text(value, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))), Text(title, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: Color(0xFF64748B)))]))]));
  Widget _filters() => Row(children: [Expanded(child: DropdownButtonFormField<String?>(value: _subjectId, decoration: _decoration('All subjects'), items: [const DropdownMenuItem<String?>(value: null, child: Text('All subjects')), ..._uniqueOptions().map((o) => DropdownMenuItem<String?>(value: _s((o['subject'] as Map?)?['id']), child: Text(_s((o['subject'] as Map?)?['name']))))], onChanged: (v) { _subjectId = v; _load(); })), if (_tab == 0) ...[const SizedBox(width: 10), Expanded(child: DropdownButtonFormField<String?>(value: _difficulty, decoration: _decoration('Difficulty'), items: const [DropdownMenuItem<String?>(value: null, child: Text('Any level')), DropdownMenuItem<String?>(value: 'EASY', child: Text('Easy')), DropdownMenuItem<String?>(value: 'MEDIUM', child: Text('Medium')), DropdownMenuItem<String?>(value: 'HARD', child: Text('Hard'))], onChanged: (v) { _difficulty = v; _load(); }))]]);
  List<Map<String, dynamic>> _uniqueOptions() { final seen = <String>{}; return _options.where((o) => seen.add(_s((o['subject'] as Map?)?['id']))).toList(); }
  List<Map<String, dynamic>> _classOptions() { final seen = <String>{}; return _options.where((o) => seen.add(_s((o['classRoom'] as Map?)?['id']))).toList(); }
  List<Map<String, dynamic>> _subjectsForClass(String? classRoomId) { final seen = <String>{}; return _options.where((o) => _s((o['classRoom'] as Map?)?['id']) == classRoomId && seen.add(_s((o['subject'] as Map?)?['id']))).toList(); }
  InputDecoration _decoration(String label) => InputDecoration(labelText: label, filled: true, fillColor: Colors.white, contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10), border: OutlineInputBorder(borderRadius: BorderRadius.circular(13), borderSide: BorderSide.none));
  Widget _errorCard() => Card(color: const Color(0xFFFFF1F2), child: Padding(padding: const EdgeInsets.all(14), child: Text(_error!, style: const TextStyle(color: Color(0xFF9F1239)))));
  List<Widget> _questionList() {
    if (_questions.isEmpty) return [_empty('No questions found', 'Try another subject or search term.')];
    return _questions.map((q) {
      final subject = (q['subject'] as Map?)?['name'] ?? 'Question';
      final status = _s(q['status']);
      return Card(margin: const EdgeInsets.only(bottom: 10), elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)), child: Padding(padding: const EdgeInsets.all(15), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(child: Text(_s(q['title']), style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15))),
          _pill(_s(q['difficulty'], 'MEDIUM')),
          if (_isAdmin && status == 'PENDING') PopupMenuButton<String>(onSelected: (v) async { await _repo.review(_s(q['id']), v); _load(); }, itemBuilder: (_) => const [PopupMenuItem(value: 'APPROVED', child: Text('Approve and publish')), PopupMenuItem(value: 'REJECTED', child: Text('Reject'))]),
          if (_isAdmin && status == 'APPROVED') PopupMenuButton<String>(onSelected: (v) async { await _repo.setPublished(_s(q['id']), v == 'PUBLISH'); _load(); }, itemBuilder: (_) => [PopupMenuItem(value: 'PUBLISH', child: Text(q['isPublished'] == true ? 'Unpublish' : 'Publish'))]),
        ]),
        const SizedBox(height: 6),
        Text(_s(q['content']), maxLines: 4, overflow: TextOverflow.ellipsis, style: const TextStyle(color: Color(0xFF475569), height: 1.35)),
        const SizedBox(height: 10),
        Wrap(spacing: 7, runSpacing: 5, children: [_pill(_s(subject)), if (_s(q['chapter']).isNotEmpty) _pill(_s(q['chapter'])), _pill('${_s(q['marks'], '1')} marks')]),
        const SizedBox(height: 8),
        Row(children: [
          if (widget.role == 'STUDENT') TextButton.icon(onPressed: () async { await _repo.bookmark(_s(q['id'])); _toast('Saved to bookmarks'); }, icon: const Icon(Icons.bookmark_add_outlined), label: const Text('Save')),
          const Spacer(),
          if (widget.role == 'STUDENT' && _s(q['type']) == 'MCQ') FilledButton.tonalIcon(onPressed: () => _practice(q), icon: const Icon(Icons.play_arrow), label: const Text('Practice')),
        ]),
      ])));
    }).toList();
  }
  List<Widget> _resourceList() {
    if (_resources.isEmpty) return [_empty('No learning resources yet', 'Shared notes and materials will appear here.')];
    return _resources.map((r) => Card(
      margin: const EdgeInsets.only(bottom: 10), elevation: 0,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ListTile(
        contentPadding: const EdgeInsets.all(13),
        leading: Container(width: 46, height: 46, decoration: BoxDecoration(color: const Color(0xFFEFF6FF), borderRadius: BorderRadius.circular(13)), child: Icon(_resourceIcon(_s(r['category'])), color: const Color(0xFF2563EB))),
        title: Text(_s(r['title']), style: const TextStyle(fontWeight: FontWeight.w700)),
        subtitle: Padding(padding: const EdgeInsets.only(top: 5), child: Text('${_s((r['subject'] as Map?)?['name'])} / ${_s(r['category'])} / ${_s((r['createdBy'] as Map?)?['name'])}', maxLines: 2)),
        trailing: _isAdmin && _s(r['status']) != 'PUBLISHED'
            ? PopupMenuButton<String>(onSelected: (v) async { await _repo.setResourcePublished(_s(r['id']), v == 'PUBLISH'); _load(); }, itemBuilder: (_) => const [PopupMenuItem(value: 'PUBLISH', child: Text('Approve and publish')), PopupMenuItem(value: 'UNPUBLISH', child: Text('Reject / unpublish'))])
            : IconButton(tooltip: r['allowDownload'] == true ? 'Open resource' : 'View only', onPressed: () async { try { final result = await _repo.view(_s(r['id']), childId: _childId); final url = result['url']; if (url != null) await launchUrl(Uri.parse(url.toString()), mode: LaunchMode.externalApplication); } catch (e) { _toast(e.toString()); } }, icon: const Icon(Icons.open_in_new)),
      ),
    )).toList();
  }
  Widget _pill(String text) => Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4), decoration: BoxDecoration(color: const Color(0xFFF1F5F9), borderRadius: BorderRadius.circular(20)), child: Text(text, style: const TextStyle(fontSize: 11, color: Color(0xFF475569))));
  IconData _resourceIcon(String kind) => switch (kind.toUpperCase()) { 'VIDEO' => Icons.play_circle_outline, 'AUDIO' => Icons.headphones_outlined, 'WORKSHEET' => Icons.assignment_outlined, 'PRESENTATION' => Icons.slideshow_outlined, _ => Icons.description_outlined };
  Widget _empty(String title, String body) => Container(margin: const EdgeInsets.only(top: 16), padding: const EdgeInsets.all(24), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Column(children: [const Icon(Icons.auto_stories_outlined, size: 34, color: Color(0xFF94A3B8)), const SizedBox(height: 8), Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 4), Text(body, textAlign: TextAlign.center, style: const TextStyle(color: Color(0xFF64748B)))]));

  Future<void> _practice(Map<String, dynamic> q) async {
    final options = (q['options'] is List) ? (q['options'] as List).map((e) => e.toString()).toList() : <String>[];
    if (options.isEmpty) { _toast('This question has no answer options yet'); return; }
    String? selected;
    final answer = await showDialog<String>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(title: Text(_s(q['title'])), content: Column(mainAxisSize: MainAxisSize.min, children: options.map((o) => RadioListTile<String>(value: o, groupValue: selected, title: Text(o), onChanged: (v) => setDialog(() => selected = v))).toList()), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: selected == null ? null : () => Navigator.pop(ctx, selected), child: const Text('Check answer'))])));
    if (answer == null) return;
    try { final result = await _repo.practice({_s(q['id']): answer}); final correct = (result['answers'] as List).first['isCorrect'] == true; if (!mounted) return; await showDialog<void>(context: context, builder: (ctx) => AlertDialog(title: Text(correct ? 'Correct answer' : 'Keep practicing'), content: Text('${result['score']} of ${result['total']} · ${_s((result['answers'] as List).first['explanation'], 'Review this question and try again.') }'), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Done'))])); _load(); } catch (e) { _toast(e.toString()); }
  }

  Future<void> _create() async {
    if (_options.isEmpty) { _toast('No class and subject assignments are available'); return; }
    _tab == 0 ? await _createQuestion() : await _createResource();
  }
  Future<void> _createQuestion() async {
    final title = TextEditingController(), content = TextEditingController(), chapter = TextEditingController();
    final optionFields = List.generate(4, (_) => TextEditingController());
    String? classRoomId = _s(_options.first['classRoom']?['id']); String? subjectId = _s(_options.first['subject']?['id']); String difficulty = 'MEDIUM';
    String? correctAnswer;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
      title: const Text('Create question'),
      content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
        TextField(controller: title, decoration: _decoration('Question title')),
        const SizedBox(height: 10),
        TextField(controller: content, maxLines: 4, decoration: _decoration('Question content')),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(value: classRoomId, decoration: _decoration('Class'), items: _classOptions().map((o) => DropdownMenuItem<String>(value: _s(o['classRoom']['id']), child: Text('${_s(o['classRoom']['name'])} ${_s(o['classRoom']['section'])}'))).toList(), onChanged: (v) { final subjects = _subjectsForClass(v); setDialog(() { classRoomId = v; subjectId = subjects.isEmpty ? null : _s(subjects.first['subject']['id']); }); }),
        const SizedBox(height: 10),
        DropdownButtonFormField<String>(value: subjectId, decoration: _decoration('Subject'), items: _subjectsForClass(classRoomId).map((o) => DropdownMenuItem<String>(value: _s(o['subject']['id']), child: Text(_s(o['subject']['name'])))).toList(), onChanged: (v) => setDialog(() => subjectId = v)),
        const SizedBox(height: 10),
        TextField(controller: chapter, decoration: _decoration('Chapter (optional)')),
        const SizedBox(height: 10),
        for (var i = 0; i < optionFields.length; i++) ...[
          TextField(controller: optionFields[i], decoration: _decoration('Option ${i + 1}')),
          RadioListTile<String>(dense: true, contentPadding: EdgeInsets.zero, value: '$i', groupValue: correctAnswer, title: const Text('Set as correct answer'), onChanged: (v) => setDialog(() => correctAnswer = v)),
        ],
        DropdownButtonFormField<String>(value: difficulty, decoration: _decoration('Difficulty'), items: const [DropdownMenuItem(value: 'EASY', child: Text('Easy')), DropdownMenuItem(value: 'MEDIUM', child: Text('Medium')), DropdownMenuItem(value: 'HARD', child: Text('Hard'))], onChanged: (v) => setDialog(() => difficulty = v ?? 'MEDIUM')),
      ]))),
      actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Submit for review'))],
    )));
    if (ok == true) {
      final options = optionFields.map((field) => field.text.trim()).where((value) => value.isNotEmpty).toList();
      if (title.text.trim().isEmpty || content.text.trim().isEmpty || options.length < 2 || correctAnswer == null || int.parse(correctAnswer!) >= options.length) { _toast('Add the question, at least two options, and select the correct answer'); return; }
      try { await _repo.createQuestion({'title': title.text.trim(), 'content': content.text.trim(), 'classRoomId': classRoomId, 'subjectId': subjectId, 'chapter': chapter.text.trim(), 'difficulty': difficulty, 'type': 'MCQ', 'options': options, 'correctAnswer': options[int.parse(correctAnswer!)], 'marks': 1}); _toast('Question submitted'); await _load(); } catch (e) { _toast(e.toString()); }
    }
  }
  Future<void> _createResource() async {
    final title = TextEditingController(), description = TextEditingController();
    String? fileUrl; String? classRoomId = _s(_options.first['classRoom']['id']); String? subjectId = _s(_options.first['subject']['id']); String category = 'NOTES';
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setDialog) => AlertDialog(
          title: const Text('Share a learning resource'),
          content: SizedBox(
            width: 460,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextField(controller: title, decoration: _decoration('Resource title')),
                  const SizedBox(height: 10),
                  TextField(controller: description, maxLines: 2, decoration: _decoration('Description')),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: classRoomId,
                    decoration: _decoration('Class'),
                    items: _classOptions().map((o) => DropdownMenuItem<String>(value: _s(o['classRoom']['id']), child: Text('${_s(o['classRoom']['name'])} ${_s(o['classRoom']['section'])}'))).toList(),
                    onChanged: (v) { final subjects = _subjectsForClass(v); setDialog(() { classRoomId = v; subjectId = subjects.isEmpty ? null : _s(subjects.first['subject']['id']); }); },
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: subjectId,
                    decoration: _decoration('Subject'),
                    items: _subjectsForClass(classRoomId).map((o) => DropdownMenuItem<String>(value: _s(o['subject']['id']), child: Text(_s(o['subject']['name'])))).toList(),
                    onChanged: (v) => setDialog(() => subjectId = v),
                  ),
                  const SizedBox(height: 10),
                  DropdownButtonFormField<String>(
                    value: category,
                    decoration: _decoration('Type'),
                    items: const [
                      DropdownMenuItem(value: 'NOTES', child: Text('Notes / PDF')),
                      DropdownMenuItem(value: 'VIDEO', child: Text('Video lesson')),
                      DropdownMenuItem(value: 'WORKSHEET', child: Text('Worksheet')),
                      DropdownMenuItem(value: 'PRESENTATION', child: Text('Presentation')),
                      DropdownMenuItem(value: 'AUDIO', child: Text('Audio lesson')),
                    ],
                    onChanged: (v) => setDialog(() => category = v ?? 'NOTES'),
                  ),
                  const SizedBox(height: 10),
                  OutlinedButton.icon(
                    onPressed: () async {
                      final picked = await FilePicker.pickFiles(withData: false);
                      final file = picked?.files.single;
                      if (file?.path == null) return;
                      try {
                        fileUrl = await _repo.upload(file!.path!, file.name);
                        setDialog(() {});
                      } catch (e) {
                        _toast(e.toString());
                      }
                    },
                    icon: const Icon(Icons.upload_file),
                    label: Text(fileUrl == null ? 'Choose and upload file' : 'File uploaded'),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
            FilledButton(onPressed: () => Navigator.pop(ctx, true), child: const Text('Share resource')),
          ],
        ),
      ),
    );
    if (ok == true) { if (title.text.trim().isEmpty || fileUrl == null) { _toast('Add a title and upload a file'); return; } try { await _repo.createResource({'title': title.text.trim(), 'description': description.text.trim(), 'classRoomId': classRoomId, 'subjectId': subjectId, 'category': category, 'fileUrl': fileUrl, 'allowDownload': true}); _toast('Resource submitted'); await _load(); } catch (e) { _toast(e.toString()); } }
  }
}
