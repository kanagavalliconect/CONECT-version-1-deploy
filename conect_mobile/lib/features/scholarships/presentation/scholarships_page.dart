import 'dart:async';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../../core/network/dio_client.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';

class ScholarshipsPage extends ConsumerStatefulWidget {
  const ScholarshipsPage({super.key, required this.role});
  final String role;
  @override
  ConsumerState<ScholarshipsPage> createState() => _ScholarshipsPageState();
}

class _ScholarshipsPageState extends ConsumerState<ScholarshipsPage> {
  static const navy = Color(0xFF0F172A),
      page = Color(0xFFF5F7FB),
      ink = Color(0xFF172033),
      muted = Color(0xFF64748B),
      line = Color(0xFFE2E8F0),
      green = Color(0xFF16A34A),
      amber = Color(0xFFF59E0B),
      red = Color(0xFFDC2626);
  final _dio = DioClient.instance.client;
  bool _loading = true, _busy = false;
  Timer? _searchTimer;
  String? _error;
  String _tab = 'Opportunities', _search = '', _status = 'ALL';
  List<dynamic> _scholarships = [],
      _applications = [],
      _children = [],
      _students = [],
      _classes = [];
  Map<String, dynamic> _stats = {};
  String? _selectedChild;
  bool get _admin => widget.role.toUpperCase() == 'ADMIN';
  bool get _teacher => widget.role.toUpperCase() == 'TEACHER';
  bool get _parent => widget.role.toUpperCase() == 'PARENT';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchTimer?.cancel();
    super.dispose();
  }

  Future<void> _load({bool showLoading = true}) async {
    if (mounted)
      setState(() {
        if (showLoading) _loading = true;
        _error = null;
      });
    try {
      final results = await Future.wait([
        _dio.get('/scholarships/dashboard'),
        _dio.get('/scholarships',
            queryParameters: {if (_search.isNotEmpty) 'search': _search}),
        _dio.get('/scholarships/applications', queryParameters: {
          if (_status != 'ALL' && _tab == 'Applications') 'status': _status,
          if (_search.isNotEmpty) 'search': _search
        }),
        if (_admin) _dio.get('/scholarships/classes'),
        if (_teacher) _dio.get('/scholarships/students'),
        if (_parent) _dio.get('/scholarships/children'),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = Map<String, dynamic>.from(results[0].data as Map);
        _scholarships = (results[1].data as List?) ?? [];
        _applications = (results[2].data as List?) ?? [];
        var next = 3;
        if (_admin) _classes = (results[next++].data as List?) ?? [];
        if (_teacher) _students = (results[next++].data as List?) ?? [];
        if (_parent) {
          _children = (results[next].data as List?) ?? [];
          if (_selectedChild == null && _children.isNotEmpty)
            _selectedChild =
                _children.first['studentProfile']?['id']?.toString();
        }
        _loading = false;
      });
    } on DioException catch (e) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = DioClient.handleError(e).toString();
        });
    } catch (e) {
      if (mounted)
        setState(() {
          _loading = false;
          _error = '$e';
        });
    }
  }

  Future<void> _run(Future<dynamic> Function() action, String success) async {
    if (_busy) return;
    setState(() => _busy = true);
    try {
      await action();
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text(success)));
        await _load();
      }
    } on DioException catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(DioClient.handleError(e).toString())));
    } catch (e) {
      if (mounted)
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final width = MediaQuery.sizeOf(context).width;
    return Scaffold(
      backgroundColor: page,
      drawer: const AppDrawer(),
      appBar: AppBar(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          elevation: 0,
          titleSpacing: 0,
          title: const Text('Scholarships',
              style: TextStyle(fontWeight: FontWeight.w800)),
          actions: [const NotificationBell(), const SizedBox(width: 8)]),
      body: SafeArea(
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? _errorView()
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                          padding: EdgeInsets.fromLTRB(width < 420 ? 14 : 24,
                              20, width < 420 ? 14 : 24, 32),
                          children: [
                            Text(
                                _admin
                                    ? 'Scholarship Management'
                                    : _teacher
                                        ? 'Scholarship Support'
                                        : _parent
                                            ? 'Your Child’s Scholarships'
                                            : 'My Scholarships',
                                style: const TextStyle(
                                    fontSize: 25,
                                    fontWeight: FontWeight.w800,
                                    color: ink)),
                            const SizedBox(height: 5),
                            Text(
                                _admin
                                    ? 'Manage opportunities, applications and awards for your school.'
                                    : 'Explore opportunities, track applications and keep deadlines in view.',
                                style: const TextStyle(color: muted)),
                            const SizedBox(height: 18),
                            _statsRow(width),
                            if (_parent && _children.isNotEmpty) ...[
                              const SizedBox(height: 15),
                              _childPicker()
                            ],
                            const SizedBox(height: 18),
                            _tabs(width),
                            const SizedBox(height: 14),
                            _searchBar(),
                            if (_tab == 'Applications' &&
                                (_admin || _teacher)) ...[
                              const SizedBox(height: 10),
                              _statusPicker()
                            ],
                            const SizedBox(height: 14),
                            if (_tab == 'Opportunities') ...[
                              _admin
                                  ? _createButton(width)
                                  : const SizedBox.shrink(),
                              ..._scholarships.map((x) => _scholarshipCard(
                                  Map<String, dynamic>.from(x as Map)))
                            ],
                            if (_tab == 'Applications')
                              ..._applications.map((x) => _applicationCard(
                                  Map<String, dynamic>.from(x as Map))),
                            if (_tab == 'Reports') _reportView(),
                            if ((_tab == 'Opportunities' &&
                                    _scholarships.isEmpty) ||
                                (_tab == 'Applications' &&
                                    _applications.isEmpty))
                              _emptyState(),
                          ]))),
    );
  }

  Widget _errorView() => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_outlined, size: 44, color: muted),
            const SizedBox(height: 12),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Try again'))
          ])));
  Widget _statsRow(double width) {
    final items = _admin
        ? [
            (
              'Scholarships',
              _stats['total'] ?? 0,
              Icons.card_giftcard_rounded,
              const Color(0xFF2563EB)
            ),
            (
              'Applications',
              _stats['applications'] ?? 0,
              Icons.description_outlined,
              const Color(0xFF7C3AED)
            ),
            (
              'Pending',
              _stats['pending'] ?? 0,
              Icons.hourglass_top_rounded,
              amber
            ),
            (
              'Awarded',
              _stats['beneficiaries'] ?? 0,
              Icons.emoji_events_outlined,
              green
            )
          ]
        : [
            (
              'Available',
              _stats['active'] ?? 0,
              Icons.card_giftcard_rounded,
              const Color(0xFF2563EB)
            ),
            (
              'Applications',
              _stats['applications'] ?? 0,
              Icons.description_outlined,
              const Color(0xFF7C3AED)
            ),
            (
              'In review',
              _stats['pending'] ?? 0,
              Icons.hourglass_top_rounded,
              amber
            ),
            (
              'Approved',
              _stats['approved'] ?? 0,
              Icons.verified_outlined,
              green
            )
          ];
    final cols = width >= 900
        ? 4
        : width >= 560
            ? 2
            : 2;
    return GridView.builder(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        itemCount: items.length,
        gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: cols,
            crossAxisSpacing: 10,
            mainAxisSpacing: 10,
            mainAxisExtent: 92),
        itemBuilder: (_, i) {
          final x = items[i];
          return Container(
              padding: const EdgeInsets.all(13),
              decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border.all(color: line),
                  borderRadius: BorderRadius.circular(16)),
              child: Row(children: [
                Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                        color: x.$4.withValues(alpha: .1),
                        borderRadius: BorderRadius.circular(12)),
                    child: Icon(x.$3, color: x.$4, size: 20)),
                const SizedBox(width: 10),
                Expanded(
                    child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('${x.$2}',
                          style: const TextStyle(
                              fontSize: 21,
                              fontWeight: FontWeight.w800,
                              color: ink)),
                      Text(x.$1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 11,
                              color: muted,
                              fontWeight: FontWeight.w600))
                    ]))
              ]));
        });
  }

  Widget _tabs(double width) {
    final tabs = _admin
        ? ['Opportunities', 'Applications', 'Reports']
        : ['Opportunities', 'Applications'];
    return Container(
        padding: const EdgeInsets.all(4),
        decoration: BoxDecoration(
            color: Colors.white,
            border: Border.all(color: line),
            borderRadius: BorderRadius.circular(14)),
        child: Row(
            children: tabs
                .map((tab) => Expanded(
                    child: InkWell(
                        borderRadius: BorderRadius.circular(11),
                        onTap: () => setState(() => _tab = tab),
                        child: AnimatedContainer(
                            duration: const Duration(milliseconds: 170),
                            padding: EdgeInsets.symmetric(
                                vertical: width < 360 ? 9 : 11),
                            decoration: BoxDecoration(
                                color: _tab == tab ? navy : Colors.transparent,
                                borderRadius: BorderRadius.circular(11)),
                            child: Text(tab,
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                    color: _tab == tab ? Colors.white : muted,
                                    fontWeight: FontWeight.w700,
                                    fontSize: width < 360 ? 11 : 13))))))
                .toList()));
  }

  Widget _searchBar() => TextField(
      onChanged: (v) {
        _search = v;
        _searchTimer?.cancel();
        _searchTimer = Timer(
            const Duration(milliseconds: 350), () => _load(showLoading: false));
      },
      decoration: InputDecoration(
          hintText: 'Search scholarships or applications',
          prefixIcon: const Icon(Icons.search_rounded, color: muted),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 13),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: line)),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(13),
              borderSide: const BorderSide(color: line))));
  Widget _statusPicker() => Align(
      alignment: Alignment.centerLeft,
      child: DropdownButton<String>(
          value: _status,
          onChanged: (v) {
            setState(() => _status = v ?? 'ALL');
            _load();
          },
          items: [
            'ALL',
            'SUBMITTED',
            'UNDER_REVIEW',
            'DOCUMENTS_REQUIRED',
            'ELIGIBLE',
            'APPROVED',
            'REJECTED',
            'DISBURSED'
          ]
              .map((s) => DropdownMenuItem<String>(
                  value: s,
                  child: Text(
                      s == 'ALL' ? 'All statuses' : s.replaceAll('_', ' '))))
              .toList()));
  Widget _childPicker() => DropdownButtonFormField<String>(
      value: _selectedChild,
      decoration: _input('Child'),
      items: _children.map((x) {
        final profile = x['studentProfile'];
        final classroom = profile?['classRoom'];
        return DropdownMenuItem<String>(
            value: profile?['id']?.toString(),
            child: Text(
                '${x['name']}${classroom == null ? '' : ' · ${classroom['name']} ${classroom['section']}'}',
                overflow: TextOverflow.ellipsis));
      }).toList(),
      onChanged: (v) => setState(() => _selectedChild = v));
  Widget _createButton(double width) => Align(
      alignment: Alignment.centerRight,
      child: Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: FilledButton.icon(
              onPressed: _busy ? null : _editScholarship,
              icon: const Icon(Icons.add_rounded),
              label: const Text('Create scholarship'),
              style: FilledButton.styleFrom(
                  backgroundColor: navy,
                  padding: EdgeInsets.symmetric(
                      horizontal: width < 380 ? 12 : 18, vertical: 14),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12))))));
  Widget _scholarshipCard(Map<String, dynamic> row) {
    final deadline = DateTime.tryParse('${row['deadline']}');
    final open = row['isActive'] == true &&
        deadline != null &&
        deadline.isAfter(DateTime.now());
    final amount = row['isFullScholarship'] == true
        ? 'Full scholarship'
        : '₹${_money(row['amount'])}';
    return Card(
        margin: const EdgeInsets.only(bottom: 12),
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(17),
            side: const BorderSide(color: line)),
        child: Padding(
            padding: const EdgeInsets.all(16),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Container(
                    width: 43,
                    height: 43,
                    decoration: BoxDecoration(
                        color: const Color(0xFFEFF6FF),
                        borderRadius: BorderRadius.circular(13)),
                    child: const Icon(Icons.school_rounded,
                        color: Color(0xFF2563EB))),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Text('${row['name']}',
                          style: const TextStyle(
                              color: ink,
                              fontWeight: FontWeight.w800,
                              fontSize: 16)),
                      const SizedBox(height: 3),
                      Text('${row['category']} · ${row['academicYear']}',
                          style: const TextStyle(color: muted, fontSize: 12))
                    ])),
                _badge(open ? 'OPEN' : 'CLOSED', open ? green : muted)
              ]),
              const SizedBox(height: 12),
              Text('${row['description']}',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: muted, height: 1.4)),
              const SizedBox(height: 12),
              Wrap(spacing: 14, runSpacing: 8, children: [
                Text(amount,
                    style: const TextStyle(
                        color: ink, fontWeight: FontWeight.w800)),
                if (deadline != null)
                  Text('Deadline ${_date(deadline)}',
                      style: const TextStyle(color: muted, fontSize: 12)),
                Text('${row['_count']?['applications'] ?? 0} applications',
                    style: const TextStyle(color: muted, fontSize: 12))
              ]),
              const SizedBox(height: 14),
              Wrap(spacing: 8, runSpacing: 8, children: [
                if (_admin)
                  OutlinedButton.icon(
                      onPressed: () => _editScholarship(row),
                      icon: const Icon(Icons.edit_outlined, size: 17),
                      label: const Text('Edit')),
                if (_admin)
                  OutlinedButton.icon(
                      onPressed: () => _run(
                          () => _dio.patch('/scholarships/${row['id']}', data: {
                                ...row,
                                'isActive': !(row['isActive'] == true)
                              }),
                          'Scholarship updated'),
                      icon: const Icon(Icons.toggle_on_outlined, size: 18),
                      label: Text(
                          row['isActive'] == true ? 'Deactivate' : 'Activate')),
                if (_admin)
                  OutlinedButton.icon(
                      onPressed: () => _confirmDelete(row),
                      icon: const Icon(Icons.delete_outline, size: 17),
                      label: const Text('Delete')),
                if (_teacher)
                  OutlinedButton.icon(
                      onPressed: () => _showTeacherRecommend(row),
                      icon: const Icon(Icons.recommend_outlined, size: 17),
                      label: const Text('Recommend')),
                if (!_admin && !_teacher)
                  FilledButton.icon(
                      onPressed: open ? () => _apply(row) : null,
                      icon: const Icon(Icons.send_rounded, size: 17),
                      label: Text(_applications
                              .any((a) => a['scholarshipId'] == row['id'])
                          ? 'Update application'
                          : 'Apply')),
                if (!_admin && !_teacher)
                  OutlinedButton.icon(
                      onPressed: () => _checkEligibility(row),
                      icon: const Icon(Icons.fact_check_outlined, size: 17),
                      label: const Text('Check eligibility'))
              ])
            ])));
  }

  Future<void> _confirmDelete(Map<String, dynamic> row) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => AlertDialog(
                title: const Text('Delete scholarship?'),
                content: Text(
                    'Delete ${row['name']}? Scholarships with existing applications are kept for history.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(ctx, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(ctx, true),
                      style: FilledButton.styleFrom(backgroundColor: red),
                      child: const Text('Delete'))
                ]));
    if (ok == true)
      await _run(() => _dio.delete('/scholarships/${row['id']}'),
          'Scholarship deleted');
  }

  Widget _applicationCard(Map<String, dynamic> row) {
    final status = '${row['status'] ?? 'DRAFT'}';
    final student = row['student']?['user']?['name'] ?? 'My application';
    final scholarship = row['scholarship']?['name'] ?? 'Scholarship';
    final canReview =
        _admin && !['APPROVED', 'REJECTED', 'DISBURSED'].contains(status);
    return Card(
        margin: const EdgeInsets.only(bottom: 11),
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: line)),
        child: Padding(
            padding: const EdgeInsets.all(15),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(children: [
                Expanded(
                    child: Text('$scholarship',
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: ink,
                            fontSize: 15))),
                _badge(status.replaceAll('_', ' '), _statusColor(status))
              ]),
              const SizedBox(height: 7),
              Text(
                  '${_parent || _teacher || _admin ? '$student · ' : ''}${row['student']?['classRoom']?['name'] ?? ''} ${row['student']?['classRoom']?['section'] ?? ''}',
                  style: const TextStyle(color: muted, fontSize: 12)),
              if (row['reviewRemarks'] != null)
                Padding(
                    padding: const EdgeInsets.only(top: 9),
                    child: Text('${row['reviewRemarks']}',
                        style: const TextStyle(color: muted))),
              if ((row['documents'] as List?)?.isNotEmpty == true)
                Padding(
                    padding: const EdgeInsets.only(top: 8),
                    child: Wrap(spacing: 6, children: [
                      for (var i = 0;
                          i < (row['documents'] as List).length;
                          i++)
                        OutlinedButton.icon(
                            onPressed: () => _openDocument(row, i),
                            icon:
                                const Icon(Icons.file_open_outlined, size: 16),
                            label: Text(
                                '${row['documents'][i]['name'] ?? 'Document'}',
                                overflow: TextOverflow.ellipsis))
                    ])),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                if (canReview)
                  ...[
                    'UNDER_REVIEW',
                    'DOCUMENTS_REQUIRED',
                    'APPROVED',
                    'REJECTED'
                  ].map((s) => OutlinedButton(
                      onPressed: () => _review(row, s),
                      child: Text(s.replaceAll('_', ' ')))),
                if (_admin && status == 'APPROVED')
                  FilledButton(
                      onPressed: () => _review(row, 'DISBURSED'),
                      child: const Text('Mark disbursed')),
                if (_teacher)
                  OutlinedButton.icon(
                      onPressed: () => _notifyParent(row),
                      icon: const Icon(Icons.notifications_outlined, size: 16),
                      label: const Text('Notify parent'))
              ])
            ])));
  }

  Future<void> _openDocument(Map<String, dynamic> row, int index) async {
    try {
      final response = await _dio
          .get('/scholarships/applications/${row['id']}/documents/$index');
      final uri = Uri.tryParse('${response.data['url']}');
      if (uri == null ||
          !await launchUrl(uri, mode: LaunchMode.externalApplication))
        _toast('Could not open this document.');
    } on DioException catch (e) {
      _toast(DioClient.handleError(e).toString());
    }
  }

  Widget _badge(String label, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(30)),
      child: Text(label,
          style: TextStyle(
              color: color, fontSize: 10, fontWeight: FontWeight.w800)));
  Color _statusColor(String s) => switch (s) {
        'APPROVED' || 'DISBURSED' => green,
        'REJECTED' => red,
        'DRAFT' => muted,
        _ => amber
      };
  Widget _emptyState() => Container(
      margin: const EdgeInsets.only(top: 25),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: line)),
      child: const Column(children: [
        Icon(Icons.card_giftcard_outlined, size: 42, color: muted),
        SizedBox(height: 10),
        Text('No scholarships here yet',
            style: TextStyle(color: ink, fontWeight: FontWeight.w800)),
        SizedBox(height: 4),
        Text('New opportunities and application updates will appear here.',
            textAlign: TextAlign.center, style: TextStyle(color: muted))
      ]));
  Widget _reportTile(String label, int value, Color color) => Container(
      margin: const EdgeInsets.only(bottom: 9),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
          color: Colors.white,
          border: Border.all(color: line),
          borderRadius: BorderRadius.circular(14)),
      child: Row(children: [
        Expanded(
            child: Text(label,
                style:
                    const TextStyle(color: ink, fontWeight: FontWeight.w600))),
        Text('$value',
            style: TextStyle(
                color: color, fontWeight: FontWeight.w800, fontSize: 20))
      ]));
  InputDecoration _input(String label) => InputDecoration(
      labelText: label,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: line)));
  Future<void> _editScholarship([Map<String, dynamic>? row]) async {
    final form = GlobalKey<FormState>();
    final name = TextEditingController(text: row?['name']?.toString());
    final code = TextEditingController(text: row?['code']?.toString());
    final category = TextEditingController(text: row?['category']?.toString());
    final description =
        TextEditingController(text: row?['description']?.toString());
    final amount = TextEditingController(text: row?['amount']?.toString());
    final provider = TextEditingController(text: row?['provider']?.toString());
    final year = TextEditingController(
        text: row?['academicYear']?.toString() ?? '2026-2027');
    final seats = TextEditingController(text: row?['seats']?.toString());
    final start = TextEditingController(
        text: row == null
            ? DateTime.now().toIso8601String().substring(0, 10)
            : '${row['applicationStart']}'.substring(0, 10));
    final end = TextEditingController(
        text: row == null
            ? DateTime.now()
                .add(const Duration(days: 30))
                .toIso8601String()
                .substring(0, 10)
            : '${row['deadline']}'.substring(0, 10));
    final minimum = TextEditingController(
        text: row?['eligibility']?['minimumPercentage']?.toString());
    final income = TextEditingController(
        text: row?['eligibility']?['maximumFamilyIncome']?.toString());
    final attendance = TextEditingController(
        text: row?['eligibility']?['minimumAttendance']?.toString());
    final documents = TextEditingController(
        text: (row?['requiredDocuments'] as List? ?? []).join(', '));
    final categories = TextEditingController(
        text: (row?['eligibleCategories'] as List? ?? []).join(', '));
    final terms = TextEditingController(text: row?['terms']?.toString());
    final contact = TextEditingController(text: row?['contact']?.toString());
    final selectedClassIds = <String>{
      ...((row?['classRoomIds'] as List? ?? []).map((x) => x.toString()))
    };
    bool full = row?['isFullScholarship'] == true;
    bool active = row?['isActive'] != false;
    final saved = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                    title: Text(row == null
                        ? 'Create scholarship'
                        : 'Edit scholarship'),
                    content: SizedBox(
                        width: 560,
                        child: SingleChildScrollView(
                            child: Form(
                                key: form,
                                child: Column(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      for (final pair in [
                                        (name, 'Scholarship name'),
                                        (code, 'Scholarship ID'),
                                        (category, 'Category'),
                                        (provider, 'Provider / organization'),
                                        (year, 'Academic year'),
                                        (amount, 'Amount in ₹'),
                                        (
                                          start,
                                          'Application start (YYYY-MM-DD)'
                                        ),
                                        (end, 'Deadline (YYYY-MM-DD)'),
                                        (seats, 'Available seats'),
                                        (
                                          minimum,
                                          'Minimum academic percentage'
                                        ),
                                        (income, 'Annual family income limit'),
                                        (
                                          attendance,
                                          'Minimum attendance percentage'
                                        ),
                                        (
                                          categories,
                                          'Eligible student categories (comma separated)'
                                        ),
                                        (
                                          documents,
                                          'Required documents (comma separated)'
                                        ),
                                        (contact, 'Contact information'),
                                        (terms, 'Terms and conditions')
                                      ])
                                        Padding(
                                            padding: const EdgeInsets.only(
                                                bottom: 10),
                                            child: TextFormField(
                                                controller: pair.$1,
                                                decoration: _input(pair.$2),
                                                maxLines:
                                                    pair.$2.startsWith('Terms')
                                                        ? 3
                                                        : 1,
                                                keyboardType: pair.$2.contains(
                                                            'percentage') ||
                                                        pair.$2.contains('₹') ||
                                                        pair.$2.contains(
                                                            'seats') ||
                                                        pair.$2
                                                            .contains('income')
                                                    ? TextInputType.number
                                                    : TextInputType.text,
                                                validator: (v) => pair.$2 ==
                                                            'Provider / organization' ||
                                                        pair.$2 ==
                                                            'Available seats' ||
                                                        pair.$2.contains('percentage') ||
                                                        pair.$2.contains('income') ||
                                                        pair.$2.startsWith('Eligible') ||
                                                        pair.$2.startsWith('Required') ||
                                                        pair.$2.startsWith('Contact') ||
                                                        pair.$2.startsWith('Terms')
                                                    ? null
                                                    : (v == null || v.trim().isEmpty ? 'Required' : null))),
                                      Padding(
                                          padding:
                                              const EdgeInsets.only(bottom: 10),
                                          child: TextFormField(
                                              controller: description,
                                              minLines: 2,
                                              maxLines: 4,
                                              decoration: _input('Description'),
                                              validator: (v) =>
                                                  v == null || v.trim().isEmpty
                                                      ? 'Required'
                                                      : null)),
                                      const Align(
                                          alignment: Alignment.centerLeft,
                                          child: Padding(
                                              padding: EdgeInsets.symmetric(
                                                  vertical: 8),
                                              child: Text(
                                                  'Applicable classes (leave empty for all)',
                                                  style: TextStyle(
                                                      fontWeight:
                                                          FontWeight.w700,
                                                      color: ink)))),
                                      if (_classes.isEmpty)
                                        const Text('No class groups found.')
                                      else
                                        for (final classroom in _classes)
                                          CheckboxListTile(
                                              value: selectedClassIds.contains(
                                                  '${classroom['id']}'),
                                              title: Text(
                                                  '${classroom['name']} · ${classroom['section']}'),
                                              subtitle: Text(
                                                  '${classroom['academicYear']}'),
                                              dense: true,
                                              contentPadding: EdgeInsets.zero,
                                              onChanged: (checked) =>
                                                  refresh(() {
                                                    if (checked == true) {
                                                      selectedClassIds.add(
                                                          '${classroom['id']}');
                                                    } else {
                                                      selectedClassIds.remove(
                                                          '${classroom['id']}');
                                                    }
                                                  })),
                                      SwitchListTile(
                                          title: const Text('Full scholarship'),
                                          value: full,
                                          onChanged: (v) =>
                                              refresh(() => full = v)),
                                      SwitchListTile(
                                          title: const Text('Active'),
                                          value: active,
                                          onChanged: (v) =>
                                              refresh(() => active = v))
                                    ])))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () async {
                            if (!form.currentState!.validate()) return;
                            final data = {
                              'name': name.text.trim(),
                              'code': code.text.trim(),
                              'category': category.text.trim(),
                              'provider': provider.text.trim(),
                              'description': description.text.trim(),
                              'academicYear': year.text.trim(),
                              'amount': double.tryParse(amount.text) ?? 0,
                              'applicationStart': start.text,
                              'deadline': end.text,
                              'seats': int.tryParse(seats.text),
                              'isFullScholarship': full,
                              'isActive': active,
                              'classRoomIds': selectedClassIds.toList(),
                              'eligibleCategories': categories.text
                                  .split(',')
                                  .map((x) => x.trim())
                                  .where((x) => x.isNotEmpty)
                                  .toList(),
                              'requiredDocuments': documents.text
                                  .split(',')
                                  .map((x) => x.trim())
                                  .where((x) => x.isNotEmpty)
                                  .toList(),
                              'contact': contact.text.trim(),
                              'terms': terms.text.trim(),
                              'eligibility': {
                                'minimumPercentage':
                                    double.tryParse(minimum.text),
                                'maximumFamilyIncome':
                                    double.tryParse(income.text),
                                'minimumAttendance':
                                    double.tryParse(attendance.text)
                              }
                            };
                            await _run(
                                () => row == null
                                    ? _dio.post('/scholarships', data: data)
                                    : _dio.patch('/scholarships/${row['id']}',
                                        data: data),
                                'Scholarship saved');
                            if (ctx.mounted) Navigator.pop(ctx, true);
                          },
                          child: const Text('Save scholarship'))
                    ])));
    if (saved == null) return;
  }

  Future<void> _apply(Map<String, dynamic> row) async {
    if (_parent && _selectedChild == null) {
      _toast('No linked student profile is available.');
      return;
    }
    final pct = TextEditingController(),
        income = TextEditingController(),
        attendance = TextEditingController(),
        category = TextEditingController();
    final selectedDocuments = <dynamic>[];
    final submit = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                    title: Text('Apply for ${row['name']}'),
                    content: SizedBox(
                        width: 460,
                        child: SingleChildScrollView(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                              if (_parent) _childPicker(),
                              const SizedBox(height: 8),
                              for (final p in [
                                (pct, 'Academic percentage'),
                                (income, 'Annual family income'),
                                (attendance, 'Attendance percentage'),
                                (category, 'Student category')
                              ])
                                Padding(
                                    padding: const EdgeInsets.only(bottom: 10),
                                    child: TextField(
                                        controller: p.$1,
                                        decoration: _input(p.$2),
                                        keyboardType:
                                            p.$2.contains('percentage') ||
                                                    p.$2.contains('income')
                                                ? TextInputType.number
                                                : TextInputType.text)),
                              Align(
                                  alignment: Alignment.centerLeft,
                                  child: Text('Required documents',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700,
                                          color: ink))),
                              Text(
                                  '${(row['requiredDocuments'] as List?)?.join(', ') ?? 'No document list configured'}',
                                  style: const TextStyle(color: muted)),
                              const SizedBox(height: 6),
                              OutlinedButton.icon(
                                  onPressed: () async {
                                    try {
                                      final picked = await FilePicker.pickFiles(
                                          withData: true,
                                          type: FileType.custom,
                                          allowedExtensions: [
                                            'pdf',
                                            'jpg',
                                            'jpeg',
                                            'png'
                                          ]);
                                      final file = picked?.files.single;
                                      if (file?.bytes == null ||
                                          file!.bytes!.isEmpty) return;
                                      final result = await _dio.post(
                                          '/scholarships/documents',
                                          data: FormData.fromMap({
                                            'file': MultipartFile.fromBytes(
                                                file.bytes!,
                                                filename: file.name)
                                          }));
                                      selectedDocuments.add(result.data);
                                      refresh(() {});
                                    } catch (e) {
                                      _toast('$e');
                                    }
                                  },
                                  icon: const Icon(Icons.upload_file_outlined),
                                  label: Text(selectedDocuments.isEmpty
                                      ? 'Upload document'
                                      : '${selectedDocuments.length} document(s) added'))
                            ]))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Save draft')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Submit application'))
                    ])));
    if (submit == null) return;
    await _run(
        () => _dio.post('/scholarships/${row['id']}/apply', data: {
              'studentProfileId': _parent ? _selectedChild : null,
              'academicPercentage': pct.text,
              'familyAnnualIncome': income.text,
              'attendancePercent': attendance.text,
              'studentCategory': category.text,
              'documents': selectedDocuments,
              'submit': submit
            }),
        submit ? 'Application submitted' : 'Draft saved');
  }

  Future<void> _checkEligibility(Map<String, dynamic> row) async {
    try {
      final res = await _dio.get('/scholarships/${row['id']}/eligibility',
          queryParameters: {if (_parent) 'studentProfileId': _selectedChild});
      final data = res.data as Map;
      if (!mounted) return;
      showDialog(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: Text(data['eligible'] == true
                      ? 'You may be eligible'
                      : 'Eligibility needs verification'),
                  content: Text((data['reasons'] as List? ?? []).isEmpty
                      ? 'Your child is eligible for this scholarship.'
                      : (data['reasons'] as List).join('\n')),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx),
                        child: const Text('Close'))
                  ]));
    } on DioException catch (e) {
      _toast(DioClient.handleError(e).toString());
    }
  }

  Future<void> _review(Map<String, dynamic> row, String status) async {
    final remarks = TextEditingController();
    if (status == 'REJECTED' || status == 'DOCUMENTS_REQUIRED') {
      final ok = await showDialog<bool>(
          context: context,
          builder: (ctx) => AlertDialog(
                  title: Text(status == 'REJECTED'
                      ? 'Reject application'
                      : 'Request documents'),
                  content: TextField(
                      controller: remarks,
                      maxLines: 3,
                      decoration: _input(status == 'REJECTED'
                          ? 'Reason (required)'
                          : 'Documents or review note')),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(ctx, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(ctx, true),
                        child: const Text('Continue'))
                  ]));
      if (ok != true) return;
    }
    await _run(
        () => _dio.patch('/scholarships/applications/${row['id']}/review',
            data: {'status': status, 'remarks': remarks.text}),
        'Application updated');
  }

  Future<void> _showTeacherRecommend(Map<String, dynamic> scholarship) async {
    if (_students.isEmpty) {
      _toast('No students are assigned to your teacher account.');
      return;
    }
    String? id = _students.first['id']?.toString();
    final remarks = TextEditingController();
    final ok = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (ctx, refresh) => AlertDialog(
                    title: const Text('Recommend a student'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      DropdownButtonFormField<String>(
                          value: id,
                          items: _students
                              .map((e) => DropdownMenuItem<String>(
                                  value: e['id']?.toString(),
                                  child: Text(
                                      '${e['user']?['name'] ?? 'Student'} · ${e['classRoom']?['name'] ?? ''} ${e['classRoom']?['section'] ?? ''}',
                                      overflow: TextOverflow.ellipsis)))
                              .toList(),
                          onChanged: (v) => refresh(() => id = v),
                          decoration: _input('Student')),
                      const SizedBox(height: 10),
                      TextField(
                          controller: remarks,
                          decoration: _input('Recommendation remarks'))
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Recommend'))
                    ])));
    if (ok == true)
      await _run(
          () => _dio.post('/scholarships/${scholarship['id']}/recommend',
              data: {'studentProfileId': id, 'remarks': remarks.text}),
          'Recommendation sent');
  }

  Future<void> _notifyParent(Map<String, dynamic> row) async => _run(
      () => _dio.post('/scholarships/${row['scholarshipId']}/recommend', data: {
            'studentProfileId': row['studentProfileId'],
            'remarks': 'Please review this scholarship opportunity.'
          }),
      'Parent notification sent');
  Widget _reportView() {
    final total = _applications.length;
    final approved = _applications
        .where((x) => ['APPROVED', 'DISBURSED'].contains(x['status']))
        .length;
    final rejected =
        _applications.where((x) => x['status'] == 'REJECTED').length;
    return Column(children: [
      _reportTile('Total applications', total, navy),
      _reportTile('Approved / disbursed', approved, green),
      _reportTile('Rejected', rejected, red),
      Wrap(spacing: 10, runSpacing: 8, children: [
        OutlinedButton.icon(
            onPressed: () => _downloadReport('pdf'),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            label: const Text('Download PDF')),
        OutlinedButton.icon(
            onPressed: () => _downloadReport('xlsx'),
            icon: const Icon(Icons.table_view_outlined),
            label: const Text('Download Excel'))
      ])
    ]);
  }

  Future<void> _downloadReport(String format) async {
    try {
      final result = await _dio.get<List<int>>('/scholarships/reports/export',
          queryParameters: {'format': format},
          options: Options(responseType: ResponseType.bytes));
      final bytes = result.data;
      if (bytes == null || bytes.isEmpty)
        throw Exception('The report did not contain any data.');
      await FilePicker.saveFile(
          fileName: 'scholarship-applications.$format',
          bytes: Uint8List.fromList(bytes),
          type: FileType.custom,
          allowedExtensions: [format]);
    } on DioException catch (e) {
      _toast(DioClient.handleError(e).toString());
    } catch (e) {
      _toast('$e');
    }
  }

  void _toast(String value) {
    if (mounted)
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(value)));
  }

  String _money(dynamic value) {
    final n = (value as num?)?.toDouble() ?? 0;
    return n.toStringAsFixed(n.truncateToDouble() == n ? 0 : 2);
  }

  String _date(DateTime value) =>
      '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}';
}
