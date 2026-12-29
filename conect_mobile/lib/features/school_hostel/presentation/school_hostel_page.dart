import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';
import '../../auth/presentation/providers/auth_provider.dart';

class SchoolHostelPage extends ConsumerStatefulWidget {
  final String role;
  const SchoolHostelPage({super.key, required this.role});
  @override
  ConsumerState<SchoolHostelPage> createState() => _SchoolHostelPageState();
}

class _SchoolHostelPageState extends ConsumerState<SchoolHostelPage> {
  static const navy = Color(0xFF0F172A);
  final _dio = DioClient.instance.client;
  bool _loading = true, _working = false;
  String? _error;
  Map<String, dynamic> _dashboard = {};
  List<dynamic> _hostels = [],
      _requests = [],
      _notices = [],
      _children = [],
      _applications = [],
      _residents = [],
      _attendance = [];
  String? _childId;
  bool get _admin => widget.role.toUpperCase() == 'ADMIN';
  bool get _family => ['PARENT', 'STUDENT'].contains(widget.role.toUpperCase());

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _dio.get('/school-hostel/dashboard'),
        _dio.get('/school-hostel/hostels'),
        _dio.get('/school-hostel/requests'),
        _dio.get('/school-hostel/notices'),
        _dio.get('/school-hostel/applications'),
        _dio.get('/school-hostel/attendance'),
        if (widget.role.toUpperCase() == 'PARENT')
          _dio.get('/feedback/children'),
      ]);
      final residentsResponse = ['ADMIN', 'TEACHER'].contains(widget.role.toUpperCase())
          ? await _dio.get('/school-hostel/residents')
          : null;
      if (!mounted) return;
      setState(() {
        _dashboard = Map<String, dynamic>.from(results[0].data as Map);
        _hostels = results[1].data as List;
        _requests = results[2].data as List;
        _notices = results[3].data as List;
        _applications = results[4].data as List;
        _attendance = results[5].data as List;
        _residents = residentsResponse?.data as List? ?? [];
        if (widget.role.toUpperCase() == 'PARENT')
          _children = results[6].data as List;
        if (_childId == null && _children.isNotEmpty)
          _childId = _children.first['studentId']?.toString();
      });
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _returnToSignIn();
      } else if (mounted) {
        setState(() => _error = DioClient.handleError(e).toString());
      }
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _submit(String path, Map<String, dynamic> data) async {
    setState(() => _working = true);
    try {
      await _dio.post('/school-hostel/$path', data: data);
      await _load();
      if (mounted) _message('Saved successfully.');
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _returnToSignIn();
      } else if (mounted) {
        _message(DioClient.handleError(e).toString(), error: true);
      }
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  void _message(String value, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(value),
          backgroundColor: error ? Colors.red.shade700 : navy));

  Future<void> _returnToSignIn() async {
    await ref.read(authProvider.notifier).logout();
    if (!mounted) return;
    final hostelPath = Uri(
      path: '/hostel',
      queryParameters: {'role': widget.role},
    ).toString();
    context.go(Uri(path: '/login', queryParameters: {'redirect': hostelPath})
        .toString());
  }

  Future<void> _textDialog(String title, List<(String, String)> fields,
      String endpoint, String type) async {
    final ctrls = fields.map((_) => TextEditingController()).toList();
    final values = await showDialog<List<String>>(
        context: context,
        builder: (context) => AlertDialog(
              title: Text(title),
              content: SingleChildScrollView(
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                if (type == 'application' && _children.length > 1)
                  DropdownButtonFormField<String>(
                      value: _childId,
                      decoration:
                          const InputDecoration(labelText: 'Select child'),
                      items: _children
                          .map((c) => DropdownMenuItem<String>(
                              value: c['studentId']?.toString(),
                              child: Text(c['name']?.toString() ?? 'Student')))
                          .toList(),
                      onChanged: (v) => _childId = v),
                ...List.generate(
                    fields.length,
                    (i) => Padding(
                        padding: const EdgeInsets.only(top: 10),
                        child: TextField(
                            controller: ctrls[i],
                            maxLines: fields[i].$2 == 'Details' ||
                                    fields[i].$2 == 'Message'
                                ? 4
                                : 1,
                            decoration: InputDecoration(
                                labelText: fields[i].$2,
                                border: const OutlineInputBorder())))),
              ])),
              actions: [
                TextButton(
                    onPressed: () => Navigator.pop(context),
                    child: const Text('Cancel')),
                FilledButton(
                    onPressed: () => Navigator.pop(
                        context, ctrls.map((c) => c.text.trim()).toList()),
                    child: const Text('Submit'))
              ],
            ));
    if (values == null) return;
    if (type == 'application')
      await _submit(endpoint, {
        'reason': values.first,
        if (_childId != null) 'studentId': _childId
      });
    else if (type == 'request')
      await _submit(endpoint, {
        'type': values[0],
        'details': values[1],
        if (_childId != null) 'studentId': _childId
      });
    else if (type == 'hostel')
      await _submit(endpoint,
          {'name': values[0], 'campus': values.length > 1 ? values[1] : ''});
    else if (type == 'block')
      await _submit(endpoint, {'name': values[0]});
    else if (type == 'room')
      await _submit(endpoint, {
        'number': values[0],
        'capacity': int.tryParse(values[1]) ?? 1,
        'floor': int.tryParse(values[2]) ?? 0
      });
    else
      await _submit(endpoint, {'title': values[0], 'body': values[1]});
    for (final c in ctrls) {
      c.dispose();
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF3F6FA),
        appBar: AppBar(
            leading: Builder(builder: (context) => IconButton(
                tooltip: 'Open hostel menu',
                icon: const Icon(Icons.menu, color: Colors.white),
                onPressed: () => Scaffold.of(context).openDrawer())),
            backgroundColor: navy,
            foregroundColor: Colors.white,
            title: const Text('Hostel Management',
                style: TextStyle(fontWeight: FontWeight.w700)),
            actions: [
              const NotificationBell(
                  iconColor: Colors.white, buttonColor: Colors.transparent),
              IconButton(
                  onPressed: _load,
                  tooltip: 'Refresh',
                  icon: const Icon(Icons.refresh))
            ]),
        drawer: const AppDrawer(),
        body: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? _errorView()
                : RefreshIndicator(
                    onRefresh: _load,
                    child:
                        ListView(padding: const EdgeInsets.all(16), children: [
                      _intro(),
                      const SizedBox(height: 16),
                      _stats(),
                      const SizedBox(height: 16),
                      if (_family) ...[
                        _section('Your hostel', _allocation()),
                        const SizedBox(height: 14),
                        _section('Today’s hostel attendance', _familyAttendance()),
                        const SizedBox(height: 14),
                        _section('Your applications', _applicationList()),
                        const SizedBox(height: 14)
                      ],
                      _section(_admin ? 'Hostel setup' : 'Available hostels',
                          _hostelList()),
                      const SizedBox(height: 14),
                      if (!_family) ...[
                        _section('Hostel residents', _residentList()),
                        const SizedBox(height: 14),
                      ],
                      if (_family) _section('Your requests', _requestList()),
                      if (_admin) ...[
                        _section('Applications', _applicationList()),
                        const SizedBox(height: 14)
                      ],
                      if (!_family) _section('Permission approvals', _requestList()),
                      const SizedBox(height: 14),
                      _section('Notices', _noticeList()),
                      const SizedBox(height: 24),
                    ])),
        floatingActionButton: _actions(),
      );

  Widget _errorView() => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_outlined,
                size: 42, color: Colors.blueGrey),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Retry'))
          ])));
  Widget _intro() => Container(
      padding: const EdgeInsets.all(18),
      decoration:
          BoxDecoration(color: navy, borderRadius: BorderRadius.circular(20)),
      child: Row(children: [
        const CircleAvatar(
            backgroundColor: Color(0xFF25314B),
            child: Icon(Icons.apartment_rounded, color: Colors.white)),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(_admin ? 'Hostel overview' : 'Hostel services',
              style: const TextStyle(
                  color: Colors.white,
                  fontSize: 18,
                  fontWeight: FontWeight.bold)),
          const SizedBox(height: 4),
          Text(
              _admin
                  ? 'Manage accommodation and student wellbeing'
                  : 'Accommodation, attendance and student support',
              style: const TextStyle(color: Color(0xFFCBD5E1)))
        ]))
      ]));
  Widget _stats() => GridView.count(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          crossAxisCount: 2,
          mainAxisSpacing: 10,
          crossAxisSpacing: 10,
          childAspectRatio: 1.9,
          children: [
            _stat('Hostels', '${_dashboard['hostels'] ?? 0}', Icons.apartment,
                Colors.blue),
            _stat(
                _admin ? 'Applications' : 'Pending applications',
                '${_dashboard['pendingApplications'] ?? 0}',
                Icons.assignment_outlined,
                Colors.orange),
            _stat('Open requests', '${_dashboard['pendingRequests'] ?? 0}',
                Icons.support_agent, Colors.purple),
            _stat('Today attendance', '${_dashboard['todayAttendance'] ?? 0}',
                Icons.fact_check_outlined, Colors.green),
          ]);
  Widget _stat(String title, String value, IconData icon, Color color) =>
      Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: const Color(0xFFE5EAF2))),
          child: Row(children: [
            CircleAvatar(
                radius: 17,
                backgroundColor: color.withValues(alpha: .11),
                child: Icon(icon, size: 17, color: color)),
            const SizedBox(width: 9),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                  Text(value,
                      style: const TextStyle(
                          fontSize: 20,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFF172033))),
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style:
                          const TextStyle(fontSize: 11, color: Colors.blueGrey))
                ]))
          ]));
  Widget _section(String title, Widget child) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE4EAF2))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(title,
            style: const TextStyle(
                fontWeight: FontWeight.w700,
                fontSize: 17,
                color: Color(0xFF172033))),
        const SizedBox(height: 12),
        child
      ]));
  Widget _hostelList() => _hostels.isEmpty
      ? _empty('No hostels have been set up yet.')
      : Column(
          children: _hostels.map((raw) {
          final h = Map<String, dynamic>.from(raw as Map);
          final blocks = (h['blocks'] as List?) ?? [];
          int rooms = 0, beds = 0, occupied = 0;
          for (final b in blocks) {
            for (final r in (b['rooms'] as List? ?? [])) {
              rooms++;
              final rs = Map<String, dynamic>.from(r as Map);
              final bb = rs['beds'] as List? ?? [];
              beds += bb.length;
              occupied += bb.where((x) => x['status'] == 'OCCUPIED').length;
            }
          }
          return ExpansionTile(
              tilePadding: EdgeInsets.zero,
              leading: const CircleAvatar(
                  backgroundColor: Color(0xFFEAF1FF),
                  child: Icon(Icons.apartment, color: Color(0xFF2563EB))),
              title: Text(h['name']?.toString() ?? 'Hostel',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(
                  '${h['campus'] ?? 'School campus'} · $rooms rooms · $occupied/$beds beds occupied'),
              children: [
                for (final block in blocks)
                  ExpansionTile(
                    title: Text('Block ${block['name']}'),
                    children: [
                      for (final room in (block['rooms'] as List? ?? []))
                        ListTile(
                            dense: true,
                            title: Text(
                                'Room ${room['number']} · floor ${room['floor']}'),
                            subtitle: Text(
                                '${(room['beds'] as List? ?? []).where((x) => x['status'] == 'AVAILABLE').length} beds available')),
                      if (_admin)
                        TextButton.icon(
                            onPressed: () => _textDialog(
                                'Add room',
                                [
                                  ('number', 'Room number'),
                                  ('capacity', 'Bed count'),
                                  ('floor', 'Floor')
                                ],
                                'blocks/${block['id']}/rooms',
                                'room'),
                            icon: const Icon(Icons.add),
                            label: const Text('Add room')),
                    ],
                  ),
                if (_admin)
                  TextButton.icon(
                      onPressed: () => _wardenDialog(
                          h['id'].toString(), h['wardenId']?.toString()),
                      icon: const Icon(Icons.supervisor_account_outlined),
                      label: Text(h['wardenId'] == null
                          ? 'Assign warden'
                          : 'Change warden')),
                if (_admin)
                  TextButton.icon(
                      onPressed: () => _textDialog(
                          'Add block',
                          [('name', 'Block name')],
                          'hostels/${h['id']}/blocks',
                          'block'),
                      icon: const Icon(Icons.add),
                      label: const Text('Add block')),
              ]);
        }).toList());
  Widget _allocation() {
    final a = _dashboard['allocation'];
    if (a == null)
      return const Text(
          'No active bed allocation. You can submit an accommodation application below.',
          style: TextStyle(color: Colors.blueGrey));
    final bed = a['bed'] as Map?;
    final room = bed?['room'] as Map?;
    final block = room?['block'] as Map?;
    final hostel = block?['hostel'] as Map?;
    return ListTile(
        contentPadding: EdgeInsets.zero,
        leading: const Icon(Icons.bed_outlined, color: Colors.blue),
        title: Text(hostel?['name']?.toString() ?? 'Hostel',
            style: const TextStyle(fontWeight: FontWeight.w600)),
        subtitle: Text(
            'Block ${block?['name'] ?? '—'} · Room ${room?['number'] ?? '—'} · Bed ${bed?['label'] ?? '—'}'));
  }

  Widget _applicationList() => _applications.isEmpty
      ? const Text('No applications yet.',
          style: TextStyle(color: Colors.blueGrey))
      : Column(
          children: _applications.take(12).map((raw) {
          final a = Map<String, dynamic>.from(raw as Map);
          return ListTile(
              contentPadding: EdgeInsets.zero,
              leading:
                  const Icon(Icons.assignment_outlined, color: Colors.blue),
              title: Text('Application ${a['id']}',
                  style: const TextStyle(fontWeight: FontWeight.w600)),
              subtitle: Text(a['reason']?.toString().isNotEmpty == true
                  ? a['reason'].toString()
                  : 'Hostel accommodation'),
              trailing: _status(a['status']?.toString() ?? 'PENDING'));
        }).toList());
  Widget _requestList() => _requests.isEmpty
      ? const Text('No hostel requests yet.',
          style: TextStyle(color: Colors.blueGrey))
      : Column(
          children: _requests.take(30).map((raw) {
            final r = Map<String, dynamic>.from(raw as Map);
            final status = r['status']?.toString() ?? 'PENDING';
            final canDecide = (_admin && status == 'PENDING_ADMIN') ||
                (widget.role.toUpperCase() == 'TEACHER' && ['PENDING_WARDEN', 'PENDING_TEACHER'].contains(status));
            return Container(
              margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(color: const Color(0xFFF7F9FC), borderRadius: BorderRadius.circular(14)),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [Expanded(child: Text('${r['type'] ?? 'Request'}', style: const TextStyle(fontWeight: FontWeight.w700))), _status(_requestStage(status))]),
                if (!_family) Padding(padding: const EdgeInsets.only(top: 3), child: Text('${r['studentName'] ?? 'Student'} · ${r['admissionNo'] ?? 'No admission number'}', style: const TextStyle(color: Colors.blueGrey, fontSize: 12))),
                const SizedBox(height: 6),
                Text(r['details']?.toString() ?? '', maxLines: 3, overflow: TextOverflow.ellipsis),
                if (!_family)
                  Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        _requestInfo(Icons.class_outlined,
                            'Class ${r['className'] ?? '—'}'),
                        _requestInfo(Icons.group_outlined,
                            'Section ${r['section'] ?? '—'}'),
                        _requestInfo(Icons.format_list_numbered_rounded,
                            'Roll ${r['rollNo'] ?? '—'}'),
                      ],
                    ),
                  ),
                if (canDecide) ...[
                  const SizedBox(height: 8),
                  Wrap(spacing: 8, children: [
                    OutlinedButton.icon(onPressed: () => _decide(r['id'].toString(), 'REJECT'), icon: const Icon(Icons.close), label: const Text('Decline')),
                    FilledButton.icon(onPressed: () => _decide(r['id'].toString(), 'APPROVE'), icon: const Icon(Icons.check), label: const Text('Approve')),
                  ]),
                ],
              ]),
            );
          }).toList());

  Widget _requestInfo(IconData icon, String value) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE2E8F0)),
        ),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 13, color: const Color(0xFF64748B)),
          const SizedBox(width: 4),
          Text(value,
              style: const TextStyle(
                  fontSize: 11,
                  color: Color(0xFF475569),
                  fontWeight: FontWeight.w600)),
        ]),
      );

  Widget _familyAttendance() {
    if (_attendance.isEmpty) {
      return const Text('The warden has not recorded attendance today yet.',
          style: TextStyle(color: Colors.blueGrey));
    }
    return Column(
      children: _attendance.map((raw) {
        final row = Map<String, dynamic>.from(raw as Map);
        var childName = 'Hostel attendance';
        if (widget.role.toUpperCase() == 'PARENT') {
          for (final child in _children) {
            if (child is Map && child['studentId'] == row['studentId']) {
              childName = child['name']?.toString() ?? 'Student';
              break;
            }
          }
        }
        return ListTile(
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
            backgroundColor: const Color(0xFFE7F5EC),
            child: Icon(
              row['checkOutAt'] != null
                  ? Icons.done_all_rounded
                  : row['checkInAt'] != null
                      ? Icons.login_rounded
                      : Icons.fact_check_outlined,
              color: const Color(0xFF15803D),
            ),
          ),
          title: Text(childName,
              style: const TextStyle(fontWeight: FontWeight.w700)),
          subtitle: Text(
            'Check-in ${_time(row['checkInAt'])}  ·  Check-out ${_time(row['checkOutAt'])}',
          ),
          trailing: _status(row['status']?.toString() ?? 'PRESENT'),
        );
      }).toList(),
    );
  }

  String _requestStage(String value) => switch (value) {
        'PENDING_WARDEN' => 'Awaiting warden',
        'PENDING_TEACHER' => 'Awaiting teacher',
        'PENDING_ADMIN' => 'Awaiting admin',
        'APPROVED' => 'Approved',
        'REJECTED' => 'Declined',
        _ => value.replaceAll('_', ' '),
      };

  Widget _residentList() => _residents.isEmpty
      ? _empty('No active hostel allocations found.')
      : Column(children: _residents.map((raw) {
          final row = Map<String, dynamic>.from(raw as Map);
          final student = row['student'] as Map? ?? {};
          final bed = row['bed'] as Map? ?? {};
          final room = bed['room'] as Map? ?? {};
          final block = room['block'] as Map? ?? {};
          final hostel = block['hostel'] as Map? ?? {};
          final today = row['todayAttendance'] as Map?;
          final checkedIn = today?['checkInAt'] != null;
          final checkedOut = today?['checkOutAt'] != null;
          final canTakeAttendance = widget.role.toUpperCase() == 'TEACHER';
          return Container(margin: const EdgeInsets.only(bottom: 10), padding: const EdgeInsets.all(12), decoration: BoxDecoration(color: const Color(0xFFF7F9FC), borderRadius: BorderRadius.circular(14)), child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [const CircleAvatar(child: Icon(Icons.person_outline)), const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [Text(student['user']?['name']?.toString() ?? 'Student', style: const TextStyle(fontWeight: FontWeight.w700)), Text('Admission ${student['admissionNo'] ?? '—'} · ${student['classRoom']?['name'] ?? ''} ${student['classRoom']?['section'] ?? ''}', style: const TextStyle(color: Colors.blueGrey, fontSize: 12))]))]),
            const SizedBox(height: 8),
            Text('${hostel['name'] ?? 'Hostel'} · Block ${block['name'] ?? '—'} · Room ${room['number'] ?? '—'} · Bed ${bed['label'] ?? '—'}', style: const TextStyle(fontSize: 12)),
            Text('Joined ${_date(row['startDate'])}', style: const TextStyle(color: Colors.blueGrey, fontSize: 12)),
            const SizedBox(height: 8),
            Wrap(spacing: 8, runSpacing: 4, children: [
              if (canTakeAttendance && !checkedIn) FilledButton.tonalIcon(onPressed: () => _punch(student['id'].toString(), 'CHECK_IN'), icon: const Icon(Icons.login), label: const Text('Check in')),
              if (canTakeAttendance && checkedIn && !checkedOut) FilledButton.tonalIcon(onPressed: () => _punch(student['id'].toString(), 'CHECK_OUT'), icon: const Icon(Icons.logout), label: const Text('Check out')),
              if (checkedIn) Chip(avatar: const Icon(Icons.login, size: 16), label: Text(_time(today?['checkInAt']))),
              if (checkedOut) Chip(avatar: const Icon(Icons.logout, size: 16), label: Text(_time(today?['checkOutAt']))),
            ]),
          ]));
        }).toList());

  String _date(dynamic value) { final d = DateTime.tryParse(value?.toString() ?? ''); return d == null ? '—' : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}'; }
  String _time(dynamic value) { final d = DateTime.tryParse(value?.toString() ?? '')?.toLocal(); return d == null ? '—' : '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}'; }
  Future<void> _punch(String studentId, String action) async { await _submit('attendance', {'studentId': studentId, 'action': action}); }
  Future<void> _decide(String id, String decision) async {
    try { setState(() => _working = true); await _dio.patch('/school-hostel/requests/$id/decision', data: {'decision': decision}); await _load(); }
    on DioException catch (e) { if (e.response?.statusCode == 401) { await _returnToSignIn(); } else if (mounted) _message(DioClient.handleError(e).toString(), error: true); }
    finally { if (mounted) setState(() => _working = false); }
  }
  Widget _noticeList() => _notices.isEmpty
      ? const Text('No notices have been posted.',
          style: TextStyle(color: Colors.blueGrey))
      : Column(
          children: _notices
              .map((n) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading:
                      const Icon(Icons.campaign_outlined, color: Colors.blue),
                  title: Text(n['title']?.toString() ?? '',
                      style: const TextStyle(fontWeight: FontWeight.w600)),
                  subtitle: Text(n['body']?.toString() ?? '',
                      maxLines: 2, overflow: TextOverflow.ellipsis)))
              .toList());
  Widget _status(String s) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
          color: s.startsWith('PENDING') || s.startsWith('Awaiting')
              ? const Color(0xFFFFF3D6)
              : s == 'REJECTED' || s == 'Declined'
                  ? const Color(0xFFFEE2E2)
                  : const Color(0xFFE5F5EB),
          borderRadius: BorderRadius.circular(20)),
      child: Text(s.replaceAll('_', ' '),
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.bold,
              color: s == 'REJECTED' || s == 'Declined'
                  ? const Color(0xFFB91C1C)
                  : s.startsWith('PENDING') || s.startsWith('Awaiting')
                      ? const Color(0xFF9A6700)
                      : const Color(0xFF166534))));
  Widget _empty(String text) =>
      Text(text, style: const TextStyle(color: Colors.blueGrey));

  Widget? _actions() {
    if (_working)
      return const FloatingActionButton(
          onPressed: null,
          child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2)));
    return FloatingActionButton.extended(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        onPressed: () => showModalBottomSheet<void>(
            context: context,
            builder: (context) => SafeArea(
                    child: Wrap(children: [
                  if (_admin)
                    ListTile(
                        leading: const Icon(Icons.add_home_work_outlined),
                        title: const Text('Add hostel'),
                        onTap: () {
                          Navigator.pop(context);
                          _textDialog(
                              'Create hostel',
                              [
                                ('name', 'Hostel name'),
                                ('campus', 'Campus / location')
                              ],
                              'hostels',
                              'hostel');
                        }),
                  if (_admin)
                    ListTile(
                        leading: const Icon(Icons.campaign_outlined),
                        title: const Text('Publish notice'),
                        onTap: () {
                          Navigator.pop(context);
                          _textDialog(
                              'Publish hostel notice',
                              [('title', 'Title'), ('body', 'Message')],
                              'notices',
                              'notice');
                        }),
                  if (_admin)
                    ListTile(
                        leading: const Icon(Icons.bed_outlined),
                        title: const Text('Allocate a bed'),
                        onTap: () {
                          Navigator.pop(context);
                          _allocateDialog();
                        }),
                  if (widget.role.toUpperCase() == 'TEACHER')
                    ListTile(
                        leading: const Icon(Icons.fact_check_outlined),
                        title: const Text('Mark resident attendance'),
                        onTap: () {
                          Navigator.pop(context);
                          _attendanceDialog();
                        }),
                  if (_family)
                    ListTile(
                        leading: const Icon(Icons.assignment_outlined),
                        title: const Text('Apply for hostel'),
                        onTap: () {
                          Navigator.pop(context);
                          _textDialog(
                              'Hostel application',
                              [('reason', 'Reason for application')],
                              'applications',
                              'application');
                        }),
                  if (_family)
                    ListTile(
                        leading: const Icon(Icons.flight_takeoff_outlined),
                        title: const Text('Request leave or outpass'),
                        onTap: () {
                          Navigator.pop(context);
                          _permissionDialog();
                        }),
                  if (_family)
                    ListTile(
                        leading: const Icon(Icons.support_agent_outlined),
                        title: const Text('Other hostel request'),
                        onTap: () {
                          Navigator.pop(context);
                          _requestDialog();
                        }),
                ]))),
        icon: const Icon(Icons.add),
        label: const Text('New request'));
  }

  Future<void> _allocateDialog() async {
    try {
      final responses = await Future.wait([
        _dio.get('/school-hostel/students'),
        _dio.get('/school-hostel/beds/available')
      ]);
      final students = responses[0].data as List;
      final beds = responses[1].data as List;
      if (!mounted) return;
      if (students.isEmpty || beds.isEmpty) {
        _message(
            'Add a hostel, block, room and beds first, and confirm students are enrolled.',
            error: true);
        return;
      }
      String? studentId = students.first['id']?.toString();
      String? bedId = beds.first['id']?.toString();
      final submitted = await showDialog<bool>(
          context: context,
          builder: (context) => StatefulBuilder(
              builder: (context, update) => AlertDialog(
                      title: const Text('Allocate hostel bed'),
                      content:
                          Column(mainAxisSize: MainAxisSize.min, children: [
                        DropdownButtonFormField<String>(
                            initialValue: studentId,
                            isExpanded: true,
                            decoration:
                                const InputDecoration(labelText: 'Student'),
                            items: students
                                .map((s) => DropdownMenuItem<String>(
                                    value: s['id'].toString(),
                                    child: Text(
                                        '${s['user']?['name'] ?? 'Student'} · ${s['admissionNo'] ?? ''}',
                                        overflow: TextOverflow.ellipsis)))
                                .toList(),
                            onChanged: (v) => update(() => studentId = v)),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                            initialValue: bedId,
                            isExpanded: true,
                            decoration: const InputDecoration(
                                labelText: 'Available bed'),
                            items: beds.map((b) {
                              final room = b['room'];
                              final block = room['block'];
                              return DropdownMenuItem<String>(
                                  value: b['id'].toString(),
                                  child: Text(
                                      '${block['hostel']['name']} · ${block['name']} · Room ${room['number']} · Bed ${b['label']}',
                                      overflow: TextOverflow.ellipsis));
                            }).toList(),
                            onChanged: (v) => update(() => bedId = v)),
                      ]),
                      actions: [
                        TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('Cancel')),
                        FilledButton(
                            onPressed: () => Navigator.pop(context, true),
                            child: const Text('Allocate'))
                      ])));
      if (submitted == true && studentId != null && bedId != null) {
        await _submit('allocations', {'studentId': studentId, 'bedId': bedId});
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _returnToSignIn();
      } else if (mounted) {
        _message(DioClient.handleError(e).toString(), error: true);
      }
    }
  }

  Future<void> _wardenDialog(String hostelId, String? currentId) async {
    try {
      final response = await _dio.get('/school-hostel/wardens');
      final wardens = response.data as List;
      if (!mounted) return;
      String? selected = currentId;
      final result = await showDialog<String?>(
          context: context,
          builder: (context) => StatefulBuilder(
              builder: (context, update) => AlertDialog(
                    title: const Text('Assign hostel warden'),
                    content: DropdownButtonFormField<String?>(
                        initialValue:
                            wardens.any((w) => w['userId'] == selected)
                                ? selected
                                : null,
                        decoration: const InputDecoration(labelText: 'Teacher'),
                        items: [
                          const DropdownMenuItem<String?>(
                              value: null, child: Text('Unassigned')),
                          ...wardens.map((w) => DropdownMenuItem<String?>(
                              value: w['userId'].toString(),
                              child: Text(
                                  w['user']?['name']?.toString() ?? 'Teacher')))
                        ],
                        onChanged: (v) => update(() => selected = v)),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () =>
                              Navigator.pop(context, selected ?? ''),
                          child: const Text('Save'))
                    ],
                  )));
      if (result != null) {
        await _dio.patch('/school-hostel/hostels/$hostelId/warden',
            data: {'wardenId': result.isEmpty ? null : result});
        await _load();
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _returnToSignIn();
      } else if (mounted) {
        _message(DioClient.handleError(e).toString(), error: true);
      }
    }
  }

  Future<void> _attendanceDialog() async {
    try {
      final response = await _dio.get('/school-hostel/students');
      final students = response.data as List;
      if (!mounted) return;
      if (students.isEmpty) {
        _message('No active residents are assigned to your hostel.',
            error: true);
        return;
      }
      String? studentId = students.first['id']?.toString();
      String status = 'PRESENT';
      final result = await showDialog<bool>(
          context: context,
          builder: (context) => StatefulBuilder(
              builder: (context, update) => AlertDialog(
                    title: const Text('Mark hostel attendance'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                          initialValue: studentId,
                          isExpanded: true,
                          decoration:
                              const InputDecoration(labelText: 'Resident'),
                          items: students
                              .map((s) => DropdownMenuItem<String>(
                                  value: s['id'].toString(),
                                  child: Text(s['user']?['name']?.toString() ??
                                      'Student')))
                              .toList(),
                          onChanged: (v) => update(() => studentId = v)),
                      const SizedBox(height: 12),
                      DropdownButtonFormField<String>(
                          initialValue: status,
                          decoration:
                              const InputDecoration(labelText: 'Status'),
                          items: const [
                            DropdownMenuItem(
                                value: 'PRESENT', child: Text('Present')),
                            DropdownMenuItem(
                                value: 'ABSENT', child: Text('Absent')),
                            DropdownMenuItem(
                                value: 'ON_LEAVE', child: Text('On leave'))
                          ],
                          onChanged: (v) => update(() => status = v ?? status)),
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Save attendance'))
                    ],
                  )));
      if (result == true && studentId != null) {
        await _submit('attendance', {'studentId': studentId, 'status': status});
      }
    } on DioException catch (e) {
      if (e.response?.statusCode == 401) {
        await _returnToSignIn();
      } else if (mounted) {
        _message(DioClient.handleError(e).toString(), error: true);
      }
    }
  }

  Future<void> _requestDialog() async {
    String type = 'COMPLAINT';
    final details = TextEditingController();
    final result = await showDialog<(String, String)>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, setLocal) => AlertDialog(
                    title: const Text('Hostel request'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                          value: type,
                          decoration:
                              const InputDecoration(labelText: 'Request type'),
                          items: const [
                            DropdownMenuItem(
                                value: 'COMPLAINT', child: Text('Complaint')),
                            DropdownMenuItem(
                                value: 'FOOD_FEEDBACK',
                                child: Text('Mess feedback')),
                            DropdownMenuItem(
                                value: 'VISITOR',
                                child: Text('Visitor request'))
                          ],
                          onChanged: (v) => setLocal(() => type = v ?? type)),
                      const SizedBox(height: 12),
                      TextField(
                          controller: details,
                          maxLines: 4,
                          decoration: const InputDecoration(
                              labelText: 'Details',
                              border: OutlineInputBorder()))
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(
                              context, (type, details.text.trim())),
                          child: const Text('Submit'))
                    ])));
    if (result != null && result.$2.isNotEmpty)
      await _submit('requests', {
        'type': result.$1,
        'details': result.$2,
        if (_childId != null) 'studentId': _childId
      });
    details.dispose();
  }

  Future<void> _permissionDialog() async {
    if (widget.role.toUpperCase() == 'PARENT' && _children.isEmpty) {
      _message('No linked student account was found.', error: true);
      return;
    }
    String type = 'LEAVE';
    String? studentId = _childId;
    final reason = TextEditingController();
    var departure = DateTime.now().add(const Duration(hours: 1));
    var returnAt = DateTime.now().add(const Duration(days: 1));
    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setLocal) => AlertDialog(
          title: const Text('Request leave or outpass'),
          content: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if (widget.role.toUpperCase() == 'PARENT' && _children.length > 1)
                DropdownButtonFormField<String>(
                  value: studentId,
                  isExpanded: true,
                  decoration: const InputDecoration(labelText: 'Select child'),
                  items: _children
                      .map((child) => DropdownMenuItem<String>(
                            value: child['studentId']?.toString(),
                            child: Text(child['name']?.toString() ?? 'Student'),
                          ))
                      .toList(),
                  onChanged: (value) => setLocal(() => studentId = value),
                ),
              DropdownButtonFormField<String>(
                value: type,
                decoration: const InputDecoration(labelText: 'Request type'),
                items: const [
                  DropdownMenuItem(value: 'LEAVE', child: Text('Leave')),
                  DropdownMenuItem(value: 'OUTPASS', child: Text('Outpass')),
                ],
                onChanged: (value) => setLocal(() => type = value ?? type),
              ),
              const SizedBox(height: 12),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await _pickDateTime(departure);
                  if (picked != null) setLocal(() => departure = picked);
                },
                icon: const Icon(Icons.logout_rounded),
                label: Text('Leaving: ${_dateTime(departure)}'),
              ),
              OutlinedButton.icon(
                onPressed: () async {
                  final picked = await _pickDateTime(returnAt);
                  if (picked != null) setLocal(() => returnAt = picked);
                },
                icon: const Icon(Icons.login_rounded),
                label: Text('Expected return: ${_dateTime(returnAt)}'),
              ),
              const SizedBox(height: 8),
              TextField(
                controller: reason,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Destination and reason',
                  hintText: 'Where are you going, and why?',
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 8),
              const Text(
                'Your request goes to the warden, class teacher, then school admin.',
                style: TextStyle(color: Colors.blueGrey, fontSize: 12),
              ),
            ]),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(dialogContext, false),
              child: const Text('Cancel'),
            ),
            FilledButton.icon(
              onPressed: () => Navigator.pop(dialogContext, true),
              icon: const Icon(Icons.send_rounded),
              label: const Text('Send for approval'),
            ),
          ],
        ),
      ),
    );
    final details = reason.text.trim();
    reason.dispose();
    if (result != true) return;
    if (details.isEmpty) {
      _message('Add your destination and reason before sending.', error: true);
      return;
    }
    if (!returnAt.isAfter(departure)) {
      _message('Expected return must be after departure.', error: true);
      return;
    }
    await _submit('requests', {
      'type': type,
      'details': 'Leaving: ${_dateTime(departure)}\n'
          'Expected return: ${_dateTime(returnAt)}\n'
          'Destination and reason: $details',
      if (studentId != null) 'studentId': studentId,
    });
  }

  Future<DateTime?> _pickDateTime(DateTime initial) async {
    final date = await showDatePicker(
      context: context,
      initialDate: initial.isBefore(DateTime.now()) ? DateTime.now() : initial,
      firstDate: DateTime.now().subtract(const Duration(days: 1)),
      lastDate: DateTime.now().add(const Duration(days: 365)),
    );
    if (date == null || !mounted) return null;
    final time = await showTimePicker(
      context: context,
      initialTime: TimeOfDay.fromDateTime(initial),
    );
    if (time == null) return null;
    return DateTime(date.year, date.month, date.day, time.hour, time.minute);
  }

  String _dateTime(DateTime value) => '${_date(value)} · ${_time(value)}';
}
