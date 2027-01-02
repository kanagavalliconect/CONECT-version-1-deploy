import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../data/credits_repository.dart';

class CreditsPage extends StatefulWidget {
  const CreditsPage({super.key, required this.role});
  final String role;
  @override State<CreditsPage> createState() => _CreditsPageState();
}

class _CreditsPageState extends State<CreditsPage> {
  static const _navy = Color(0xFF0F172A), _blue = Color(0xFF2563EB), _muted = Color(0xFF64748B);
  final _repo = CreditsRepository();
  bool _loading = true;
  String? _error, _childId;
  String _period = 'all';
  Map<String, dynamic> _dashboard = {};
  List<Map<String, dynamic>> _children = [], _students = [], _categories = [], _milestones = [], _transactions = [], _leaderboard = [], _requests = [];
  bool get _admin => widget.role.toUpperCase() == 'ADMIN';
  bool get _teacher => widget.role.toUpperCase() == 'TEACHER';
  bool get _parent => widget.role.toUpperCase() == 'PARENT';

  @override void initState() { super.initState(); _load(); }
  dynamic _value(Map<String, dynamic> row, String key) => row[key];
  String _text(dynamic value, [String fallback = '']) => value?.toString() ?? fallback;

  Future<void> _load() async {
    if (mounted) setState(() { _loading = true; _error = null; });
    try {
      if (_parent) {
        _children = await _repo.children();
        _childId ??= _children.isEmpty ? null : _text(_children.first['id']);
        if (_children.isEmpty) {
          if (mounted) setState(() { _dashboard = {}; _transactions = []; _leaderboard = []; _loading = false; });
          return;
        }
      }
      final results = await Future.wait([
        _repo.dashboard(childId: _childId), _repo.categories(), _repo.milestones(),
        _repo.transactions(childId: _childId), _repo.leaderboard(period: _period),
        if (_admin || _teacher) _repo.students(),
        if (_admin || _teacher) _repo.requests(status: _admin ? 'PENDING' : 'ALL'),
      ]);
      _dashboard = results[0] as Map<String, dynamic>;
      _categories = results[1] as List<Map<String, dynamic>>;
      _milestones = results[2] as List<Map<String, dynamic>>;
      _transactions = results[3] as List<Map<String, dynamic>>;
      _leaderboard = results[4] as List<Map<String, dynamic>>;
      var index = 5;
      if (_admin || _teacher) _students = results[index++] as List<Map<String, dynamic>>;
      if (_admin || _teacher) _requests = results[index] as List<Map<String, dynamic>>;
    } catch (error) { _error = error.toString(); }
    if (mounted) setState(() => _loading = false);
  }

