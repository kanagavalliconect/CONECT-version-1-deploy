import 'dart:convert';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/network/dio_client.dart';
import '../../../features/auth/presentation/providers/auth_provider.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../notifications/presentation/widgets/notification_bell.dart';

class DigitalFormsPage extends ConsumerStatefulWidget {
  const DigitalFormsPage({super.key, required this.role});
  final String role;
  @override
  ConsumerState<DigitalFormsPage> createState() => _DigitalFormsPageState();
}

class _DigitalFormsPageState extends ConsumerState<DigitalFormsPage> {
  static const navy = Color(0xFF0F172A);
  static const blue = Color(0xFF2563EB);
  final _dio = DioClient.instance.client;
  bool _loading = true;
  String? _error;
  String _filter = 'ALL';
  Map<String, dynamic> _dashboard = {};
  Map<String, dynamic> _options = {};
  List<Map<String, dynamic>> _forms = [];
  bool get _admin =>
      ['ADMIN', 'SUPER_ADMIN'].contains(widget.role.toUpperCase());
  bool get _creator => _admin || widget.role.toUpperCase() == 'TEACHER';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (mounted)
      setState(() {
        _loading = true;
        _error = null;
      });
    try {
      final results = await Future.wait([
        _dio.get('/digital-forms/dashboard'),
        _dio.get('/digital-forms/options'),
        _dio.get('/digital-forms', queryParameters: {'status': _filter}),
      ]);
      final rows = (results[2].data['items'] as List? ?? []);
      if (!mounted) return;
      setState(() {
        _dashboard = Map<String, dynamic>.from(results[0].data);
        _options = Map<String, dynamic>.from(results[1].data);
        _forms = rows.map((e) => Map<String, dynamic>.from(e as Map)).toList();
        _loading = false;
      });
    } on DioException catch (e) {
      if (mounted)
        setState(() {
          _error = DioClient.handleError(e).toString();
          _loading = false;
        });
    } catch (e) {
      if (mounted)
        setState(() {
          _error = e.toString();
          _loading = false;
        });
    }
  }

  Future<void> _create({Map<String, dynamic>? form}) async {
    final result = await showDialog<Map<String, dynamic>>(
        context: context,
        barrierDismissible: false,
        builder: (_) => _FormEditor(form: form, options: _options));
    if (result == null) return;
    try {
      if (form == null) {
        await _dio.post('/digital-forms', data: result);
      } else {
        await _dio.patch('/digital-forms/${form['id']}', data: result);
      }
      await _load();
      _toast(form == null ? 'Form saved as draft.' : 'Form updated.');
    } on DioException catch (e) {
      _toast(DioClient.handleError(e).toString(), error: true);
    }
  }

  Future<void> _publish(Map<String, dynamic> form) async {
    try {
      final response = await _dio.post('/digital-forms/${form['id']}/publish');
      await _load();
      _toast(response.data['approvalRequired'] == true
          ? 'Sent to an administrator for approval.'
          : 'Form published.');
    } on DioException catch (e) {
      _toast(DioClient.handleError(e).toString(), error: true);
    }
  }

  Future<void> _duplicate(Map<String, dynamic> form) async {
    try {
      await _dio.post('/digital-forms/${form['id']}/duplicate');
      await _load();
      _toast('Form duplicated as a draft.');
    } on DioException catch (e) {
      _toast(DioClient.handleError(e).toString(), error: true);
    }
  }

  Future<void> _close(Map<String, dynamic> form) async {
    try {
      await _dio.patch('/digital-forms/${form['id']}/status',
          data: {'status': 'CLOSED'});
      await _load();
      _toast('Form closed.');
    } on DioException catch (e) {
      _toast(DioClient.handleError(e).toString(), error: true);
    }
  }

  Future<void> _approve(Map<String, dynamic> form, bool approved) async {
    try {
      await _dio.patch('/digital-forms/${form['id']}/approval',
          data: {'approved': approved});
      await _load();
      _toast(approved ? 'Teacher form published.' : 'Form returned to draft.');
    } on DioException catch (error) {
      _toast(DioClient.handleError(error).toString(), error: true);
    }
  }

  Future<void> _delete(Map<String, dynamic> form) async {
    final yes = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Delete form?'),
                content: Text(
                    '“${form['title']}” and its submissions will be removed.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      child: const Text('Delete'))
                ]));
    if (yes != true) return;
    try {
      await _dio.delete('/digital-forms/${form['id']}');
      await _load();
    } on DioException catch (e) {
      _toast(DioClient.handleError(e).toString(), error: true);
    }
  }

  void _toast(String text, {bool error = false}) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor:
            error ? const Color(0xFFB91C1C) : const Color(0xFF0F766E)));
  }

  Future<void> _openForm(Map<String, dynamic> form) async {
    final result = await _dio.get('/digital-forms/${form['id']}');
    final data = Map<String, dynamic>.from(result.data);
    if (_creator &&
        (_admin || data['createdById'] == ref.read(authProvider).user?.id)) {
      await _manageSubmissions(data);
      return;
    }
    await _respond(data);
  }

  Future<void> _respond(Map<String, dynamic> form) async {
    final fields = (form['questions'] as List? ?? [])
        .where((q) =>
            !['SECTION', 'PARAGRAPH'].contains('${q['type']}'.toUpperCase()))
        .toList();
    final values = <String, dynamic>{};
    final children = (widget.role.toUpperCase() == 'PARENT'
            ? _options['children'] as List?
            : null) ??
        [];
    String? selectedStudentId =
        children.length == 1 ? '${children.first['id']}' : null;
    final submitted = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) => StatefulBuilder(
            builder: (context, refresh) => AlertDialog(
                    title: Text(form['title']?.toString() ?? 'Form'),
                    content: SizedBox(
                      width: 520,
                      child: SingleChildScrollView(
                          child: Column(
                              mainAxisSize: MainAxisSize.min,
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                            if ((form['description'] ?? '')
                                .toString()
                                .isNotEmpty)
                              Text('${form['description']}'),
                            if (children.length > 1)
                              DropdownButtonFormField<String>(
                                  decoration: const InputDecoration(
                                      labelText: 'For which child? *'),
                                  items: children
                                      .map((child) => DropdownMenuItem<String>(
                                          value: '${child['id']}',
                                          child: Text('${child['name']}')))
                                      .toList(),
                                  onChanged: (value) =>
                                      selectedStudentId = value),
                            ...fields.map((raw) {
                              final q = Map<String, dynamic>.from(raw as Map);
                              final id = '${q['id']}';
                              final type = '${q['type']}'.toUpperCase();
                              final options = (q['options'] as List? ?? [])
                                  .map((x) => x.toString())
                                  .toList();
                              if (type == 'YES_NO')
                                return SwitchListTile(
                                    contentPadding: EdgeInsets.zero,
                                    title: Text(
                                        '${q['title']}${q['required'] == true ? ' *' : ''}'),
                                    value: values[id] == true,
                                    onChanged: (v) =>
                                        refresh(() => values[id] = v));
                              if (['DROPDOWN', 'SINGLE_CHOICE'].contains(type))
                                return Padding(
                                    padding: const EdgeInsets.only(top: 12),
                                    child: DropdownButtonFormField<String>(
                                        decoration: InputDecoration(
                                            labelText:
                                                '${q['title']}${q['required'] == true ? ' *' : ''}'),
                                        items: options
                                            .map((v) => DropdownMenuItem(
                                                value: v, child: Text(v)))
                                            .toList(),
                                        onChanged: (v) => values[id] = v));
                              if (type == 'MULTIPLE_CHOICE' ||
                                  type == 'CHECKBOXES')
                                return Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                          '${q['title']}${q['required'] == true ? ' *' : ''}'),
                                      ...options.map((v) => CheckboxListTile(
                                          contentPadding: EdgeInsets.zero,
                                          title: Text(v),
                                          value: ((values[id] as List?) ?? [])
                                              .contains(v),
                                          onChanged: (checked) => refresh(() {
                                                final selected =
                                                    List<String>.from(
                                                        (values[id] as List?) ??
                                                            []);
                                                checked == true
                                                    ? selected.add(v)
                                                    : selected.remove(v);
                                                values[id] = selected;
                                              })))
                                    ]);
                              return Padding(
                                  padding: const EdgeInsets.only(top: 12),
                                  child: TextFormField(
                                      key: ValueKey(id),
                                      keyboardType: type == 'NUMBER' ||
                                              type == 'RATING' ||
                                              type == 'LINEAR_SCALE'
                                          ? TextInputType.number
                                          : type == 'EMAIL'
                                              ? TextInputType.emailAddress
                                              : type == 'PHONE'
                                                  ? TextInputType.phone
                                                  : TextInputType.text,
                                      maxLines: type == 'LONG_TEXT' ? 4 : 1,
                                      readOnly: ['DATE', 'TIME'].contains(type),
                                      decoration: InputDecoration(
                                          labelText:
                                              '${q['title']}${q['required'] == true ? ' *' : ''}',
                                          hintText:
                                              q['placeholder']?.toString()),
                                      onTap: ['DATE', 'TIME'].contains(type)
                                          ? () async {
                                              final value = type == 'DATE'
                                                  ? await showDatePicker(
                                                          context: context,
                                                          firstDate:
                                                              DateTime(2000),
                                                          lastDate:
                                                              DateTime(2100),
                                                          initialDate:
                                                              DateTime.now())
                                                      .then((d) => d
                                                          ?.toIso8601String()
                                                          .substring(0, 10))
                                                  : await showTimePicker(
                                                          context: context,
                                                          initialTime:
                                                              TimeOfDay.now())
                                                      .then((t) =>
                                                          t?.format(context));
                                              if (value != null)
                                                refresh(
                                                    () => values[id] = value);
                                            }
                                          : null,
                                      onChanged: (v) => values[id] =
                                          (type == 'NUMBER' ||
                                                      type == 'RATING' ||
                                                      type == 'LINEAR_SCALE') &&
                                                  v.isNotEmpty
                                              ? num.tryParse(v) ?? v
                                              : v));
                            })
                          ])),
                    ),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(dialogContext, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(dialogContext, true),
                          child: const Text('Submit response'))
                    ])));
    if (submitted != true) return;
    if (widget.role.toUpperCase() == 'PARENT' &&
        children.isNotEmpty &&
        selectedStudentId == null) {
      _toast('Choose which child this response is for.', error: true);
      return;
    }
    try {
      await _dio.post('/digital-forms/${form['id']}/submit', data: {
        'answers': values,
        if (selectedStudentId != null) 'studentId': selectedStudentId
      });
      _toast('Your response was submitted.');
      await _load();
    } on DioException catch (e) {
      _toast(DioClient.handleError(e).toString(), error: true);
    }
  }

  Future<void> _manageSubmissions(Map<String, dynamic> form) async {
    try {
      final result = await _dio.get('/digital-forms/${form['id']}/submissions');
      if (!mounted) return;
      final rows = (result.data['items'] as List? ?? [])
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      await showModalBottomSheet<void>(
        context: context,
        isScrollControlled: true,
        builder: (context) => SafeArea(
          child: SizedBox(
            height: MediaQuery.sizeOf(context).height * .85,
            child: Column(children: [
              Padding(
                padding: const EdgeInsets.all(18),
                child: Text('${form['title']} • ${rows.length} responses',
                    style: const TextStyle(
                        fontWeight: FontWeight.w800, fontSize: 17)),
              ),
              Expanded(
                child: rows.isEmpty
                    ? const Center(child: Text('No responses yet'))
                    : ListView.builder(
                        itemCount: rows.length,
                        itemBuilder: (context, index) {
                          final row = rows[index];
                          final who =
                              row['submittedBy']?['name'] ?? 'Your response';
                          return ListTile(
                            title: Text('$who'),
                            subtitle: Text(
                                '${row['status']} • ${row['submittedAt'] ?? ''}'),
                            trailing: _admin && row['status'] == 'SUBMITTED'
                                ? PopupMenuButton<String>(
                                    onSelected: (status) async {
                                      await _dio.patch(
                                          '/digital-forms/${form['id']}/submissions/${row['id']}/review',
                                          data: {'status': status});
                                      if (context.mounted)
                                        Navigator.pop(context);
                                    },
                                    itemBuilder: (_) => const [
                                      PopupMenuItem(
                                          value: 'APPROVED',
                                          child: Text('Approve')),
                                      PopupMenuItem(
                                          value: 'REJECTED',
                                          child: Text('Reject')),
                                      PopupMenuItem(
                                          value: 'UNDER_REVIEW',
                                          child: Text('Under review')),
                                    ],
                                  )
                                : null,
                            onTap: () => showDialog<void>(
                              context: context,
                              builder: (context) => AlertDialog(
                                title: Text('$who • ${row['status']}'),
                                content: SingleChildScrollView(
                                    child: Text(
                                        const JsonEncoder.withIndent('  ')
                                            .convert(row['answers']))),
                                actions: [
                                  TextButton(
                                      onPressed: () => Navigator.pop(context),
                                      child: const Text('Close'))
                                ],
                              ),
                            ),
                          );
                        },
                      ),
              ),
            ]),
          ),
        ),
      );
    } on DioException catch (error) {
      _toast(DioClient.handleError(error).toString(), error: true);
    }
  }

  Widget _stat(String title, dynamic value, IconData icon, Color color) =>
      Container(
          width: 155,
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x0C0F172A),
                    blurRadius: 16,
                    offset: Offset(0, 5))
              ]),
          child: Row(children: [
            Container(
                padding: const EdgeInsets.all(9),
                decoration: BoxDecoration(
                    color: color.withValues(alpha: .09),
                    borderRadius: BorderRadius.circular(12)),
                child: Icon(icon, color: color, size: 20)),
            const SizedBox(width: 9),
            Flexible(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text('${value ?? 0}',
                      style: const TextStyle(
                          fontSize: 19, fontWeight: FontWeight.w800)),
                  Text(title,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          color: Color(0xFF64748B), fontSize: 11))
                ]))
          ]));

  @override
  Widget build(BuildContext context) {
    final title = _admin
        ? 'School forms overview'
        : widget.role.toUpperCase() == 'TEACHER'
            ? 'Your classroom forms'
            : widget.role.toUpperCase() == 'PARENT'
                ? 'Forms assigned to your child'
                : 'Forms assigned to you';
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        title: const Text('Digital Form Builder',
            style: TextStyle(fontSize: 17, fontWeight: FontWeight.w700)),
        leading: Builder(
            builder: (context) => IconButton(
                tooltip: 'Open navigation menu',
                icon: const Icon(Icons.menu_rounded),
                onPressed: () => Scaffold.of(context).openDrawer())),
        actions: [
          const NotificationBell(
              iconColor: Colors.white, buttonColor: Colors.transparent),
          IconButton(onPressed: _load, icon: const Icon(Icons.refresh))
        ],
      ),
      floatingActionButton: _creator
          ? FloatingActionButton.extended(
              onPressed: () => _create(),
              backgroundColor: navy,
              foregroundColor: Colors.white,
              icon: const Icon(Icons.add),
              label: const Text('Create form'))
          : null,
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : _error != null
                ? Center(
                    child: Padding(
                        padding: const EdgeInsets.all(24),
                        child:
                            Column(mainAxisSize: MainAxisSize.min, children: [
                          Text(_error!, textAlign: TextAlign.center),
                          const SizedBox(height: 10),
                          FilledButton.icon(
                              onPressed: _load,
                              icon: const Icon(Icons.refresh),
                              label: const Text('Try again'))
                        ])))
                : RefreshIndicator(
                    onRefresh: _load,
                    child: ListView(
                        padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                        children: [
                          Text(title,
                              style: const TextStyle(
                                  fontSize: 20,
                                  color: navy,
                                  fontWeight: FontWeight.w800)),
                          const SizedBox(height: 12),
                          Wrap(spacing: 10, runSpacing: 10, children: [
                            if (_creator)
                              _stat('Total forms', _dashboard['totalForms'],
                                  Icons.description_outlined, blue),
                            _stat(
                                _creator ? 'Published' : 'Active',
                                _dashboard['published'],
                                Icons.campaign_outlined,
                                const Color(0xFF15803D)),
                            if (_creator)
                              _stat(
                                  'Drafts',
                                  _dashboard['drafts'],
                                  Icons.edit_note_rounded,
                                  const Color(0xFFB45309)),
                            if (_creator)
                              _stat(
                                  'Submissions',
                                  _dashboard['totalSubmissions'],
                                  Icons.inbox_outlined,
                                  const Color(0xFF7C3AED)),
                            if (_admin)
                              _stat(
                                  'Pending review',
                                  _dashboard['pendingSubmissions'],
                                  Icons.hourglass_top_rounded,
                                  const Color(0xFFB91C1C)),
                            if (!_creator)
                              _stat(
                                  'Completed',
                                  _dashboard['completedForms'],
                                  Icons.task_alt_rounded,
                                  const Color(0xFF15803D)),
                            if (!_creator)
                              _stat(
                                  'Pending',
                                  _dashboard['pendingForms'],
                                  Icons.pending_actions_rounded,
                                  const Color(0xFFB45309)),
                          ]),
                          const SizedBox(height: 18),
                          SingleChildScrollView(
                              scrollDirection: Axis.horizontal,
                              child: Row(
                                  children: [
                                'ALL',
                                'PUBLISHED',
                                if (_admin) 'PENDING_APPROVAL',
                                if (_creator) 'DRAFT',
                                if (_creator) 'CLOSED'
                              ]
                                      .map((status) => Padding(
                                          padding:
                                              const EdgeInsets.only(right: 8),
                                          child: ChoiceChip(
                                              label: Text(status == 'ALL' &&
                                                      !_creator
                                                  ? 'Assigned to me'
                                                  : status == 'PENDING_APPROVAL'
                                                      ? 'Needs approval'
                                                      : status[0] +
                                                          status
                                                              .substring(1)
                                                              .toLowerCase()),
                                              selected: _filter == status,
                                              onSelected: (_) {
                                                setState(
                                                    () => _filter = status);
                                                _load();
                                              })))
                                      .toList())),
                          const SizedBox(height: 12),
                          if (_forms.isEmpty)
                            Container(
                                padding: const EdgeInsets.symmetric(
                                    vertical: 52, horizontal: 20),
                                decoration: BoxDecoration(
                                    color: Colors.white,
                                    borderRadius: BorderRadius.circular(20)),
                                child: const Column(children: [
                                  Icon(Icons.assignment_outlined,
                                      size: 48, color: Color(0xFF94A3B8)),
                                  SizedBox(height: 12),
                                  Text('No forms found',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w700)),
                                  SizedBox(height: 4),
                                  Text(
                                      'Published forms and drafts will appear here.',
                                      textAlign: TextAlign.center,
                                      style:
                                          TextStyle(color: Color(0xFF64748B)))
                                ])),
                          ..._forms.map(_formCard),
                        ])),
      ),
    );
  }

  Widget _formCard(Map<String, dynamic> form) {
    final status = '${form['status'] ?? 'DRAFT'}';
    final published = status == 'PUBLISHED';
    final count = form['_count']?['submissions'] ?? 0;
    return Card(
        elevation: 0,
        color: Colors.white,
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE2E8F0))),
        child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _openForm(form),
            child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                            child: Text('${form['title']}',
                                style: const TextStyle(
                                    fontSize: 16,
                                    fontWeight: FontWeight.w800,
                                    color: navy))),
                        Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 9, vertical: 5),
                            decoration: BoxDecoration(
                                color: published
                                    ? const Color(0xFFDCFCE7)
                                    : status == 'PENDING_APPROVAL'
                                        ? const Color(0xFFEDE9FE)
                                        : const Color(0xFFFFEDD5),
                                borderRadius: BorderRadius.circular(20)),
                            child: Text(status,
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w800,
                                    color: published
                                        ? const Color(0xFF15803D)
                                        : status == 'PENDING_APPROVAL'
                                            ? const Color(0xFF6D28D9)
                                            : const Color(0xFFB45309))))
                      ]),
                      if ((form['description'] ?? '').toString().isNotEmpty)
                        Padding(
                            padding: const EdgeInsets.only(top: 5),
                            child: Text('${form['description']}',
                                maxLines: 2,
                                overflow: TextOverflow.ellipsis,
                                style:
                                    const TextStyle(color: Color(0xFF64748B)))),
                      const SizedBox(height: 10),
                      Wrap(spacing: 14, runSpacing: 6, children: [
                        Text('${form['category'] ?? 'General'}',
                            style: const TextStyle(
                                color: Color(0xFF475569), fontSize: 12)),
                        Text(
                            '${(form['questions'] as List? ?? []).where((q) => ![
                                  'SECTION',
                                  'PARAGRAPH'
                                ].contains('${q['type']}'.toUpperCase())).length} questions',
                            style: const TextStyle(
                                color: Color(0xFF475569), fontSize: 12)),
                        if (_creator)
                          Text('$count responses',
                              style: const TextStyle(
                                  color: Color(0xFF475569), fontSize: 12)),
                        if (form['deadline'] != null)
                          Text(
                              'Due ${form['deadline'].toString().substring(0, 10)}',
                              style: const TextStyle(
                                  color: Color(0xFF475569), fontSize: 12))
                      ]),
                      if (_creator) const Divider(height: 20),
                      if (_creator)
                        Wrap(spacing: 3, children: [
                          if (status == 'PENDING_APPROVAL' && _admin) ...[
                            TextButton.icon(
                                onPressed: () => _approve(form, true),
                                icon: const Icon(Icons.check, size: 17),
                                label: const Text('Approve')),
                            TextButton.icon(
                                onPressed: () => _approve(form, false),
                                icon: const Icon(Icons.undo_rounded, size: 17),
                                label: const Text('Return')),
                          ] else if (!published)
                            TextButton.icon(
                                onPressed: () => _publish(form),
                                icon: const Icon(Icons.publish_outlined,
                                    size: 17),
                                label: const Text('Publish')),
                          if (published)
                            TextButton.icon(
                                onPressed: () => _close(form),
                                icon: const Icon(Icons.close_rounded, size: 17),
                                label: const Text('Close')),
                          if (status != 'CLOSED')
                            TextButton.icon(
                                onPressed: () => _create(form: form),
                                icon: const Icon(Icons.edit_outlined, size: 17),
                                label: const Text('Edit')),
                          TextButton.icon(
                              onPressed: () => _duplicate(form),
                              icon: const Icon(Icons.copy_outlined, size: 17),
                              label: const Text('Duplicate')),
                          IconButton(
                              tooltip: 'Delete',
                              onPressed: () => _delete(form),
                              icon: const Icon(Icons.delete_outline,
                                  color: Color(0xFFB91C1C), size: 20))
                        ])
                    ]))));
  }
}

