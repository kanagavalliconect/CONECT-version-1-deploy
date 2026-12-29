import 'dart:async';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/network/dio_client.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../gallery/presentation/gallery_image.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';

class SchoolLostFoundPage extends ConsumerStatefulWidget {
  final String role;
  const SchoolLostFoundPage({super.key, required this.role});

  @override
  ConsumerState<SchoolLostFoundPage> createState() =>
      _SchoolLostFoundPageState();
}

class _SchoolLostFoundPageState extends ConsumerState<SchoolLostFoundPage> {
  static const navy = Color(0xFF0F172A),
      page = Color(0xFFF5F7FB),
      ink = Color(0xFF172033),
      muted = Color(0xFF64748B);
  final _dio = DioClient.instance.client;
  final _search = TextEditingController();
  Timer? _debounce;
  bool _loading = true, _busy = false;
  String? _error;
  String _view = 'Items', _type = 'ALL', _category = 'ALL', _status = 'ALL';
  List<dynamic> _items = [],
      _claims = [],
      _matches = [],
      _handovers = [],
      _categories = [];
  Map<String, dynamic> _stats = {};
  bool get _admin =>
      ['ADMIN', 'SUPER_ADMIN'].contains(widget.role.toUpperCase());
  bool get _parent => widget.role.toUpperCase() == 'PARENT';

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        _dio.get('/school-lost-found/dashboard'),
        _dio.get('/school-lost-found/items', queryParameters: {
          if (_type != 'ALL') 'reportType': _type,
          if (_category != 'ALL') 'category': _category,
          if (_status != 'ALL' && _admin) 'status': _status,
          if (_search.text.trim().isNotEmpty) 'search': _search.text.trim(),
          'pageSize': 60,
        }),
        _dio.get('/school-lost-found/claims'),
        _dio.get('/school-lost-found/matches'),
        _dio.get('/school-lost-found/handovers'),
        _dio.get('/school-lost-found/categories'),
      ]);
      if (!mounted) return;
      setState(() {
        _stats = Map<String, dynamic>.from(results[0].data as Map);
        _items = List<dynamic>.from((results[1].data as Map)['items'] as List);
        _claims = List<dynamic>.from(results[2].data as List);
        _matches = List<dynamic>.from(results[3].data as List);
        _handovers = List<dynamic>.from(results[4].data as List);
        _categories = List<dynamic>.from(results[5].data as List);
      });
    } on DioException catch (e) {
      if (mounted) setState(() => _error = DioClient.handleError(e).toString());
    } catch (e) {
      if (mounted) setState(() => _error = e.toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _message(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor:
            error ? const Color(0xFFDC2626) : const Color(0xFF15803D)));
  }

  Future<void> _report() async {
    List<dynamic> children = [];
    String? childId;
    if (_parent) {
      try {
        final response = await _dio.get('/feedback/children');
        children = List<dynamic>.from(response.data as List);
      } catch (_) {
        _message('Could not load linked children. Please retry.', error: true);
        return;
      }
      if (children.isEmpty) {
        _message('No linked student account was found.', error: true);
        return;
      }
      childId = children.first['userId']?.toString();
    }
    String type = 'LOST',
        category =
            _categories.isNotEmpty ? _categories.first.toString() : 'Other';
    final name = TextEditingController(),
        description = TextEditingController(),
        location = TextEditingController(),
        time = TextEditingController(),
        identifying = TextEditingController();
    DateTime date = DateTime.now();
    PlatformFile? photo;
    final result = await showDialog<bool>(
        context: context,
        builder: (dctx) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: const Text('Report an item'),
                  content: SizedBox(
                      width: 460,
                      child: SingleChildScrollView(
                          child:
                              Column(mainAxisSize: MainAxisSize.min, children: [
                        if (_parent)
                          DropdownButtonFormField<String>(
                              value: childId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                  labelText: 'Report for child',
                                  border: OutlineInputBorder()),
                              items: children
                                  .map((c) => DropdownMenuItem(
                                      value: c['userId']?.toString(),
                                      child: Text('${c['name']}')))
                                  .toList(),
                              onChanged: (v) => update(() => childId = v)),
                        SegmentedButton<String>(
                            segments: const [
                              ButtonSegment(
                                  value: 'LOST',
                                  label: Text('I lost it'),
                                  icon: Icon(Icons.search)),
                              ButtonSegment(
                                  value: 'FOUND',
                                  label: Text('I found it'),
                                  icon: Icon(Icons.check_circle_outline))
                            ],
                            selected: {
                              type
                            },
                            onSelectionChanged: (v) =>
                                update(() => type = v.first)),
                        const SizedBox(height: 12),
                        TextField(
                            controller: name,
                            maxLength: 120,
                            decoration: const InputDecoration(
                                labelText: 'Item name',
                                border: OutlineInputBorder())),
                        DropdownButtonFormField<String>(
                            value: category,
                            isExpanded: true,
                            decoration: const InputDecoration(
                                labelText: 'Category',
                                border: OutlineInputBorder()),
                            items: _categories
                                .map((c) => DropdownMenuItem(
                                    value: c.toString(),
                                    child: Text(c.toString())))
                                .toList(),
                            onChanged: (v) =>
                                update(() => category = v ?? category)),
                        const SizedBox(height: 10),
                        TextField(
                            controller: description,
                            maxLines: 3,
                            maxLength: 3000,
                            decoration: const InputDecoration(
                                labelText: 'Description',
                                border: OutlineInputBorder())),
                        TextField(
                            controller: location,
                            maxLength: 180,
                            decoration: const InputDecoration(
                                labelText: 'Where was it lost or found?',
                                border: OutlineInputBorder())),
                        TextField(
                            controller: time,
                            decoration: const InputDecoration(
                                labelText: 'Approximate time (optional)',
                                border: OutlineInputBorder())),
                        TextField(
                            controller: identifying,
                            maxLines: 2,
                            decoration: const InputDecoration(
                                labelText: 'Identifying details (optional)',
                                border: OutlineInputBorder())),
                        ListTile(
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.calendar_today_outlined),
                            title: const Text('Date'),
                            subtitle:
                                Text('${date.day}/${date.month}/${date.year}'),
                            onTap: () async {
                              final picked = await showDatePicker(
                                  context: context,
                                  initialDate: date,
                                  firstDate: DateTime(2000),
                                  lastDate: DateTime.now()
                                      .add(const Duration(days: 1)));
                              if (picked != null) update(() => date = picked);
                            }),
                        OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await FilePicker.pickFiles(
                                  type: FileType.image, withData: true);
                              if (picked != null && picked.files.isNotEmpty) {
                                final f = picked.files.first;
                                if (f.size > 10 * 1024 * 1024) {
                                  _message(
                                      'Choose an image smaller than 10 MB.',
                                      error: true);
                                } else {
                                  update(() => photo = f);
                                }
                              }
                            },
                            icon:
                                const Icon(Icons.add_photo_alternate_outlined),
                            label: Text(photo?.name ?? 'Add photo (optional)')),
                      ]))),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dctx, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dctx, true),
                        child: const Text('Submit report'))
                  ],
                )));
    final values = [
      name.text.trim(),
      description.text.trim(),
      location.text.trim(),
      time.text.trim(),
      identifying.text.trim()
    ];
    name.dispose();
    description.dispose();
    location.dispose();
    time.dispose();
    identifying.dispose();
    if (result != true) return;
    if (values[0].isEmpty || values[1].isEmpty || values[2].isEmpty) {
      _message('Enter an item name, description and location.', error: true);
      return;
    }
    await _perform(() async {
      final data = FormData.fromMap({
        'reportType': type,
        'itemName': values[0],
        'category': category,
        'description': values[1],
        'location': values[2],
        'approximateTime': values[3],
        'identifyingInfo': values[4],
        'eventDate': date.toIso8601String(),
        if (childId != null) 'ownerId': childId,
        if (photo?.bytes != null)
          'photo': MultipartFile.fromBytes(photo!.bytes!, filename: photo!.name)
      });
      await _dio.post('/school-lost-found/items', data: data);
    }, 'Report submitted for school verification.');
  }

  Future<void> _claim(Map<String, dynamic> item) async {
    final evidence = TextEditingController();
    PlatformFile? file;
    String? childId;
    List<dynamic> children = [];
    if (_parent) {
      try {
        final res = await _dio.get('/feedback/children');
        children = List<dynamic>.from(res.data as List);
      } catch (_) {}
      if (children.isEmpty) {
        _message('No linked student account was found.', error: true);
        return;
      }
      childId = children.first['userId']?.toString();
    }
    final result = await showDialog<bool>(
        context: context,
        builder: (dctx) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: const Text('Claim this item'),
                  content: SizedBox(
                      width: 420,
                      child: Column(mainAxisSize: MainAxisSize.min, children: [
                        Text(
                            'Tell the school how you can identify “${item['itemName']}”.'),
                        if (_parent)
                          DropdownButtonFormField<String>(
                              value: childId,
                              decoration: const InputDecoration(
                                  labelText: 'Claim for child'),
                              items: children
                                  .map((c) => DropdownMenuItem(
                                      value: c['userId']?.toString(),
                                      child: Text('${c['name']}')))
                                  .toList(),
                              onChanged: (v) => update(() => childId = v)),
                        TextField(
                            controller: evidence,
                            minLines: 3,
                            maxLines: 5,
                            maxLength: 2000,
                            decoration: const InputDecoration(
                                labelText: 'Ownership details',
                                hintText:
                                    'Describe a detail that is not shown publicly.',
                                border: OutlineInputBorder())),
                        OutlinedButton.icon(
                            onPressed: () async {
                              final picked = await FilePicker.pickFiles(
                                  type: FileType.image, withData: true);
                              if (picked != null && picked.files.isNotEmpty)
                                update(() => file = picked.files.first);
                            },
                            icon: const Icon(Icons.attach_file),
                            label: Text(file?.name ??
                                'Private evidence photo (optional)')),
                      ])),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dctx, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dctx, true),
                        child: const Text('Send claim'))
                  ],
                )));
    final text = evidence.text.trim();
    evidence.dispose();
    if (result != true) return;
    if (text.length < 8) {
      _message('Add at least 8 characters of identifying detail.', error: true);
      return;
    }
    await _perform(() async {
      await _dio.post('/school-lost-found/items/${item['id']}/claims',
          data: FormData.fromMap({
            'ownershipEvidence': text,
            if (childId != null) 'claimedForId': childId,
            if (file?.bytes != null)
              'evidence':
                  MultipartFile.fromBytes(file!.bytes!, filename: file!.name)
          }));
    }, 'Claim sent to the school administrator.');
  }

  Future<void> _verify(Map<String, dynamic> item) async {
    final storage = TextEditingController(
        text: item['storageLocation']?.toString() ?? 'School office');
    final reason = TextEditingController();
    String decision = 'APPROVE';
    bool publish = true;
    final result = await showDialog<bool>(
        context: context,
        builder: (dctx) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                  title: Text(
                      '${item['reportType'] == 'FOUND' ? 'Verify found item' : 'Review lost report'}'),
                  content: Column(mainAxisSize: MainAxisSize.min, children: [
                    if (item['reportType'] == 'FOUND')
                      TextField(
                          controller: storage,
                          decoration: const InputDecoration(
                              labelText: 'Secure storage location')),
                    if (item['reportType'] == 'FOUND')
                      SwitchListTile(
                          contentPadding: EdgeInsets.zero,
                          title: const Text('Publish for claims'),
                          value: publish,
                          onChanged: (v) => update(() => publish = v)),
                    DropdownButtonFormField<String>(
                        value: decision,
                        decoration:
                            const InputDecoration(labelText: 'Decision'),
                        items: const [
                          DropdownMenuItem(
                              value: 'APPROVE', child: Text('Approve')),
                          DropdownMenuItem(
                              value: 'REJECT', child: Text('Reject'))
                        ],
                        onChanged: (v) =>
                            update(() => decision = v ?? decision)),
                    if (decision == 'REJECT')
                      TextField(
                          controller: reason,
                          decoration:
                              const InputDecoration(labelText: 'Reason'))
                  ]),
                  actions: [
                    TextButton(
                        onPressed: () => Navigator.pop(dctx, false),
                        child: const Text('Cancel')),
                    FilledButton(
                        onPressed: () => Navigator.pop(dctx, true),
                        child: const Text('Save decision'))
                  ],
                )));
    final storageText = storage.text.trim(), reasonText = reason.text.trim();
    storage.dispose();
    reason.dispose();
    if (result != true) return;
    await _perform(
        () async =>
            _dio.patch('/school-lost-found/items/${item['id']}/verify', data: {
              'decision': decision,
              'storageLocation': storageText,
              'publish': publish,
              'reason': reasonText
            }),
        'Report review saved.');
  }

  Future<void> _review(Map<String, dynamic> claim) async {
    String decision = 'APPROVE';
    final remarks = TextEditingController();
    final claimedFor = claim['claimedFor'] as Map?;
    final studentProfile = claimedFor?['studentProfile'] as Map?;
    final classRoom = studentProfile?['classRoom'] as Map?;
    final studentDetails = [
      if (classRoom?['name'] != null) 'Class ${classRoom!['name']}',
      if (classRoom?['section'] != null) 'Section ${classRoom!['section']}',
      if (studentProfile?['rollNo'] != null)
        'Roll ${studentProfile!['rollNo']}',
    ].join(' · ');
    final proceed = await showDialog<bool>(
        context: context,
        builder: (ctx) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                    title: const Text('Review ownership claim'),
                    content: Column(mainAxisSize: MainAxisSize.min, children: [
                      if (studentDetails.isNotEmpty)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 6),
                          child: Text(studentDetails,
                              style: const TextStyle(
                                  color: muted, fontWeight: FontWeight.w600)),
                        ),
                      Text(
                          '${claim['claimant']?['name'] ?? 'Claimant'} · ${claim['claimedFor']?['name'] ?? ''}\n${claim['ownershipEvidence'] ?? ''}'),
                      if (claim['evidenceUrl'] != null)
                        Padding(
                            padding: const EdgeInsets.only(top: 10),
                            child: ClipRRect(
                              borderRadius: BorderRadius.circular(12),
                              child: GalleryImage(
                                url: claim['evidenceUrl'].toString(),
                                width: 420,
                                height: 180,
                                fit: BoxFit.contain,
                                placeholder: Container(
                                  height: 180,
                                  color: page,
                                  alignment: Alignment.center,
                                  child: const Icon(Icons.image_outlined,
                                      color: muted, size: 36),
                                ),
                              ),
                            )),
                      DropdownButtonFormField<String>(
                          value: decision,
                          decoration:
                              const InputDecoration(labelText: 'Decision'),
                          items: const [
                            DropdownMenuItem(
                                value: 'APPROVE',
                                child: Text('Approve and prepare handover')),
                            DropdownMenuItem(
                                value: 'REJECT', child: Text('Reject claim'))
                          ],
                          onChanged: (v) =>
                              update(() => decision = v ?? decision)),
                      TextField(
                          controller: remarks,
                          decoration: const InputDecoration(
                              labelText: 'Notes / rejection reason'))
                    ]),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(ctx, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(ctx, true),
                          child: const Text('Save'))
                    ])));
    final note = remarks.text.trim();
    remarks.dispose();
    if (proceed != true) return;
    await _perform(
        () async => _dio.patch(
            '/school-lost-found/claims/${claim['id']}/review',
            data: {'decision': decision, 'remarks': note}),
        'Claim decision saved.');
  }

  Future<void> _handover(Map<String, dynamic> claim) async {
    final people =
        [claim['claimant'], claim['claimedFor']].whereType<Map>().toList();
    final unique = <String, Map<String, dynamic>>{};
    for (final p in people) {
      if (p['id'] != null)
        unique[p['id'].toString()] = Map<String, dynamic>.from(p);
    }
    if (unique.isEmpty) {
      _message('No verified receiver details on this claim.', error: true);
      return;
    }
    String receiverId = unique.keys.first;
    final result = await showDialog<bool>(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (context, update) => AlertDialog(
          title: const Text('Record handover'),
          content: DropdownButtonFormField<String>(
            initialValue: receiverId,
            decoration: const InputDecoration(labelText: 'Verified receiver'),
            items: unique.entries
                .map((entry) => DropdownMenuItem(
                      value: entry.key,
                      child: Text(
                          '${entry.value['name']} · ${entry.value['role']}'),
                    ))
                .toList(),
            onChanged: (value) =>
                update(() => receiverId = value ?? receiverId),
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx, false),
                child: const Text('Cancel')),
            FilledButton(
                onPressed: () => Navigator.pop(ctx, true),
                child: const Text('Confirm handover')),
          ],
        ),
      ),
    );
    if (result != true) return;
    final person = unique[receiverId]!;
    await _perform(
        () async => _dio.post(
                '/school-lost-found/claims/${claim['id']}/handover',
                data: {
                  'receiverId': receiverId,
                  'receiverName': person['name'],
                  'receiverRole': person['role']
                }),
        'Handover recorded.');
  }

  Future<void> _remind(Map<String, dynamic> item) async => _perform(
      () async => _dio.post('/school-lost-found/items/${item['id']}/remind'),
      'Reminder sent.');
  Future<void> _archive(Map<String, dynamic> item) async => _perform(
      () async => _dio.patch('/school-lost-found/items/${item['id']}/archive'),
      'Item archived.');

  Future<void> _perform(
      Future<dynamic> Function() action, String success) async {
    setState(() => _busy = true);
    try {
      await action();
      _message(success);
      await _load();
    } on DioException catch (e) {
      _message(DioClient.handleError(e).toString(), error: true);
    } catch (e) {
      _message(e.toString(), error: true);
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final tabs = ['Items', 'Claims', 'Matches', 'Handovers'];
    return Scaffold(
      backgroundColor: page,
      drawer: const AppDrawer(),
      appBar: AppBar(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          title: const Text('Lost & Found',
              style:
                  TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          iconTheme: const IconThemeData(color: Colors.white),
          actions: [
            const NotificationBell(
                iconColor: Colors.white, buttonColor: Colors.transparent),
            IconButton(
                tooltip: 'Refresh',
                onPressed: _load,
                color: Colors.white,
                icon: const Icon(Icons.refresh)),
            const SizedBox(width: 4)
          ]),
      floatingActionButton: widget.role.toUpperCase() == 'STAFF'
          ? null
          : FloatingActionButton.extended(
              backgroundColor: navy,
              foregroundColor: Colors.white,
              onPressed: _busy ? null : _report,
              icon: const Icon(Icons.add),
              label: const Text('Report item')),
      body: SafeArea(
          top: false,
          child: _loading
              ? const Center(child: CircularProgressIndicator())
              : _error != null
                  ? _errorView()
                  : RefreshIndicator(
                      onRefresh: _load,
                      child: ListView(
                          padding: const EdgeInsets.fromLTRB(16, 14, 16, 100),
                          children: [
                            _dashboardCards(),
                            const SizedBox(height: 14),
                            _tabBar(tabs),
                            const SizedBox(height: 14),
                            if (_view == 'Items') ...[
                              _filters(),
                              const SizedBox(height: 14),
                              if (_items.isEmpty)
                                _empty('No items match these filters.',
                                    Icons.inventory_2_outlined)
                              else
                                ..._items.map((e) =>
                                    _itemCard(Map<String, dynamic>.from(e)))
                            ],
                            if (_view == 'Claims') ...[
                              _sectionTitle(
                                  'Claim requests', '${_claims.length} total'),
                              const SizedBox(height: 8),
                              if (_claims.isEmpty)
                                _empty('No claim requests yet.',
                                    Icons.assignment_outlined)
                              else
                                ..._claims.map((e) =>
                                    _claimCard(Map<String, dynamic>.from(e)))
                            ],
                            if (_view == 'Matches') ...[
                              _sectionTitle(
                                  'Possible matches', 'Verified items only'),
                              const SizedBox(height: 8),
                              if (_matches.isEmpty)
                                _empty('No possible matches yet.',
                                    Icons.compare_arrows_rounded)
                              else
                                ..._matches.map((e) =>
                                    _matchCard(Map<String, dynamic>.from(e)))
                            ],
                            if (_view == 'Handovers') ...[
                              _sectionTitle('Handover history',
                                  '${_handovers.length} records'),
                              const SizedBox(height: 8),
                              if (_handovers.isEmpty)
                                _empty('No handovers have been recorded.',
                                    Icons.handshake_outlined)
                              else
                                ..._handovers.map((e) =>
                                    _handoverCard(Map<String, dynamic>.from(e)))
                            ],
                          ]))),
    );
  }

  Widget _dashboardCards() {
    final values = _admin
        ? [
            [
              'Lost items',
              _stats['totalLost'] ?? 0,
              Icons.search,
              const Color(0xFF2563EB)
            ],
            [
              'Found items',
              _stats['totalFound'] ?? 0,
              Icons.inventory_2_outlined,
              const Color(0xFF16A34A)
            ],
            [
              'To verify',
              _stats['pendingVerification'] ?? 0,
              Icons.fact_check_outlined,
              const Color(0xFFF59E0B)
            ],
            [
              'Pending claims',
              _stats['pendingClaims'] ?? 0,
              Icons.assignment_late_outlined,
              const Color(0xFF7C3AED)
            ],
            [
              'Returned',
              _stats['returned'] ?? 0,
              Icons.check_circle_outline,
              const Color(0xFF059669)
            ],
            [
              'Unclaimed',
              _stats['unclaimed'] ?? 0,
              Icons.hourglass_bottom,
              const Color(0xFFDC2626)
            ]
          ]
        : [
            [
              'My lost',
              _stats['myLost'] ?? 0,
              Icons.search,
              const Color(0xFF2563EB)
            ],
            [
              'My found',
              _stats['myFound'] ?? 0,
              Icons.inventory_2_outlined,
              const Color(0xFF16A34A)
            ],
            [
              'Pending claims',
              _stats['pendingClaims'] ?? 0,
              Icons.assignment_outlined,
              const Color(0xFFF59E0B)
            ],
            [
              'Returned',
              _stats['returned'] ?? 0,
              Icons.check_circle_outline,
              const Color(0xFF059669)
            ]
          ];
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(_admin ? 'Campus overview' : 'Your belongings',
          style: const TextStyle(
              color: ink, fontSize: 20, fontWeight: FontWeight.w800)),
      const SizedBox(height: 10),
      GridView.builder(
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          itemCount: values.length,
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: MediaQuery.sizeOf(context).width >= 680 ? 3 : 2,
              crossAxisSpacing: 10,
              mainAxisSpacing: 10,
              childAspectRatio: 2.45),
          itemBuilder: (_, i) {
            final v = values[i];
            final color = v[3] as Color;
            return Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(17),
                    border: Border.all(color: const Color(0xFFE2E8F0))),
                child: Row(children: [
                  Container(
                      width: 38,
                      height: 38,
                      decoration: BoxDecoration(
                          color: color.withOpacity(.1), shape: BoxShape.circle),
                      child: Icon(v[2] as IconData, color: color, size: 20)),
                  const SizedBox(width: 10),
                  Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                        Text('${v[1]}',
                            style: const TextStyle(
                                color: ink,
                                fontSize: 20,
                                fontWeight: FontWeight.w800)),
                        Text(v[0] as String,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(color: muted, fontSize: 12))
                      ]))
                ]));
          })
    ]);
  }

  Widget _tabBar(List<String> tabs) => SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
          children: tabs
              .map((tab) => Padding(
                  padding: const EdgeInsets.only(right: 8),
                  child: ChoiceChip(
                      label: Text(tab),
                      selected: _view == tab,
                      onSelected: (_) => setState(() => _view = tab),
                      selectedColor: navy,
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                          color: _view == tab ? Colors.white : ink,
                          fontWeight: FontWeight.w600),
                      side: BorderSide(
                          color:
                              _view == tab ? navy : const Color(0xFFE2E8F0)))))
              .toList()));

  Widget _filters() => Column(children: [
        TextField(
            controller: _search,
            onChanged: (_) {
              _debounce?.cancel();
              _debounce = Timer(const Duration(milliseconds: 350), _load);
            },
            decoration: InputDecoration(
                hintText: 'Search item, description or detail',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.white,
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
                enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(color: Color(0xFFE2E8F0))))),
        const SizedBox(height: 9),
        Wrap(spacing: 8, runSpacing: 8, children: [
          DropdownButton<String>(
              value: _type,
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('All types')),
                DropdownMenuItem(value: 'LOST', child: Text('Lost')),
                DropdownMenuItem(value: 'FOUND', child: Text('Found'))
              ],
              onChanged: (v) {
                setState(() => _type = v ?? 'ALL');
                _load();
              }),
          DropdownButton<String>(
              value: _category,
              items: [
                const DropdownMenuItem(
                    value: 'ALL', child: Text('All categories')),
                ..._categories.map((c) => DropdownMenuItem(
                    value: c.toString(), child: Text(c.toString())))
              ],
              onChanged: (v) {
                setState(() => _category = v ?? 'ALL');
                _load();
              }),
          if (_admin)
            DropdownButton<String>(
                value: _status,
                items: const [
                  DropdownMenuItem(value: 'ALL', child: Text('All statuses')),
                  DropdownMenuItem(
                      value: 'PENDING_VERIFICATION', child: Text('To verify')),
                  DropdownMenuItem(
                      value: 'PUBLISHED', child: Text('Published')),
                  DropdownMenuItem(value: 'STORED', child: Text('Stored')),
                  DropdownMenuItem(value: 'RETURNED', child: Text('Returned')),
                  DropdownMenuItem(value: 'REJECTED', child: Text('Rejected'))
                ],
                onChanged: (v) {
                  setState(() => _status = v ?? 'ALL');
                  _load();
                })
        ])
      ]);

  Widget _itemCard(Map<String, dynamic> item) {
    final found = item['reportType'] == 'FOUND';
    final status = item['status']?.toString() ?? 'UNKNOWN';
    final canClaim = item['canClaim'] == true &&
        ['STUDENT', 'PARENT'].contains(widget.role.toUpperCase());
    return Card(
        color: Colors.white,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(18),
            side: const BorderSide(color: Color(0xFFE2E8F0))),
        child: Padding(
            padding: const EdgeInsets.all(12),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                if (item['photoUrl'] != null)
                  ClipRRect(
                      borderRadius: BorderRadius.circular(12),
                      child: GalleryImage(
                          url: item['photoUrl'].toString(),
                          width: 84,
                          height: 84,
                          memCacheWidth: 200,
                          placeholder: Container(
                              width: 84,
                              height: 84,
                              color: page,
                              child: const Icon(Icons.image_outlined,
                                  color: muted))))
                else
                  Container(
                      width: 84,
                      height: 84,
                      decoration: BoxDecoration(
                          color: page, borderRadius: BorderRadius.circular(12)),
                      child: Icon(
                          found ? Icons.inventory_2_outlined : Icons.search,
                          color: muted,
                          size: 30)),
                const SizedBox(width: 12),
                Expanded(
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                      Row(children: [
                        Expanded(
                            child: Text(item['itemName']?.toString() ?? 'Item',
                                style: const TextStyle(
                                    color: ink,
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800))),
                        _badge(status)
                      ]),
                      const SizedBox(height: 4),
                      Text(
                          '${item['category'] ?? ''} · ${item['location'] ?? ''}',
                          style: const TextStyle(color: muted, fontSize: 12)),
                      const SizedBox(height: 4),
                      Text(
                          'Reported by ${item['reporter']?['name'] ?? 'School member'} · ${_date(item['eventDate'])}',
                          style: const TextStyle(color: muted, fontSize: 12))
                    ]))
              ]),
              const SizedBox(height: 10),
              Text(item['description']?.toString() ?? '',
                  maxLines: 3,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(color: ink, height: 1.35)),
              if (item['identifyingInfo']?.toString().isNotEmpty == true)
                Padding(
                    padding: const EdgeInsets.only(top: 5),
                    child: Text(
                        'Identifying detail: ${item['identifyingInfo']}',
                        style: const TextStyle(color: muted, fontSize: 12))),
              if (item['storageLocation']?.toString().isNotEmpty == true)
                Padding(
                    padding: const EdgeInsets.only(top: 6),
                    child: Text('Securely stored: ${item['storageLocation']}',
                        style: const TextStyle(
                            color: Color(0xFF15803D),
                            fontWeight: FontWeight.w600))),
              const SizedBox(height: 10),
              Wrap(spacing: 8, runSpacing: 6, children: [
                if (_admin && status == 'PENDING_VERIFICATION')
                  FilledButton.tonalIcon(
                      onPressed: _busy ? null : () => _verify(item),
                      icon: const Icon(Icons.fact_check_outlined),
                      label: const Text('Review')),
                if (canClaim)
                  FilledButton(
                      onPressed: _busy ? null : () => _claim(item),
                      child: const Text('Claim item')),
                if (_admin && found && status != 'ARCHIVED')
                  OutlinedButton.icon(
                      onPressed: _busy ? null : () => _remind(item),
                      icon: const Icon(Icons.notifications_active_outlined),
                      label: const Text('Remind')),
                if (_admin && found && status != 'RETURNED')
                  OutlinedButton.icon(
                      onPressed: _busy ? null : () => _archive(item),
                      icon: const Icon(Icons.archive_outlined),
                      label: const Text('Archive'))
              ])
            ])));
  }

  Widget _claimCard(Map<String, dynamic> c) => Card(
      color: Colors.white,
      elevation: 0,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(16),
          side: const BorderSide(color: Color(0xFFE2E8F0))),
      child: Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: Text(
                      c['item']?['itemName']?.toString() ?? 'Item claim',
                      style: const TextStyle(
                          color: ink,
                          fontWeight: FontWeight.w800,
                          fontSize: 16))),
              _badge(c['status']?.toString() ?? '')
            ]),
            const SizedBox(height: 5),
            Text(
                'Claimant: ${c['claimant']?['name'] ?? 'Student'} · For: ${c['claimedFor']?['name'] ?? 'Self'}',
                style: const TextStyle(color: muted)),
            const SizedBox(height: 8),
            if (c['claimedFor']?['studentProfile']?['classRoom'] != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Text(
                  'Class ${c['claimedFor']['studentProfile']['classRoom']['name']} · Section ${c['claimedFor']['studentProfile']['classRoom']['section'] ?? '—'} · Roll ${c['claimedFor']['studentProfile']['rollNo'] ?? '—'}',
                  style: const TextStyle(
                      color: muted, fontSize: 12, fontWeight: FontWeight.w600),
                ),
              ),
            Text(c['ownershipEvidence']?.toString() ?? '',
                style: const TextStyle(color: ink)),
            if (c['remarks'] != null)
              Text('Note: ${c['remarks']}',
                  style: const TextStyle(color: muted)),
            if (_admin && c['status'] == 'PENDING')
              Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.tonalIcon(
                      onPressed: _busy ? null : () => _review(c),
                      icon: const Icon(Icons.rule_folder_outlined),
                      label: const Text('Review claim'))),
            if (_admin && c['status'] == 'READY_FOR_COLLECTION')
              Align(
                  alignment: Alignment.centerRight,
                  child: FilledButton.icon(
                      onPressed: _busy ? null : () => _handover(c),
                      icon: const Icon(Icons.handshake_outlined),
                      label: const Text('Record handover')))
          ])));

  Widget _matchCard(Map<String, dynamic> match) {
    final item = Map<String, dynamic>.from(match['foundItem'] as Map);
    item['canClaim'] = true;
    return _itemCard(item);
  }

  Widget _handoverCard(Map<String, dynamic> h) => Card(
      color: Colors.white,
      elevation: 0,
      child: ListTile(
          leading: const CircleAvatar(
              backgroundColor: Color(0xFFE8F5EE),
              child: Icon(Icons.check, color: Color(0xFF16A34A))),
          title:
              Text(h['item']?['itemName']?.toString() ?? 'Belonging returned'),
          subtitle: Text(
              'Collected by ${h['receiverName']} · ${h['receiverRole']}\n${_date(h['collectedAt'])}',
              style: const TextStyle(color: muted)),
          isThreeLine: true));
  Widget _sectionTitle(String title, String trailing) => Row(children: [
        Expanded(
            child: Text(title,
                style: const TextStyle(
                    color: ink, fontSize: 18, fontWeight: FontWeight.w800))),
        Text(trailing, style: const TextStyle(color: muted, fontSize: 12))
      ]);
  Widget _empty(String text, IconData icon) => Container(
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Icon(icon, size: 40, color: muted),
        const SizedBox(height: 9),
        Text(text,
            textAlign: TextAlign.center, style: const TextStyle(color: muted))
      ]));
  Widget _errorView() => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_outlined, size: 40, color: muted),
            const SizedBox(height: 10),
            Text(_error!, textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(onPressed: _load, child: const Text('Retry'))
          ])));
  Widget _badge(String status) {
    final color = status == 'PUBLISHED' || status == 'RETURNED'
        ? const Color(0xFF15803D)
        : status == 'REJECTED'
            ? const Color(0xFFDC2626)
            : status == 'PENDING_VERIFICATION' || status == 'PENDING'
                ? const Color(0xFFB45309)
                : const Color(0xFF2563EB);
    return Container(
        padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
        decoration: BoxDecoration(
            color: color.withOpacity(.09),
            borderRadius: BorderRadius.circular(20)),
        child: Text(status.replaceAll('_', ' '),
            style: TextStyle(
                color: color, fontSize: 10, fontWeight: FontWeight.w800)));
  }

  String _date(dynamic value) {
    final d = DateTime.tryParse(value?.toString() ?? '')?.toLocal();
    return d == null
        ? ''
        : '${d.day.toString().padLeft(2, '0')}/${d.month.toString().padLeft(2, '0')}/${d.year}';
  }
}