  void _message(String text) { if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text), behavior: SnackBarBehavior.floating)); }

  @override Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF4F6FA),
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: _navy,
        foregroundColor: Colors.white,
        title: const Text(
          'Credits & Achievements',
          style: TextStyle(fontWeight: FontWeight.w700),
        ),
        leading: Builder(
          builder: (drawerContext) => IconButton(
            tooltip: 'Open navigation menu',
            icon: const Icon(Icons.menu_rounded),
            onPressed: () => Scaffold.of(drawerContext).openDrawer(),
          ),
        ),
        actions: [IconButton(onPressed: _load, icon: const Icon(Icons.refresh))],
      ),
      floatingActionButton: _admin || _teacher ? FloatingActionButton.extended(onPressed: _awardOrRequest, backgroundColor: _navy, foregroundColor: Colors.white, icon: Icon(_admin ? Icons.add : Icons.volunteer_activism_outlined), label: Text(_admin ? 'Award credits' : 'Recognize student')) : null,
      body: SafeArea(child: RefreshIndicator(onRefresh: _load, child: ListView(padding: const EdgeInsets.fromLTRB(16, 14, 16, 96), children: [
        if (_parent && _children.isNotEmpty) _childSelector(),
        if (_parent && _children.isEmpty && !_loading) _empty('No linked student found', 'Ask your school administrator to connect your parent account to your child’s student profile.'),
        if (_parent) const Padding(padding: EdgeInsets.only(bottom: 14), child: Text("Every achievement represents your child's effort, growth and dedication. Celebrate every milestone!", style: TextStyle(color: _muted, height: 1.4))),
        if (_error != null) _errorBox(),
        if (_loading && _dashboard.isEmpty) const Padding(padding: EdgeInsets.all(32), child: Center(child: CircularProgressIndicator())),
        if (_admin) ..._adminBody(),
        if (_teacher) ..._teacherBody(),
        if (!_admin && !_teacher) ..._studentParentBody(),
      ]))),
    );
  }

  Widget _childSelector() => Padding(padding: const EdgeInsets.only(bottom: 12), child: DropdownButtonFormField<String>(value: _childId, decoration: _decoration('Viewing child'), items: _children.map((child) => DropdownMenuItem(value: _text(child['id']), child: Text(_text(child['name'])))).toList(), onChanged: (value) { _childId = value; _load(); }));
  InputDecoration _decoration(String label) => InputDecoration(labelText: label, filled: true, fillColor: Colors.white, border: OutlineInputBorder(borderRadius: BorderRadius.circular(13)));
  Widget _errorBox() => Container(margin: const EdgeInsets.only(bottom: 14), padding: const EdgeInsets.all(14), decoration: BoxDecoration(color: const Color(0xFFFFF1F2), borderRadius: BorderRadius.circular(14)), child: Text(_error!, style: const TextStyle(color: Color(0xFF9F1239))));

  List<Widget> _adminBody() => [
    _heading('Achievement overview', 'Recognize effort and track student growth.'),
    _metrics([('Students', _text(_dashboard['totalStudents'], '0'), Icons.groups_outlined), ('Credits awarded', _text(_dashboard['totalCredits'], '0'), Icons.stars_outlined), ('This month', _text(_dashboard['creditsThisMonth'], '0'), Icons.calendar_month_outlined), ('Achievements', _text(_dashboard['totalAchievements'], '0'), Icons.emoji_events_outlined), ('Pending requests', _text(_dashboard['pendingRequests'], '0'), Icons.pending_actions_outlined), ('Categories', _text(_dashboard['activeCategories'], '0'), Icons.category_outlined)]),
    _section('Teacher requests', trailing: '${_requests.length} pending'),
    if (_requests.isEmpty) _empty('No pending requests', 'Teacher submissions will appear here for review.') else ..._requests.map(_requestCard),
    _section('Top students'),
    if ((_dashboard['topStudents'] as List? ?? []).isEmpty) _empty('No credits awarded yet', 'Award the first achievement to start the leaderboard.') else ...(_dashboard['topStudents'] as List).cast<Map>().map((row) => _leaderboardTile(Map<String, dynamic>.from(row))),
    _section('Recent credit history'),
    if (_transactions.isEmpty) _empty('No transactions yet', 'Every award and correction will be kept in this history.') else ..._transactions.take(15).map((row) => _transactionCard(row, canRevoke: true)),
  ];

  List<Widget> _teacherBody() => [
    _heading('Teacher recognition', 'Celebrate student effort with a credit request.'),
    _metrics([('Credits awarded', _text(_dashboard['totalCreditsAwarded'], '0'), Icons.stars_outlined), ('Students recognized', _text(_dashboard['studentsRewarded'], '0'), Icons.groups_outlined), ('Pending', _text(_dashboard['pendingRequests'], '0'), Icons.pending_actions_outlined), ('Approved', _text(_dashboard['approvedRequests'], '0'), Icons.check_circle_outline), ('Rejected', _text(_dashboard['rejectedRequests'], '0'), Icons.highlight_off_outlined)]),
    _section('My requests'),
    if (_requests.isEmpty) _empty('No requests yet', 'Use Recognize student to submit an achievement for review.') else ..._requests.map(_requestCard),
    _section('Recent awards'),
    if (_transactions.isEmpty) _empty('No awards yet', 'Approved credit awards will appear here.') else ..._transactions.take(15).map((row) => _transactionCard(row)),
  ];

  List<Widget> _studentParentBody() {
    final total = _num(_dashboard['totalCredits']);
    final milestones = _milestones.where((item) => item['isActive'] != false).toList()..sort((a, b) => _num(a['threshold']).compareTo(_num(b['threshold'])));
    final nextRows = milestones.where((item) => _num(item['threshold']) > total).toList();
    final previousRows = milestones.where((item) => _num(item['threshold']) <= total).toList();
    final next = nextRows.isEmpty ? null : nextRows.first;
    final previous = previousRows.isEmpty ? null : previousRows.last;
    final currentFloor = _num(previous?['threshold']);
    final nextTarget = _num(next?['threshold']);
    final progress = next == null ? 1.0 : ((total - currentFloor) / (nextTarget - currentFloor)).clamp(0.0, 1.0).toDouble();
    return [
      _heading(_parent ? 'Your child’s achievements' : 'Your achievements', 'Every step forward deserves recognition.'),
      _metrics([('Total credits', _text(_dashboard['totalCredits'], '0'), Icons.stars_rounded), ('This month', _text(_dashboard['creditsThisMonth'], '0'), Icons.calendar_month_outlined), ('Achievements', _text(_dashboard['totalAchievements'], '0'), Icons.emoji_events_outlined), if (_dashboard['rank'] != null) ('Class rank', '#${_dashboard['rank']}', Icons.leaderboard_outlined)]),
      if (next != null || previous != null) _milestoneCard(total, next, previous, progress),
      _section('Badges'),
      if ((_dashboard['badges'] as List? ?? []).isEmpty) _empty('Your badges will appear here', 'Reach a credit milestone to earn a badge.') else Wrap(spacing: 8, runSpacing: 8, children: (_dashboard['badges'] as List).map((badge) => _badge(Map<String, dynamic>.from(badge as Map))).toList()),
      _section('Leaderboard', trailing: _dashboard['leaderboardVisible'] == false ? 'Hidden by school' : null),
      if (_dashboard['leaderboardVisible'] == false) _empty('Rankings are private', 'Your school has chosen to keep student rankings private.') else ...[
        SegmentedButton<String>(segments: const [ButtonSegment(value: 'all', label: Text('All time')), ButtonSegment(value: 'monthly', label: Text('This month')), ButtonSegment(value: 'annual', label: Text('This year'))], selected: {_period}, onSelectionChanged: (value) { _period = value.first; _load(); }),
        if (_leaderboard.isEmpty) _empty('No leaderboard yet', 'Student rankings appear after credits are awarded.') else ..._leaderboard.take(10).map(_leaderboardTile),
      ],
      _section('Achievement history'),
      if (_transactions.isEmpty) _empty('Your story starts here', 'New achievements will be added to this timeline.') else ..._transactions.map((row) => _transactionCard(row)),
    ];
  }

  int _num(dynamic value) => value is num ? value.toInt() : int.tryParse('$value') ?? 0;
  Widget _heading(String title, String subtitle) => Padding(padding: const EdgeInsets.only(bottom: 14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(title, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w800, color: Color(0xFF0F172A))), const SizedBox(height: 4), Text(subtitle, style: const TextStyle(color: _muted))]));
  Widget _metrics(List<(String, String, IconData)> items) => GridView.builder(shrinkWrap: true, physics: const NeverScrollableScrollPhysics(), itemCount: items.length, gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(crossAxisCount: 2, childAspectRatio: 2.3, crossAxisSpacing: 10, mainAxisSpacing: 10), itemBuilder: (_, index) { final item = items[index]; return Container(padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16), boxShadow: const [BoxShadow(color: Color(0x090F172A), blurRadius: 12, offset: Offset(0, 4))]), child: Row(children: [Icon(item.$3, color: _blue), const SizedBox(width: 10), Expanded(child: Column(mainAxisAlignment: MainAxisAlignment.center, crossAxisAlignment: CrossAxisAlignment.start, children: [Text(item.$2, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: _navy)), Text(item.$1, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, color: _muted))]))])); });
  Widget _section(String title, {String? trailing}) => Padding(padding: const EdgeInsets.fromLTRB(2, 22, 2, 10), child: Row(children: [Expanded(child: Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800, color: _navy))), if (trailing != null) Text(trailing, style: const TextStyle(color: _muted, fontSize: 12))]));
  Widget _empty(String title, String message) => Container(margin: const EdgeInsets.only(bottom: 8), padding: const EdgeInsets.all(20), decoration: BoxDecoration(color: Colors.white, borderRadius: BorderRadius.circular(16)), child: Column(children: [const Icon(Icons.emoji_events_outlined, color: Color(0xFF94A3B8), size: 30), const SizedBox(height: 7), Text(title, style: const TextStyle(fontWeight: FontWeight.w700)), const SizedBox(height: 4), Text(message, textAlign: TextAlign.center, style: const TextStyle(color: _muted))]));
  Widget _badge(Map<String, dynamic> row) => Chip(avatar: const Icon(Icons.military_tech, color: Color(0xFFB7791F)), label: Text(_text(row['name'])));
  Widget _milestoneCard(int total, Map<String, dynamic>? next, Map<String, dynamic>? previous, double progress) => Container(margin: const EdgeInsets.only(top: 18), padding: const EdgeInsets.all(16), decoration: BoxDecoration(gradient: const LinearGradient(colors: [Color(0xFF172554), Color(0xFF1D4ED8)]), borderRadius: BorderRadius.circular(18)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(next == null ? _text(previous?['name'], 'Milestone reached') : 'Next milestone: ${_text(next['name'])}', style: const TextStyle(color: Colors.white, fontWeight: FontWeight.w700, fontSize: 16)), const SizedBox(height: 7), Text(next == null ? '$total credits earned' : '${_num(next['threshold']) - total} credits to go · $total / ${next['threshold']}', style: const TextStyle(color: Color(0xFFDBEAFE))), const SizedBox(height: 12), ClipRRect(borderRadius: BorderRadius.circular(9), child: LinearProgressIndicator(value: progress, minHeight: 8, backgroundColor: Colors.white24, color: Colors.white))]));

  Widget _leaderboardTile(Map<String, dynamic> row) => Card(elevation: 0, margin: const EdgeInsets.only(bottom: 7), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), child: ListTile(leading: CircleAvatar(backgroundColor: _num(row['rank']) <= 3 ? const Color(0xFFFFF4CF) : const Color(0xFFEFF6FF), child: Text('#${row['rank']}', style: const TextStyle(fontWeight: FontWeight.w800, color: _navy))), title: Text(_text(row['name']), style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${_text((row['classRoom'] as Map?)?['name'])} ${_text((row['classRoom'] as Map?)?['section'])} · ${_text(row['achievementCount'], '0')} achievements'), trailing: Text('${_text(row['totalCredits'], '0')} pts', style: const TextStyle(color: _blue, fontWeight: FontWeight.w800))));
  Widget _transactionCard(Map<String, dynamic> row, {bool canRevoke = false}) { final points = _num(row['points']); return Card(elevation: 0, margin: const EdgeInsets.only(bottom: 8), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)), child: ListTile(leading: CircleAvatar(backgroundColor: points < 0 ? const Color(0xFFFFE4E6) : const Color(0xFFDCFCE7), child: Icon(points < 0 ? Icons.remove : Icons.add, color: points < 0 ? const Color(0xFFBE123C) : const Color(0xFF15803D))), title: Text(_text(row['title']), style: const TextStyle(fontWeight: FontWeight.w700)), subtitle: Text('${_text((row['category'] as Map?)?['name'], _text(row['type']))} · ${_text(row['reason'])}\n${_text((row['actor'] as Map?)?['name'], 'School')}', maxLines: 3, overflow: TextOverflow.ellipsis), isThreeLine: true, trailing: Row(mainAxisSize: MainAxisSize.min, children: [Text('${points > 0 ? '+' : ''}$points', style: TextStyle(color: points < 0 ? const Color(0xFFBE123C) : const Color(0xFF15803D), fontWeight: FontWeight.w800)), if (canRevoke && row['type'] == 'AWARD' && row['reversal'] == null) IconButton(tooltip: 'Revoke with reason', onPressed: () => _revoke(row), icon: const Icon(Icons.undo, color: Color(0xFFB91C1C)))]))); }

  Widget _requestCard(Map<String, dynamic> row) { final student = row['studentProfile'] as Map?; final studentUser = student?['user'] as Map?; final classroom = student?['classRoom'] as Map?; final pending = _text(row['status']) == 'PENDING'; return Card(elevation: 0, margin: const EdgeInsets.only(bottom: 9), shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(15)), child: Padding(padding: const EdgeInsets.all(14), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Row(children: [Expanded(child: Text(_text(row['title']), style: const TextStyle(fontWeight: FontWeight.w800))), _statusPill(_text(row['status']))]), const SizedBox(height: 6), Text('${_text(studentUser?['name'])} · ${_text(classroom?['name'])} ${_text(classroom?['section'])} · ${_text(row['proposedPoints'])} proposed credits', style: const TextStyle(color: _muted)), const SizedBox(height: 6), Text(_text(row['reason'])), if (_text(row['evidenceUrl']).isNotEmpty) Text('Evidence attached', style: TextStyle(color: _blue, fontWeight: FontWeight.w600)), if (pending && _admin) Row(mainAxisAlignment: MainAxisAlignment.end, children: [TextButton(onPressed: () => _reject(row), child: const Text('Reject')), const SizedBox(width: 8), FilledButton(onPressed: () => _approve(row), child: const Text('Approve'))]), if (!pending && _text(row['reviewReason']).isNotEmpty) Text('Review: ${row['reviewReason']}', style: const TextStyle(color: _muted))]))); }
  Widget _statusPill(String status) => Container(padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5), decoration: BoxDecoration(color: status == 'APPROVED' ? const Color(0xFFDCFCE7) : status == 'REJECTED' ? const Color(0xFFFFE4E6) : const Color(0xFFFFF7CC), borderRadius: BorderRadius.circular(20)), child: Text(status, style: const TextStyle(fontSize: 10, fontWeight: FontWeight.w800)));

  Future<void> _awardOrRequest() async {
    if (_students.isEmpty || _categories.isEmpty) { _message('No eligible students or achievement categories are available.'); return; }
    final title = TextEditingController(), reason = TextEditingController(), description = TextEditingController(), points = TextEditingController(text: '10');
    String? studentId = _text(_students.first['id']); String? categoryId = _text(_categories.first['id']); String? evidenceUrl;
    final ok = await showDialog<bool>(context: context, builder: (ctx) => StatefulBuilder(builder: (ctx, refresh) => AlertDialog(title: Text(_admin ? 'Award credits' : 'Submit achievement request'), content: SizedBox(width: 460, child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
      DropdownButtonFormField<String>(value: studentId, decoration: _decoration('Student'), items: _students.map((row) { final user = row['user'] as Map?; final room = row['classRoom'] as Map?; return DropdownMenuItem<String>(value: _text(row['id']), child: Text('${_text(user?['name'])} · ${_text(room?['name'])} ${_text(room?['section'])}', overflow: TextOverflow.ellipsis)); }).toList(), onChanged: (value) => refresh(() => studentId = value)),
      const SizedBox(height: 10), DropdownButtonFormField<String>(value: categoryId, decoration: _decoration('Category'), items: _categories.map((row) => DropdownMenuItem<String>(value: _text(row['id']), child: Text(_text(row['name'])))).toList(), onChanged: (value) => refresh(() => categoryId = value)),
      const SizedBox(height: 10), TextField(controller: title, maxLength: 160, decoration: _decoration('Achievement title')),
      const SizedBox(height: 10), TextField(controller: description, maxLines: 2, decoration: _decoration('Description (optional)')),
      const SizedBox(height: 10), TextField(controller: reason, maxLines: 2, decoration: _decoration('Award reason')),
      const SizedBox(height: 10), TextField(controller: points, keyboardType: TextInputType.number, decoration: _decoration('Credits')),
      const SizedBox(height: 8), OutlinedButton.icon(onPressed: () async { final file = (await FilePicker.pickFiles(withData: true, type: FileType.custom, allowedExtensions: ['pdf', 'png', 'jpg', 'jpeg']))?.files.single; if (file?.bytes == null) { _message('Could not read that file. Try a PDF or image.'); return; } try { evidenceUrl = await _repo.uploadEvidence(bytes: file!.bytes!, name: file.name); refresh(() {}); } catch (error) { _message(error.toString()); } }, icon: const Icon(Icons.attach_file), label: Text(evidenceUrl == null ? 'Attach evidence (optional)' : 'Evidence attached')),
    ]))), actions: [TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, true), child: Text(_admin ? 'Award credits' : 'Submit for approval'))])));
    if (ok != true) return;
    final amount = int.tryParse(points.text.trim());
    if (studentId == null || categoryId == null || title.text.trim().isEmpty || reason.text.trim().isEmpty || amount == null || amount < 1) { _message('Enter a student, title, reason and positive credit amount.'); return; }
    try {
      if (_admin) { await _repo.award({'studentProfileIds': [studentId], 'title': title.text.trim(), 'categoryId': categoryId, 'description': description.text.trim(), 'reason': reason.text.trim(), 'points': amount, if (evidenceUrl != null) 'evidenceUrl': evidenceUrl}); }
      else { await _repo.request({'studentProfileId': studentId, 'title': title.text.trim(), 'categoryId': categoryId, 'description': description.text.trim(), 'reason': reason.text.trim(), 'proposedPoints': amount, if (evidenceUrl != null) 'evidenceUrl': evidenceUrl}); }
      _message(_admin ? 'Credits awarded and recorded.' : 'Achievement request sent to the administrator.');
      await _load();
    } catch (error) { _message(error.toString()); }
  }

  Future<void> _approve(Map<String, dynamic> row) async { final ctl = TextEditingController(text: _text(row['proposedPoints'], '10')); final value = await showDialog<int>(context: context, builder: (ctx) => AlertDialog(title: const Text('Approve achievement'), content: TextField(controller: ctl, keyboardType: TextInputType.number, decoration: _decoration('Approved credits')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, int.tryParse(ctl.text)), child: const Text('Approve'))])); if (value == null || value < 1) return; try { await _repo.approve(_text(row['id']), points: value); _message('Request approved and credits awarded.'); await _load(); } catch (error) { _message(error.toString()); } }
  Future<void> _reject(Map<String, dynamic> row) async { final ctl = TextEditingController(); final reason = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(title: const Text('Reject request'), content: TextField(controller: ctl, maxLines: 3, decoration: _decoration('Reason (required)')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Reject'))])); if (reason == null || reason.trim().isEmpty) return; try { await _repo.reject(_text(row['id']), reason.trim()); await _load(); } catch (error) { _message(error.toString()); } }
  Future<void> _revoke(Map<String, dynamic> row) async { final ctl = TextEditingController(); final reason = await showDialog<String>(context: context, builder: (ctx) => AlertDialog(title: const Text('Revoke credit award'), content: TextField(controller: ctl, maxLines: 3, decoration: _decoration('Correction reason (required)')), actions: [TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')), FilledButton(onPressed: () => Navigator.pop(ctx, ctl.text.trim()), child: const Text('Create reversal'))])); if (reason == null || reason.trim().isEmpty) return; try { await _repo.revoke(_text(row['id']), reason.trim()); _message('A reversal was added to the permanent credit history.'); await _load(); } catch (error) { _message(error.toString()); } }
}