class _FormEditor extends StatefulWidget {
  const _FormEditor({this.form, required this.options});
  final Map<String, dynamic>? form;
  final Map<String, dynamic> options;
  @override
  State<_FormEditor> createState() => _FormEditorState();
}

class _FormEditorState extends State<_FormEditor> {
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _deadline = TextEditingController();
  String _category = 'General';
  final _questions = <Map<String, dynamic>>[];
  final _roles = <String>{};
  final _classes = <String>{};
  bool _allowMultiple = false;
  bool _allowEdit = false;
  final _types = const {
    'Short text': 'SHORT_TEXT',
    'Long text': 'LONG_TEXT',
    'Number': 'NUMBER',
    'Email': 'EMAIL',
    'Mobile number': 'PHONE',
    'Date': 'DATE',
    'Time': 'TIME',
    'Dropdown': 'DROPDOWN',
    'Multiple choice': 'MULTIPLE_CHOICE',
    'Checkboxes': 'CHECKBOXES',
    'Yes / No': 'YES_NO',
    'File upload': 'FILE',
    'Image upload': 'IMAGE',
    'Rating scale': 'RATING',
    'Linear scale': 'LINEAR_SCALE',
    'Section heading': 'SECTION',
    'Description': 'PARAGRAPH',
  };

  @override
  void initState() {
    super.initState();
    final form = widget.form;
    _title.text = '${form?['title'] ?? ''}';
    _description.text = '${form?['description'] ?? ''}';
    _category = '${form?['category'] ?? 'General'}';
    _deadline.text = form?['deadline']?.toString().substring(0, 10) ?? '';
    _questions.addAll((form?['questions'] as List? ?? [])
        .map((x) => Map<String, dynamic>.from(x as Map)));
    _roles
        .addAll((form?['targetRoles'] as List? ?? []).map((x) => x.toString()));
    _classes.addAll(
        (form?['classRoomIds'] as List? ?? []).map((x) => x.toString()));
    _allowMultiple = form?['allowMultiple'] == true;
    _allowEdit = form?['allowEdit'] == true;
  }

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _deadline.dispose();
    super.dispose();
  }

  void _add(String type) {
    _questions.add({
      'id': DateTime.now().microsecondsSinceEpoch.toString(),
      'type': type,
      'title': '',
      'required': false,
      'options': ['Option 1', 'Option 2']
    });
    setState(() {});
  }

  Widget _questionCard(int index) {
    final question = _questions[index];
    final optionsTypes = ['DROPDOWN', 'MULTIPLE_CHOICE', 'CHECKBOXES'];
    final typeLabel = _types.entries
        .firstWhere((entry) => entry.value == question['type'],
            orElse: () => _types.entries.first)
        .key;
    return Card(
      color: const Color(0xFFF8FAFC),
      child: Padding(
        padding: const EdgeInsets.all(10),
        child: Column(children: [
          Row(children: [
            Expanded(
                child: TextFormField(
                    key: ValueKey('q-${question['id']}'),
                    initialValue: '${question['title']}',
                    decoration: const InputDecoration(
                        labelText: 'Question / section title'),
                    onChanged: (value) => question['title'] = value)),
            IconButton(
                onPressed: () => setState(() => _questions.removeAt(index)),
                icon: const Icon(Icons.delete_outline)),
          ]),
          DropdownButtonFormField<String>(
              value: typeLabel,
              items: _types.keys
                  .map((label) =>
                      DropdownMenuItem(value: label, child: Text(label)))
                  .toList(),
              onChanged: (label) =>
                  setState(() => question['type'] = _types[label])),
          if (optionsTypes.contains(question['type']))
            TextFormField(
                initialValue: (question['options'] as List? ?? []).join('\n'),
                maxLines: 3,
                decoration:
                    const InputDecoration(labelText: 'Options (one per line)'),
                onChanged: (value) => question['options'] = value
                    .split('\n')
                    .map((item) => item.trim())
                    .where((item) => item.isNotEmpty)
                    .toList()),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Required'),
              value: question['required'] == true,
              onChanged: (value) =>
                  setState(() => question['required'] = value)),
        ]),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final classRows = widget.options['classes'] as List? ?? [];
    return AlertDialog(
      title: Text(
          widget.form == null ? 'Create digital form' : 'Edit digital form'),
      content: SizedBox(
        width: 600,
        child: SingleChildScrollView(
            child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(
              controller: _title,
              decoration: const InputDecoration(labelText: 'Form title *')),
          TextField(
              controller: _description,
              maxLines: 3,
              decoration: const InputDecoration(labelText: 'Instructions')),
          DropdownButtonFormField<String>(
              value: _category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: [
                'General',
                'Admission',
                'Feedback',
                'Consent',
                'Event',
                'Medical',
                'Leave',
                'Scholarship',
                'Survey',
                'Documents',
                'Transportation'
              ]
                  .map((item) =>
                      DropdownMenuItem(value: item, child: Text(item)))
                  .toList(),
              onChanged: (value) =>
                  setState(() => _category = value ?? 'General')),
          TextField(
              controller: _deadline,
              readOnly: true,
              decoration: const InputDecoration(
                  labelText: 'Submission deadline',
                  suffixIcon: Icon(Icons.calendar_month)),
              onTap: () async {
                final date = await showDatePicker(
                    context: context,
                    initialDate: DateTime.now().add(const Duration(days: 7)),
                    firstDate: DateTime.now(),
                    lastDate: DateTime(2100));
                if (date != null)
                  setState(() =>
                      _deadline.text = date.toIso8601String().substring(0, 10));
              }),
          const Align(
              alignment: Alignment.centerLeft,
              child: Padding(
                  padding: EdgeInsets.only(top: 16),
                  child: Text('Audience',
                      style: TextStyle(fontWeight: FontWeight.w700)))),
          Wrap(
              children: ['STUDENT', 'PARENT', 'TEACHER']
                  .map((role) => FilterChip(
                      label: Text(role[0] + role.substring(1).toLowerCase()),
                      selected: _roles.contains(role),
                      onSelected: (selected) => setState(() =>
                          selected ? _roles.add(role) : _roles.remove(role))))
                  .toList()),
          if (classRows.isNotEmpty) ...[
            const Align(
                alignment: Alignment.centerLeft,
                child: Padding(
                    padding: EdgeInsets.only(top: 12),
                    child: Text('Limit to classes (optional)',
                        style: TextStyle(fontWeight: FontWeight.w700)))),
            Wrap(
                children: classRows.map((raw) {
              final item = Map<String, dynamic>.from(raw as Map);
              final id = '${item['id']}';
              return FilterChip(
                  label: Text('${item['name']} ${item['section']}'),
                  selected: _classes.contains(id),
                  onSelected: (selected) => setState(
                      () => selected ? _classes.add(id) : _classes.remove(id)));
            }).toList()),
          ],
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Allow multiple responses'),
              value: _allowMultiple,
              onChanged: (value) => setState(() => _allowMultiple = value)),
          SwitchListTile(
              contentPadding: EdgeInsets.zero,
              title: const Text('Allow editing before deadline'),
              value: _allowEdit,
              onChanged: (value) => setState(() => _allowEdit = value)),
          const Divider(),
          for (var index = 0; index < _questions.length; index++)
            _questionCard(index),
          PopupMenuButton<String>(
              onSelected: _add,
              itemBuilder: (_) => _types.entries
                  .map((entry) =>
                      PopupMenuItem(value: entry.value, child: Text(entry.key)))
                  .toList(),
              child: OutlinedButton.icon(
                  onPressed: null,
                  icon: Icon(Icons.add),
                  label: Text('Add question'))),
        ])),
      ),
      actions: [
        TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel')),
        FilledButton(
            onPressed: () {
              if (_title.text.trim().isEmpty) return;
              Navigator.pop(context, {
                'title': _title.text.trim(),
                'description': _description.text.trim(),
                'category': _category,
                'targetRoles': _roles.toList(),
                'classRoomIds': _classes.toList(),
                'questions': _questions,
                'allowMultiple': _allowMultiple,
                'allowEdit': _allowEdit,
                'deadline': _deadline.text.isEmpty
                    ? null
                    : '${_deadline.text}T23:59:59.000Z',
              });
            },
            child: const Text('Save draft')),
      ],
    );
  }
}
