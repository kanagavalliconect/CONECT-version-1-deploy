import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import '../../data/feedback_api.dart';
import '../../../../shared/widgets/app_drawer.dart';

const _navy = Color(0xFF0F172A);
const _page = Color(0xFFF5F7FB);
const _ink = Color(0xFF172033);
const _muted = Color(0xFF64748B);
const _blue = Color(0xFF2563EB);
const _green = Color(0xFF16A34A);
const _amber = Color(0xFFF59E0B);
const _red = Color(0xFFDC2626);

class SchoolFeedbackPage extends StatefulWidget {
  final String role;
  const SchoolFeedbackPage({super.key, required this.role});
  @override
  State<SchoolFeedbackPage> createState() => _SchoolFeedbackPageState();
}

class _SchoolFeedbackPageState extends State<SchoolFeedbackPage> {
  final _api = FeedbackApi.instance;
  final _search = TextEditingController();
  final _submissionSubject = TextEditingController();
  final _submissionDescription = TextEditingController();
  final _submissionFormKey = GlobalKey<FormState>();
  final _formAnchor = GlobalKey();
  final _feedbackAnchor = GlobalKey();
  final _categoriesAnchor = GlobalKey();
  Map<String, dynamic> _stats = {};
  List<Map<String, dynamic>> _items = [];
  List<Map<String, dynamic>> _analytics = [];
  List<Map<String, dynamic>> _formRecipients = [];
  List<Map<String, dynamic>> _children = [];
  String _formRecipientRole = 'ADMIN';
  String? _formRecipientId;
  String? _selectedChildId;
  String _submissionCategory = 'Teaching and Learning';
  int _submissionRating = 0;
  bool _submissionAnonymous = false;
  bool _submittingInline = false;
  bool _loadingRecipients = false;
  bool _loading = true;
  String? _error;
  String _status = 'ALL';
  String _category = 'All categories';
  String _roleFilter = 'All roles';
  DateTimeRange? _dates;
  bool get _admin => widget.role == 'ADMIN' || widget.role == 'SUPER_ADMIN';
  bool get _teacher => widget.role == 'TEACHER';
  bool get _parent => widget.role == 'PARENT';
  String get _title => _admin
      ? 'Feedback Dashboard'
      : _teacher
          ? 'My Feedback'
          : 'My Feedback';
  @override
  void initState() {
    super.initState();
    if (_parent) _submissionCategory = 'Academic Performance';
    _load();
  }

  @override
  void dispose() {
    _search.dispose();
    _submissionSubject.dispose();
    _submissionDescription.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final values = await Future.wait([
        _api.stats(),
        _api.list(
          status: _status,
          search: _search.text,
          category: _category,
          role: _roleFilter,
          dates: _dates,
        ),
        if (_admin) _api.analytics(dates: _dates),
      ]);
      final children =
          _parent ? await _api.children() : <Map<String, dynamic>>[];
      final recipients = (!_admin && !_teacher)
          ? await _api.recipients(_formRecipientRole)
          : <Map<String, dynamic>>[];
      if (!mounted) return;
      setState(() {
        _stats = values[0] as Map<String, dynamic>;
        _items = ((values[1] as Map<String, dynamic>)['items'] as List? ?? [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
        _children = children;
        _formRecipients = recipients;
        _formRecipientId =
            recipients.isEmpty ? null : '${recipients.first['id']}';
        if (_parent && children.isNotEmpty) {
          _selectedChildId ??= '${children.first['studentId']}';
        }
        if (_admin) {
          _analytics = (values[2] as List)
              .whereType<Map>()
              .map((item) => Map<String, dynamic>.from(item))
              .toList();
        }
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  Future<void> _submit() async {
    final form = GlobalKey<FormState>();
    final subject = TextEditingController();
    final description = TextEditingController();
    var category = _parent ? 'Academic Performance' : 'Teaching and Learning';
    var rating = 0;
    var anonymous = false;
    String? childId;
    late final List<Map<String, dynamic>> children;
    late List<Map<String, dynamic>> recipients;
    try {
      children = _parent ? await _api.children() : <Map<String, dynamic>>[];
    } catch (e) {
      if (mounted) _snack('Could not load linked children: $e', error: true);
      return;
    }
    if (_parent && children.isNotEmpty) {
      childId = '${children.first['studentId']}';
    }
    if (!mounted) return;
    final recipientRoles = _admin
        ? ['TEACHER', 'STUDENT', 'PARENT']
        : _teacher
            ? ['ADMIN', 'STUDENT', 'PARENT']
            : ['ADMIN', 'TEACHER'];
    var recipientRole = recipientRoles.first;
    try {
      recipients = await _api.recipients(recipientRole);
    } catch (e) {
      if (mounted) _snack('Could not load recipients: $e', error: true);
      return;
    }
    String? recipientId =
        recipients.isEmpty ? null : '${recipients.first['id']}';
    if (!mounted) return;
    final categories = _parent
        ? [
            'Academic Performance',
            'Teaching Quality',
            'Teacher Communication',
            'Homework and Assignments',
            'Student Behaviour',
            'Transport',
            'Safety and Security',
            'School Facilities',
            'Events and Activities',
            'General Suggestions',
            'Other'
          ]
        : [
            'Teaching and Learning',
            'Classroom Facilities',
            'Library',
            'Laboratory',
            'Transport',
            'Cleanliness',
            'Canteen',
            'Sports and Activities',
            'School Events',
            'General Suggestions',
            'Other'
          ];
    final sent = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _page,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => StatefulBuilder(
          builder: (context, refresh) => Padding(
                padding: EdgeInsets.fromLTRB(
                    20, 22, 20, MediaQuery.viewInsetsOf(context).bottom + 20),
                child: Form(
                    key: form,
                    child: SingleChildScrollView(
                        child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text(
                            _parent
                                ? 'Share feedback about your child’s school'
                                : 'Share your feedback',
                            style: const TextStyle(
                                fontSize: 20,
                                fontWeight: FontWeight.w800,
                                color: _ink)),
                        const SizedBox(height: 18),
                        DropdownButtonFormField<String>(
                            initialValue: category,
                            decoration: _input('Category'),
                            items: categories
                                .map((v) =>
                                    DropdownMenuItem(value: v, child: Text(v)))
                                .toList(),
                            onChanged: (v) =>
                                refresh(() => category = v ?? category)),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          initialValue: recipientRole,
                          decoration: _input('Send feedback to'),
                          items: recipientRoles
                              .map((role) => DropdownMenuItem(
                                    value: role,
                                    child: Text(role[0] +
                                        role.substring(1).toLowerCase()),
                                  ))
                              .toList(),
                          onChanged: (role) async {
                            if (role == null) {
                              return;
                            }
                            refresh(() {
                              recipientRole = role;
                              recipients = [];
                              recipientId = null;
                            });
                            try {
                              final loaded = await _api.recipients(role);
                              if (context.mounted) {
                                refresh(() {
                                  recipients = loaded;
                                  recipientId = loaded.isEmpty
                                      ? null
                                      : '${loaded.first['id']}';
                                });
                              }
                            } catch (e) {
                              if (context.mounted) {
                                _snack('Could not load recipients: $e',
                                    error: true);
                              }
                            }
                          },
                        ),
                        const SizedBox(height: 12),
                        DropdownButtonFormField<String>(
                          key: ValueKey('modal-recipient-$recipientRole'),
                          initialValue: recipientId,
                          decoration: _input('Recipient'),
                          items: recipients
                              .map((person) => DropdownMenuItem(
                                    value: '${person['id']}',
                                    child: Text('${person['name']}'),
                                  ))
                              .toList(),
                          validator: (_) => recipientId == null
                              ? 'No ${recipientRole.toLowerCase()} available in this school'
                              : null,
                          onChanged: (value) =>
                              refresh(() => recipientId = value),
                        ),
                        if (_parent && children.length > 1) ...[
                          const SizedBox(height: 12),
                          DropdownButtonFormField<String>(
                            initialValue: childId,
                            decoration: _input('Child'),
                            items: children
                                .map((child) => DropdownMenuItem(
                                      value: '${child['studentId']}',
                                      child: Text(
                                          '${child['name']}${child['class'] == '' ? '' : ' · ${child['class']}'}'),
                                    ))
                                .toList(),
                            onChanged: (value) =>
                                refresh(() => childId = value),
                          ),
                        ],
                        const SizedBox(height: 12),
                        TextFormField(
                            controller: subject,
                            decoration: _input('Subject'),
                            maxLength: 160,
                            validator: (v) => (v?.trim().isEmpty ?? true)
                                ? 'Enter a subject'
                                : null),
                        TextFormField(
                            controller: description,
                            decoration: _input('Tell us more'),
                            minLines: 4,
                            maxLines: 7,
                            maxLength: 8000,
                            validator: (v) => (v?.trim().length ?? 0) < 8
                                ? 'Please add at least 8 characters'
                                : null),
                        const SizedBox(height: 8),
                        const Text('Rating (optional)',
                            style: TextStyle(
                                color: _muted, fontWeight: FontWeight.w600)),
                        Row(
                            children: List.generate(
                                5,
                                (i) => IconButton(
                                    onPressed: () =>
                                        refresh(() => rating = i + 1),
                                    icon: Icon(
                                        i < rating
                                            ? Icons.star_rounded
                                            : Icons.star_outline_rounded,
                                        color: _amber,
                                        size: 30)))),
                        if (!_admin)
                          CheckboxListTile(
                              contentPadding: EdgeInsets.zero,
                              value: anonymous,
                              title: const Text('Submit anonymously'),
                              subtitle: const Text(
                                  'School admins can still follow up if needed.'),
                              onChanged: (v) =>
                                  refresh(() => anonymous = v ?? false)),
                        const SizedBox(height: 8),
                        SizedBox(
                            width: double.infinity,
                            child: FilledButton(
                                onPressed: () async {
                                  if (!(form.currentState?.validate() ??
                                      false)) {
                                    return;
                                  }
                                  try {
                                    await _api.create({
                                      'category': category,
                                      'subject': subject.text.trim(),
                                      'description': description.text.trim(),
                                      'rating': rating == 0 ? null : rating,
                                      'anonymous': anonymous,
                                      'recipientId': recipientId,
                                      if (_parent && childId != null)
                                        'relatedStudentId': childId,
                                    });
                                    if (sheetContext.mounted) {
                                      Navigator.pop(sheetContext, true);
                                    }
                                  } catch (e) {
                                    if (sheetContext.mounted) {
                                      _snack('Could not submit feedback: $e',
                                          error: true);
                                    }
                                  }
                                },
                                style: FilledButton.styleFrom(
                                    backgroundColor: _navy,
                                    padding: const EdgeInsets.symmetric(
                                        vertical: 14)),
                                child: const Text('Submit Feedback'))),
                      ],
                    ))),
              )),
    );
    subject.dispose();
    description.dispose();
    if (sent == true && mounted) {
      _snack('Feedback submitted');
      _load();
    }
  }

  InputDecoration _input(String label) => InputDecoration(
      labelText: label,
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 15),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: Color(0xFFE2E8F0))),
      focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _navy, width: 1.4)),
      errorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _red)),
      focusedErrorBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _red, width: 1.4)));

  void _snack(String text, {bool error = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text(text),
        backgroundColor: error ? _red : _green,
        behavior: SnackBarBehavior.floating));
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: _page,
        drawer: const AppDrawer(),
        appBar: AppBar(
          backgroundColor: _navy,
          foregroundColor: Colors.white,
          title:
              Text(_title, style: const TextStyle(fontWeight: FontWeight.w800)),
          leading: Builder(
              builder: (context) => IconButton(
                  icon: const Icon(Icons.menu),
                  onPressed: () => Scaffold.of(context).openDrawer())),
          actions: [
            IconButton(
                tooltip: 'Notifications',
                onPressed: () => context.go('/announcements'),
                icon: const Icon(Icons.notifications_none_rounded)),
            IconButton(
                tooltip: 'Refresh feedback',
                onPressed: _load,
                icon: const Icon(Icons.refresh)),
          ],
        ),
        body: SafeArea(
          top: false,
          child: RefreshIndicator(
            color: _navy,
            onRefresh: _load,
            child: ListView(
              padding: const EdgeInsets.fromLTRB(14, 0, 14, 30),
              children: [
                const SizedBox(height: 16),
                if (_admin) ...[
                  _summary(),
                  const SizedBox(height: 10),
                  _adminInsights(),
                  const SizedBox(height: 10),
                  _adminQuickActions(),
                  const SizedBox(height: 10),
                  _adminCategories(),
                  const SizedBox(height: 10),
                  _sectionHeading('All Feedback'),
                ] else if (_teacher) ...[
                  _summary(),
                  const SizedBox(height: 12),
                  _sectionHeading('Recent Feedback',
                      action: 'Add Feedback', onAction: _submit),
                  _quickActions([
                    'View All',
                    'Filters',
                    'My Responses',
                    'History'
                  ], [
                    Icons.forum_outlined,
                    Icons.filter_alt_outlined,
                    Icons.mark_chat_read_outlined,
                    Icons.history
                  ], callbacks: [
                    _scrollToFeedback,
                    _scrollToFeedback,
                    _showResponses,
                    _scrollToFeedback
                  ]),
                ] else ...[
                  _communityActions(),
                  const SizedBox(height: 10),
                  if (_student) _studentWelcome() else _parentChildCard(),
                  const SizedBox(height: 10),
                  _submissionForm(),
                  const SizedBox(height: 10),
                  _sectionHeading(
                      _parent ? 'My Feedback' : 'My Recent Feedback',
                      action: 'View All',
                      onAction: _scrollToFeedback),
                ],
                _filters(),
                const SizedBox(height: 14),
                if (_loading)
                  const Padding(
                      padding: EdgeInsets.all(40),
                      child: Center(
                          child: CircularProgressIndicator(color: _navy)))
                else if (_error != null)
                  _errorView()
                else if (_items.isEmpty)
                  _empty()
                else
                  ..._items.map(_card),
              ],
            ),
          ),
        ),
      );

  bool get _student => widget.role == 'STUDENT';

  Widget _sectionHeading(String title,
          {String? action, VoidCallback? onAction}) =>
      Padding(
        padding: const EdgeInsets.fromLTRB(2, 4, 2, 8),
        child: Row(children: [
          Expanded(
              child: Text(title,
                  style: const TextStyle(
                      color: _ink, fontSize: 16, fontWeight: FontWeight.w800))),
          if (action != null)
            TextButton(onPressed: onAction, child: Text(action)),
        ]),
      );

  Widget _adminInsights() {
    final colors = [
      const Color(0xFF3B82F6),
      const Color(0xFF8B5CF6),
      const Color(0xFFEF4444),
      const Color(0xFFF59E0B),
      const Color(0xFF22C55E)
    ];
    final total = _analytics.fold<int>(
        0, (sum, item) => sum + ((item['count'] as num?)?.toInt() ?? 0));
    return _panel(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _sectionHeading('Feedback Insights',
          action: _dates == null ? 'This Month' : 'Clear dates',
          onAction: _setThisMonth),
      Row(children: [
        SizedBox(
            width: 142,
            height: 142,
            child: TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: 1),
                duration: const Duration(milliseconds: 700),
                curve: Curves.easeOutCubic,
                builder: (context, progress, child) => CustomPaint(
                    painter: _FeedbackDonutPainter(
                        _analytics
                            .map((e) => (e['count'] as num?)?.toDouble() ?? 0)
                            .toList(),
                        colors,
                        progress),
                    child: child),
                child: Center(
                    child: Column(mainAxisSize: MainAxisSize.min, children: [
                  Text('$total',
                      style: const TextStyle(
                          fontSize: 22,
                          fontWeight: FontWeight.w800,
                          color: _ink)),
                  const Text('Total',
                      style: TextStyle(color: _muted, fontSize: 11))
                ])))),
        const SizedBox(width: 10),
        Expanded(
            child: Column(
                children: List.generate(_analytics.take(5).length, (i) {
          final item = _analytics[i];
          final count = (item['count'] as num?)?.toInt() ?? 0;
          final percent = total == 0 ? 0 : (count * 100 / total).round();
          return Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(children: [
                Container(
                    width: 9,
                    height: 9,
                    decoration: BoxDecoration(
                        color: colors[i % colors.length],
                        shape: BoxShape.circle)),
                const SizedBox(width: 7),
                Expanded(
                    child: Text('${item['category']}',
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: _ink))),
                Text('$percent%',
                    style: const TextStyle(fontSize: 11, color: _muted))
              ]));
        }))),
      ]),
    ]));
  }

  Widget _adminQuickActions() => _panel(
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionHeading('Quick Actions'),
        _quickActions([
          'All Feedback',
          'Assign',
          'Categories',
          'Reports'
        ], [
          Icons.forum_outlined,
          Icons.person_add_alt_1,
          Icons.category_outlined,
          Icons.bar_chart
        ], callbacks: [
          _scrollToFeedback,
          _showUnassigned,
          _scrollToCategories,
          () => context.go('/admin/reports-centre')
        ]),
      ]));

  Widget _adminCategories() => _panel(
      key: _categoriesAnchor,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        _sectionHeading('Feedback Categories',
            action: 'View All', onAction: _scrollToFeedback),
        Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _analytics
                .take(4)
                .map((item) => Container(
                    width: (MediaQuery.sizeOf(context).width - 76) / 2,
                    padding: const EdgeInsets.all(12),
                    decoration: BoxDecoration(
                        color: _page, borderRadius: BorderRadius.circular(14)),
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Icon(Icons.forum_outlined,
                              color: _blue, size: 20),
                          const SizedBox(height: 8),
                          Text('${item['category']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style:
                                  const TextStyle(fontSize: 11, color: _ink)),
                          Text('${item['count']}',
                              style: const TextStyle(
                                  fontWeight: FontWeight.w800, color: _ink))
                        ])))
                .toList()),
      ]));

  Widget _communityActions() {
    final total = _stats['total'] ?? 0;
    final pending = _stats['new'] ?? 0;
    final resolved = _stats['resolved'] ?? 0;
    final tiles = _student
        ? [
            (
              'Submit Feedback',
              Icons.edit_outlined,
              const Color(0xFF2563EB),
              'form'
            ),
            ('My Feedback', Icons.receipt_long_outlined, _green, 'list'),
            ('Pending', Icons.hourglass_top_rounded, _amber, '$pending'),
            (
              'Responses Received',
              Icons.mark_chat_read_outlined,
              _green,
              '$resolved'
            )
          ]
        : [
            (
              'Submit Feedback',
              Icons.edit_outlined,
              const Color(0xFF9333EA),
              'form'
            ),
            ('My Feedback', Icons.receipt_long_outlined, _green, '$total'),
            (
              'Pending Response',
              Icons.hourglass_top_rounded,
              _amber,
              '$pending'
            ),
            ('Resolved', Icons.mark_chat_read_outlined, _green, '$resolved')
          ];
    return Row(
        children: tiles
            .map((tile) => Expanded(
                child: Padding(
                    padding: const EdgeInsets.only(right: 6),
                    child: InkWell(
                        onTap: () {
                          if (tile.$4 == 'form') {
                            _scrollToForm();
                          } else if (tile.$1.contains('Pending')) {
                            setState(() => _status = 'NEW');
                            _load();
                          } else if (tile.$1.contains('Response') ||
                              tile.$1 == 'Resolved') {
                            setState(() => _status = 'RESOLVED');
                            _load();
                          } else {
                            _scrollToFeedback();
                          }
                        },
                        borderRadius: BorderRadius.circular(14),
                        child: Container(
                            height: 105,
                            padding: const EdgeInsets.symmetric(
                                horizontal: 5, vertical: 10),
                            decoration: BoxDecoration(
                                color: Colors.white,
                                borderRadius: BorderRadius.circular(14),
                                border: Border.all(
                                    color: tile.$3.withValues(alpha: .18))),
                            child: Column(
                                mainAxisAlignment:
                                    MainAxisAlignment.spaceBetween,
                                children: [
                                  Icon(tile.$2, color: tile.$3),
                                  Text(tile.$1,
                                      textAlign: TextAlign.center,
                                      style: const TextStyle(
                                          fontSize: 10,
                                          color: _ink,
                                          fontWeight: FontWeight.w600)),
                                  Text(tile.$4 == 'form' ? '' : tile.$4,
                                      style: TextStyle(
                                          color: tile.$3,
                                          fontWeight: FontWeight.w800))
                                ]))))))
            .toList());
  }

  Widget _studentWelcome() => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: const Color(0xFFE7F1FF),
          borderRadius: BorderRadius.circular(16)),
      child: const Row(children: [
        Expanded(
            child: Text(
                'Your feedback helps us make our school better every day.',
                style: TextStyle(
                    color: _navy, fontWeight: FontWeight.w600, height: 1.35))),
        Icon(Icons.school_rounded, size: 40, color: Color(0xFF2563EB))
      ]));

  Widget _parentChildCard() => _panel(
          child: Row(children: [
        const Icon(Icons.people_alt_outlined, color: Color(0xFF9333EA)),
        const SizedBox(width: 10),
        Expanded(
            child: _children.length > 1
                ? DropdownButtonFormField<String>(
                    initialValue: _selectedChildId,
                    decoration: _input('Select Child'),
                    items: _children
                        .map((child) => DropdownMenuItem(
                            value: '${child['studentId']}',
                            child: Text(
                                '${child['name']} ${child['class'] == '' ? '' : '(${child['class']})'}')))
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _selectedChildId = value))
                : Text(
                    _children.isEmpty
                        ? 'No linked child found'
                        : 'Select Child  ·  ${_children.first['name']}',
                    style: const TextStyle(
                        color: _ink, fontWeight: FontWeight.w700)))
      ]));

  Widget _submissionForm() {
    final categories = _parent
        ? [
            'Academic Performance',
            'Teaching Quality',
            'Teacher Communication',
            'Homework and Assignments',
            'Student Behaviour',
            'Transport',
            'Safety and Security',
            'School Facilities',
            'Events and Activities',
            'General Suggestions',
            'Other'
          ]
        : [
            'Teaching and Learning',
            'Classroom Facilities',
            'Library',
            'Laboratory',
            'Transport',
            'Cleanliness',
            'Canteen',
            'Sports and Activities',
            'School Events',
            'General Suggestions',
            'Other'
          ];
    final allowedRoles = _student ? ['ADMIN', 'TEACHER'] : ['ADMIN', 'TEACHER'];
    return _panel(
        key: _formAnchor,
        child: Form(
            key: _submissionFormKey,
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              _sectionHeading('Submit New Feedback'),
              DropdownButtonFormField<String>(
                  initialValue: categories.contains(_submissionCategory)
                      ? _submissionCategory
                      : categories.first,
                  decoration: _input('Category'),
                  items: categories
                      .map((value) =>
                          DropdownMenuItem(value: value, child: Text(value)))
                      .toList(),
                  onChanged: (value) => setState(
                      () => _submissionCategory = value ?? categories.first)),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                  initialValue: _formRecipientRole,
                  decoration: _input('Send feedback to'),
                  items: allowedRoles
                      .map((role) => DropdownMenuItem(
                          value: role,
                          child: Text(
                              role == 'ADMIN' ? 'School Admin' : 'Teacher')))
                      .toList(),
                  onChanged: (role) {
                    if (role != null) _changeFormRecipientRole(role);
                  }),
              const SizedBox(height: 10),
              if (_formRecipientRole == 'TEACHER')
                _teacherRecipientField()
              else
                DropdownButtonFormField<String>(
                    key: ValueKey(
                        'recipient-$_formRecipientRole-${_formRecipients.length}'),
                    initialValue: _formRecipientId,
                    decoration: _input('School Admin').copyWith(
                        suffixIcon: _loadingRecipients
                            ? const Padding(
                                padding: EdgeInsets.all(14),
                                child: SizedBox(
                                    width: 16,
                                    height: 16,
                                    child: CircularProgressIndicator(
                                        strokeWidth: 2)))
                            : null),
                    items: _formRecipients
                        .map((person) => DropdownMenuItem(
                            value: '${person['id']}',
                            child: Text('${person['name']}')))
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _formRecipientId = value),
                    validator: (_) => _formRecipientId == null
                        ? 'No recipient available for this role'
                        : null),
              const SizedBox(height: 8),
              const Text('Rating',
                  style: TextStyle(color: _muted, fontSize: 12)),
              Row(
                  children: List.generate(
                      5,
                      (i) => IconButton(
                          onPressed: () =>
                              setState(() => _submissionRating = i + 1),
                          icon: Icon(
                              i < _submissionRating
                                  ? Icons.star_rounded
                                  : Icons.star_outline_rounded,
                              color: _amber,
                              size: 28)))),
              TextFormField(
                  controller: _submissionSubject,
                  decoration: _input('Subject'),
                  maxLength: 160,
                  validator: (value) => (value?.trim().isEmpty ?? true)
                      ? 'Enter a subject'
                      : null),
              const SizedBox(height: 8),
              TextFormField(
                  controller: _submissionDescription,
                  decoration: _input('Feedback'),
                  minLines: 3,
                  maxLines: 5,
                  maxLength: 8000,
                  validator: (value) => (value?.trim().length ?? 0) < 8
                      ? 'Please add at least 8 characters'
                      : null),
              SwitchListTile(
                  contentPadding: EdgeInsets.zero,
                  title:
                      const Text('Anonymous', style: TextStyle(fontSize: 13)),
                  value: _submissionAnonymous,
                  onChanged: (value) =>
                      setState(() => _submissionAnonymous = value)),
              SizedBox(
                  width: double.infinity,
                  child: FilledButton(
                      onPressed: _submittingInline ? null : _submitInline,
                      style: FilledButton.styleFrom(
                          backgroundColor: _parent
                              ? const Color(0xFF9333EA)
                              : const Color(0xFF2563EB),
                          padding: const EdgeInsets.symmetric(vertical: 14)),
                      child: _submittingInline
                          ? const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Text('Submit Feedback'))),
            ])));
  }

  Future<void> _changeFormRecipientRole(String role) async {
    setState(() {
      _formRecipientRole = role;
      _formRecipientId = null;
      _formRecipients = [];
      _loadingRecipients = true;
    });
    try {
      final people = await _api.recipients(role);
      if (!mounted) return;
      setState(() {
        _formRecipients = people;
        _formRecipientId = people.isEmpty ? null : '${people.first['id']}';
        _loadingRecipients = false;
      });
    } catch (e) {
      if (mounted) {
        setState(() => _loadingRecipients = false);
        _snack('Could not load recipients: $e', error: true);
      }
    }
  }

  Widget _teacherRecipientField() {
    String? selectedName;
    for (final person in _formRecipients) {
      if ('${person['id']}' == _formRecipientId) {
        selectedName = '${person['name']}';
        break;
      }
    }
    return InkWell(
      borderRadius: BorderRadius.circular(14),
      onTap: _loadingRecipients ? null : _searchTeachers,
      child: InputDecorator(
        decoration: _input('Related Teacher').copyWith(
          suffixIcon: _loadingRecipients
              ? const Padding(
                  padding: EdgeInsets.all(14),
                  child: SizedBox(
                      width: 16,
                      height: 16,
                      child: CircularProgressIndicator(strokeWidth: 2)))
              : const Icon(Icons.search_rounded),
        ),
        child: Text(
          selectedName ?? 'Search and select a teacher',
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              color: selectedName == null ? _muted : _ink,
              fontWeight:
                  selectedName == null ? FontWeight.normal : FontWeight.w600),
        ),
      ),
    );
  }

  Future<void> _searchTeachers() async {
    final search = TextEditingController();
    var query = '';
    final selected = await showModalBottomSheet<String>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _page,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(22))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (sheetContext, refresh) {
          final normalized = query.trim().toLowerCase();
          final teachers = _formRecipients.where((person) {
            final name = '${person['name'] ?? ''}'.toLowerCase();
            return normalized.isEmpty || name.contains(normalized);
          }).toList();
          return SafeArea(
            child: Padding(
              padding: EdgeInsets.fromLTRB(18, 18, 18,
                  MediaQuery.viewInsetsOf(sheetContext).bottom + 18),
              child: SizedBox(
                height: MediaQuery.sizeOf(sheetContext).height * .62,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Select Related Teacher',
                        style: TextStyle(
                            color: _ink,
                            fontSize: 18,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 14),
                    TextField(
                      controller: search,
                      autofocus: true,
                      onChanged: (value) => refresh(() => query = value),
                      decoration: _input('Search teachers').copyWith(
                        prefixIcon: const Icon(Icons.search_rounded),
                        suffixIcon: query.isEmpty
                            ? null
                            : IconButton(
                                tooltip: 'Clear search',
                                onPressed: () => refresh(() {
                                      search.clear();
                                      query = '';
                                    }),
                                icon: const Icon(Icons.close)),
                      ),
                    ),
                    const SizedBox(height: 12),
                    Expanded(
                      child: teachers.isEmpty
                          ? const Center(
                              child: Column(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                  Icon(Icons.person_search_outlined,
                                      size: 38, color: _muted),
                                  SizedBox(height: 8),
                                  Text('No teachers found',
                                      style: TextStyle(color: _muted)),
                                ]))
                          : ListView.separated(
                              itemCount: teachers.length,
                              separatorBuilder: (_, __) =>
                                  const SizedBox(height: 6),
                              itemBuilder: (context, index) {
                                final teacher = teachers[index];
                                final name = '${teacher['name'] ?? 'Teacher'}';
                                return Material(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14),
                                  child: ListTile(
                                    shape: RoundedRectangleBorder(
                                        borderRadius:
                                            BorderRadius.circular(14)),
                                    leading: CircleAvatar(
                                      backgroundColor:
                                          _blue.withValues(alpha: .1),
                                      child: Text(
                                        name.trim().isEmpty
                                            ? 'T'
                                            : name.trim()[0].toUpperCase(),
                                        style: const TextStyle(
                                            color: _blue,
                                            fontWeight: FontWeight.w700),
                                      ),
                                    ),
                                    title: Text(name,
                                        style: const TextStyle(
                                            color: _ink,
                                            fontWeight: FontWeight.w600)),
                                    subtitle: const Text('Teacher'),
                                    trailing: const Icon(
                                        Icons.chevron_right_rounded,
                                        color: _muted),
                                    onTap: () => Navigator.pop(
                                        sheetContext, '${teacher['id']}'),
                                  ),
                                );
                              },
                            ),
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
    search.dispose();
    if (selected != null && mounted) {
      setState(() => _formRecipientId = selected);
    }
  }

  Future<void> _submitInline() async {
    if (!(_submissionFormKey.currentState?.validate() ?? false)) return;
    if (_submissionRating < 1 || _submissionRating > 5) {
      _snack('Choose a rating from 1 to 5 stars', error: true);
      return;
    }
    if (_formRecipientId == null) {
      _snack('Choose a recipient before submitting', error: true);
      return;
    }
    setState(() => _submittingInline = true);
    try {
      await _api.create({
        'category': _submissionCategory,
        'subject': _submissionSubject.text.trim(),
        'description': _submissionDescription.text.trim(),
        'rating': _submissionRating == 0 ? null : _submissionRating,
        'anonymous': _submissionAnonymous,
        'recipientId': _formRecipientId,
        if (_parent && _selectedChildId != null)
          'relatedStudentId': _selectedChildId
      });
      _submissionSubject.clear();
      _submissionDescription.clear();
      setState(() {
        _submissionRating = 0;
        _submissionAnonymous = false;
      });
      _snack('Feedback submitted');
      await _load();
    } catch (e) {
      _snack('Could not submit feedback: $e', error: true);
    } finally {
      if (mounted) setState(() => _submittingInline = false);
    }
  }

  Widget _quickActions(List<String> labels, List<IconData> icons,
          {List<VoidCallback>? callbacks}) =>
      Row(
          children: List.generate(
              labels.length,
              (i) => Expanded(
                  child: Padding(
                      padding: const EdgeInsets.only(right: 6),
                      child: InkWell(
                          onTap: callbacks != null && i < callbacks.length
                              ? callbacks[i]
                              : _scrollToFeedback,
                          child: Container(
                              height: 76,
                              decoration: BoxDecoration(
                                  color: Colors.white,
                                  borderRadius: BorderRadius.circular(14)),
                              child: Column(
                                  mainAxisAlignment: MainAxisAlignment.center,
                                  children: [
                                    Icon(icons[i],
                                        color: [
                                          const Color(0xFF2563EB),
                                          _green,
                                          const Color(0xFF9333EA),
                                          _amber
                                        ][i % 4]),
                                    const SizedBox(height: 5),
                                    Text(labels[i],
                                        style: const TextStyle(
                                            fontSize: 10, color: _ink))
                                  ])))))).toList());

  Widget _filters() => KeyedSubtree(
      key: _feedbackAnchor,
      child: Column(children: [
        TextField(
            controller: _search,
            onSubmitted: (_) => _load(),
            decoration: _input('Search feedback').copyWith(
                prefixIcon: const Icon(Icons.search),
                suffixIcon: IconButton(
                    onPressed: _load, icon: const Icon(Icons.arrow_forward)))),
        const SizedBox(height: 8),
        SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: Row(
                children: ['ALL', 'NEW', 'UNDER_REVIEW', 'RESOLVED', 'REJECTED']
                    .map((status) => Padding(
                        padding: const EdgeInsets.only(right: 6),
                        child: ChoiceChip(
                            label: Text(status.replaceAll('_', ' ')),
                            selected: _status == status,
                            selectedColor: _navy,
                            labelStyle: TextStyle(
                                color: _status == status ? Colors.white : _ink,
                                fontWeight: FontWeight.w700),
                            side: BorderSide(
                                color: _status == status
                                    ? _navy
                                    : const Color(0xFFE2E8F0)),
                            onSelected: (_) {
                              setState(() => _status = status);
                              _load();
                            })))
                    .toList())),
        const SizedBox(height: 12),
        DropdownButtonFormField<String>(
            initialValue: _category,
            decoration: _input('Category'),
            items: [
              'All categories',
              'Teaching and Learning',
              'Classroom Facilities',
              'Library',
              'Laboratory',
              'Transport',
              'Cleanliness',
              'Canteen',
              'Sports and Activities',
              'School Events',
              'Academic Performance',
              'Teaching Quality',
              'Teacher Communication',
              'Homework and Assignments',
              'Student Behaviour',
              'Safety and Security',
              'School Facilities',
              'Events and Activities',
              'General Suggestions',
              'Complaints',
              'Suggestions',
              'Appreciations',
              'Other'
            ]
                .map((value) =>
                    DropdownMenuItem(value: value, child: Text(value)))
                .toList(),
            onChanged: (value) {
              setState(() => _category = value ?? 'All categories');
              _load();
            }),
        if (_admin) const SizedBox(height: 10),
        if (_admin)
          DropdownButtonFormField<String>(
              initialValue: _roleFilter,
              decoration: _input('Submitter role'),
              items: ['All roles', 'STUDENT', 'PARENT', 'TEACHER']
                  .map((value) =>
                      DropdownMenuItem(value: value, child: Text(value)))
                  .toList(),
              onChanged: (value) {
                setState(() => _roleFilter = value ?? 'All roles');
                _load();
              }),
        const SizedBox(height: 10),
        InkWell(
            borderRadius: BorderRadius.circular(14),
            onTap: () async {
              final selected = await showDateRangePicker(
                  context: context,
                  firstDate: DateTime(2020),
                  lastDate: DateTime.now(),
                  initialDateRange: _dates);
              if (selected != null && mounted) {
                setState(() => _dates = selected);
                _load();
              }
            },
            child: Container(
                height: 52,
                padding: const EdgeInsets.symmetric(horizontal: 14),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(14),
                    border: Border.all(color: const Color(0xFFE2E8F0))),
                child: Row(children: [
                  const Icon(Icons.calendar_month_outlined, color: _navy),
                  const SizedBox(width: 12),
                  Expanded(
                      child: Text(
                          _dates == null
                              ? 'Filter by date'
                              : '${_date(_dates!.start.toIso8601String())} - ${_date(_dates!.end.toIso8601String())}',
                          style: const TextStyle(
                              color: _ink, fontWeight: FontWeight.w600))),
                  if (_dates != null)
                    IconButton(
                        tooltip: 'Clear date filter',
                        onPressed: () {
                          setState(() => _dates = null);
                          _load();
                        },
                        icon: const Icon(Icons.close, size: 18)),
                ]))),
      ]));

  Widget _panel({Key? key, required Widget child}) => Container(
        key: key,
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE6EAF1)),
          boxShadow: const [
            BoxShadow(
              color: Color(0x080F172A),
              blurRadius: 14,
              offset: Offset(0, 4),
            ),
          ],
        ),
        child: child,
      );

  void _scrollToFeedback() {
    setState(() => _status = 'ALL');
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _feedbackAnchor.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(target,
            duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    });
  }

  void _scrollToCategories() {
    final target = _categoriesAnchor.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target,
          duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    }
  }

  void _showUnassigned() {
    setState(() => _status = 'NEW');
    _load();
    _snack('Choose a feedback card to review or assign');
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _feedbackAnchor.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(target,
            duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    });
  }

  void _showResponses() {
    setState(() => _status = 'UNDER_REVIEW');
    _load();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final target = _feedbackAnchor.currentContext;
      if (target != null) {
        Scrollable.ensureVisible(target,
            duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
      }
    });
  }

  void _scrollToForm() {
    final target = _formAnchor.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target,
          duration: const Duration(milliseconds: 350), curve: Curves.easeOut);
    }
  }

  void _setThisMonth() {
    if (_dates != null) {
      setState(() => _dates = null);
    } else {
      final now = DateTime.now();
      setState(() => _dates =
          DateTimeRange(start: DateTime(now.year, now.month), end: now));
    }
    _load();
  }

  Widget _summary() {
    final stats = [
      (
        _admin ? 'Total Feedback' : 'Total Feedback Received',
        _stats['total'] ?? 0,
        const Color(0xFF2563EB),
        Icons.forum_outlined
      ),
      (
        'New Feedback',
        _stats['new'] ?? 0,
        _amber,
        Icons.mark_email_unread_outlined
      ),
      (
        _admin ? 'Under Review' : 'Pending Response',
        _stats['underReview'] ?? 0,
        const Color(0xFF9333EA),
        Icons.pending_actions
      ),
      ('Resolved', _stats['resolved'] ?? 0, _green, Icons.task_alt),
    ];
    return Column(children: [
      Row(children: [
        Expanded(
            child: _metric(
                stats[0].$1, '${stats[0].$2}', stats[0].$3, stats[0].$4)),
        const SizedBox(width: 8),
        Expanded(
            child: _metric(
                stats[1].$1, '${stats[1].$2}', stats[1].$3, stats[1].$4)),
      ]),
      const SizedBox(height: 8),
      Row(children: [
        Expanded(
            child: _metric(
                stats[2].$1, '${stats[2].$2}', stats[2].$3, stats[2].$4)),
        const SizedBox(width: 8),
        Expanded(
            child: _metric(
                stats[3].$1, '${stats[3].$2}', stats[3].$3, stats[3].$4)),
      ]),
      const SizedBox(height: 8),
      _ratingMetric(),
    ]);
  }

  Widget _ratingMetric() {
    final rating = _stats['averageRating'] as num? ?? 0;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: const Color(0xFFE6EAF1)),
        boxShadow: const [
          BoxShadow(
              color: Color(0x080F172A), blurRadius: 12, offset: Offset(0, 4))
        ],
      ),
      child: Row(children: [
        CircleAvatar(
            radius: 19,
            backgroundColor: _amber.withValues(alpha: .14),
            child: const Icon(Icons.star_rounded, color: _amber, size: 21)),
        const SizedBox(width: 12),
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text('${rating.toStringAsFixed(1)} / 5',
              style: const TextStyle(
                  color: _ink, fontSize: 17, fontWeight: FontWeight.w800)),
          const Text('Average Rating',
              style: TextStyle(color: _muted, fontSize: 11)),
        ])),
        Row(
            mainAxisSize: MainAxisSize.min,
            children: List.generate(
                5,
                (index) => Icon(
                    index < rating.round()
                        ? Icons.star_rounded
                        : Icons.star_outline_rounded,
                    color: _amber,
                    size: 18))),
      ]),
    );
  }

  Widget _metric(String label, String value, Color color, IconData icon) =>
      Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(16),
              boxShadow: const [
                BoxShadow(
                    color: Color(0x080F172A),
                    blurRadius: 12,
                    offset: Offset(0, 4))
              ]),
          child: Row(children: [
            CircleAvatar(
                radius: 18,
                backgroundColor: color.withValues(alpha: .12),
                child: Icon(icon, color: color, size: 19)),
            const SizedBox(width: 10),
            Expanded(
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                  Text(value,
                      style: const TextStyle(
                          color: _ink,
                          fontSize: 17,
                          fontWeight: FontWeight.w800)),
                  Text(label,
                      style: const TextStyle(color: _muted, fontSize: 11))
                ]))
          ]));

  Widget _card(Map<String, dynamic> item) {
    final status = '${item['status'] ?? 'NEW'}';
    final priority = '${item['priority'] ?? 'NORMAL'}';
    final statusColor = status == 'RESOLVED'
        ? _green
        : status == 'REJECTED'
            ? _red
            : status == 'UNDER_REVIEW'
                ? const Color(0xFF2563EB)
                : _amber;
    final author = item['submittedBy'] as Map?;
    final recipient = item['recipient'] as Map?;
    final meta = <String>[
      '${item['category'] ?? 'General'}',
      '${author?['name'] ?? (item['anonymous'] == true ? 'Anonymous' : 'School community')}',
      if (recipient?['name'] != null) 'To: ${recipient?['name']}',
    ].join('  |  ');
    return Card(
        margin: const EdgeInsets.only(bottom: 12),
        color: Colors.white,
        elevation: 0,
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(16),
            side: const BorderSide(color: Color(0xFFE7EBF2))),
        child: InkWell(
            borderRadius: BorderRadius.circular(16),
            onTap: () => _details(item),
            child: Padding(
                padding: const EdgeInsets.all(15),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Expanded(
                            child: Text('${item['subject'] ?? ''}',
                                style: const TextStyle(
                                    color: _ink,
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800))),
                        _pill(status.replaceAll('_', ' '), statusColor)
                      ]),
                      const SizedBox(height: 6),
                      Text(meta,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _muted, fontSize: 12)),
                      const SizedBox(height: 8),
                      Text('${item['description'] ?? ''}',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: _ink, height: 1.35)),
                      const SizedBox(height: 10),
                      Row(children: [
                        if (item['rating'] != null) ...[
                          const Icon(Icons.star_rounded,
                              color: _amber, size: 17),
                          Text('${item['rating']}/5',
                              style:
                                  const TextStyle(color: _muted, fontSize: 12)),
                          const SizedBox(width: 10)
                        ],
                        _pill(
                            priority,
                            priority == 'URGENT' || priority == 'HIGH'
                                ? _red
                                : _muted),
                        const Spacer(),
                        Text(_date(item['createdAt']),
                            style: const TextStyle(color: _muted, fontSize: 11))
                      ]),
                    ]))));
  }

  Widget _pill(String text, Color color) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
          color: color.withValues(alpha: .1),
          borderRadius: BorderRadius.circular(20)),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 10, fontWeight: FontWeight.w800)));
  String _date(dynamic value) {
    final date = DateTime.tryParse('$value')?.toLocal();
    return date == null
        ? ''
        : '${date.day.toString().padLeft(2, '0')}/${date.month.toString().padLeft(2, '0')}/${date.year}';
  }

  Widget _empty() => Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: const Column(children: [
        Icon(Icons.forum_outlined, color: _muted, size: 42),
        SizedBox(height: 8),
        Text('No feedback here yet',
            style: TextStyle(color: _ink, fontWeight: FontWeight.w700)),
        Text('New feedback will appear in this list.',
            style: TextStyle(color: _muted))
      ]));
  Widget _errorView() => Column(children: [
        Text('Could not load feedback\n$_error',
            textAlign: TextAlign.center, style: const TextStyle(color: _red)),
        TextButton.icon(
            onPressed: _load,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry'))
      ]);

  Future<void> _details(Map<String, dynamic> item) async {
    final reply = TextEditingController();
    final messages =
        (item['messages'] as List? ?? []).whereType<Map>().toList();
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: _page,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (sheetContext) => Padding(
        padding: EdgeInsets.fromLTRB(
          18,
          20,
          18,
          MediaQuery.viewInsetsOf(sheetContext).bottom + 18,
        ),
        child: SizedBox(
          height: MediaQuery.sizeOf(sheetContext).height * .78,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text('${item['subject'] ?? 'Feedback'}',
                  style: const TextStyle(
                      color: _ink, fontSize: 20, fontWeight: FontWeight.w800)),
              Text('${item['category'] ?? ''} | ${item['status'] ?? ''}',
                  style: const TextStyle(color: _muted)),
              const SizedBox(height: 12),
              Expanded(
                child: ListView(
                  children: [
                    Container(
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(16)),
                      child: Text('${item['description'] ?? ''}',
                          style: const TextStyle(color: _ink, height: 1.4)),
                    ),
                    const SizedBox(height: 10),
                    ...messages.map((message) {
                      final author = message['author'] as Map?;
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14)),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('${author?['name'] ?? 'School'}',
                                style: const TextStyle(
                                    color: _navy, fontWeight: FontWeight.w700)),
                            Text('${message['body'] ?? ''}',
                                style: const TextStyle(color: _ink)),
                          ],
                        ),
                      );
                    }),
                    if (_admin)
                      ...((item['history'] as List? ?? []).whereType<Map>().map(
                            (entry) => Text(
                              '${entry['action']} · ${_date(entry['createdAt'])}',
                              style:
                                  const TextStyle(color: _muted, fontSize: 12),
                            ),
                          )),
                  ],
                ),
              ),
              if (_admin)
                Wrap(
                  spacing: 6,
                  children: ['NEW', 'UNDER_REVIEW', 'RESOLVED', 'REJECTED']
                      .map((status) => ActionChip(
                            label: Text(status.replaceAll('_', ' ')),
                            onPressed: () async {
                              try {
                                await _api.update(
                                    '${item['id']}', {'status': status});
                                if (sheetContext.mounted) {
                                  Navigator.pop(sheetContext);
                                }
                                _load();
                              } catch (e) {
                                _snack('Update failed: $e', error: true);
                              }
                            },
                          ))
                      .toList(),
                ),
              if (_admin)
                Align(
                  alignment: Alignment.centerLeft,
                  child: TextButton.icon(
                    onPressed: () async {
                      try {
                        final staff = await _api.staff();
                        if (!sheetContext.mounted) return;
                        final staffSearchController = TextEditingController();
                        var staffQuery = '';
                        final selected = await showDialog<String?>(
                          context: sheetContext,
                          builder: (dialogContext) => StatefulBuilder(
                            builder: (dialogContext, setDialogState) {
                              final query = staffQuery.trim().toLowerCase();
                              final filteredStaff = staff.where((member) {
                                final name =
                                    '${member['name'] ?? ''}'.toLowerCase();
                                final role =
                                    '${member['role'] ?? ''}'.toLowerCase();
                                return query.isEmpty ||
                                    name.contains(query) ||
                                    role.contains(query);
                              }).toList();
                              return AlertDialog(
                                title: const Text('Assign feedback'),
                                content: SizedBox(
                                  width: 380,
                                  height: 430,
                                  child: Column(
                                    children: [
                                      TextField(
                                        autofocus: true,
                                        controller: staffSearchController,
                                        onChanged: (value) => setDialogState(
                                            () => staffQuery = value),
                                        decoration:
                                            _input('Search name or role')
                                                .copyWith(
                                          prefixIcon:
                                              const Icon(Icons.search_rounded),
                                          suffixIcon: staffQuery.isEmpty
                                              ? null
                                              : IconButton(
                                                  tooltip: 'Clear search',
                                                  onPressed: () =>
                                                      setDialogState(() {
                                                        staffSearchController
                                                            .clear();
                                                        staffQuery = '';
                                                      }),
                                                  icon:
                                                      const Icon(Icons.close)),
                                        ),
                                      ),
                                      const SizedBox(height: 10),
                                      Expanded(
                                        child: ListView(
                                          children: [
                                            ListTile(
                                              leading: const CircleAvatar(
                                                backgroundColor:
                                                    Color(0xFFEFF2F7),
                                                child: Icon(Icons.person_off,
                                                    color: _muted),
                                              ),
                                              title: const Text('Unassigned'),
                                              onTap: () => Navigator.pop(
                                                  dialogContext, ''),
                                            ),
                                            if (filteredStaff.isEmpty)
                                              const Padding(
                                                padding: EdgeInsets.symmetric(
                                                    vertical: 26),
                                                child: Column(children: [
                                                  Icon(Icons.search_off_rounded,
                                                      size: 32, color: _muted),
                                                  SizedBox(height: 8),
                                                  Text('No staff found',
                                                      style: TextStyle(
                                                          color: _muted)),
                                                ]),
                                              )
                                            else
                                              ...filteredStaff.map((member) {
                                                final name =
                                                    '${member['name'] ?? 'Staff'}';
                                                final initials = name
                                                    .trim()
                                                    .split(RegExp(r'\s+'))
                                                    .where((part) =>
                                                        part.isNotEmpty)
                                                    .take(2)
                                                    .map((part) =>
                                                        part[0].toUpperCase())
                                                    .join();
                                                final current =
                                                    item['assignedTo'] as Map?;
                                                final selectedMember =
                                                    current?['id'] ==
                                                        member['id'];
                                                return ListTile(
                                                  leading: CircleAvatar(
                                                    backgroundColor: _blue
                                                        .withValues(alpha: .10),
                                                    child: Text(
                                                        initials.isEmpty
                                                            ? '?'
                                                            : initials,
                                                        style: const TextStyle(
                                                            color: _blue,
                                                            fontWeight:
                                                                FontWeight
                                                                    .w700)),
                                                  ),
                                                  title: Text(name,
                                                      style: const TextStyle(
                                                          fontWeight:
                                                              FontWeight.w600)),
                                                  subtitle: Text(
                                                      '${member['role'] ?? ''}'),
                                                  selected: selectedMember,
                                                  selectedTileColor:
                                                      const Color(0xFFF1F5F9),
                                                  shape: RoundedRectangleBorder(
                                                      borderRadius:
                                                          BorderRadius.circular(
                                                              12)),
                                                  onTap: () => Navigator.pop(
                                                      dialogContext,
                                                      '${member['id']}'),
                                                );
                                              }),
                                          ],
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                        );
                        staffSearchController.dispose();
                        if (selected == null) return;
                        await _api.update('${item['id']}', {
                          'assignedToId': selected.isEmpty ? null : selected,
                        });
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                        _load();
                      } catch (e) {
                        _snack('Assignment failed: $e', error: true);
                      }
                    },
                    icon: const Icon(Icons.person_add_alt_1),
                    label: Text(item['assignedTo'] == null
                        ? 'Assign to staff'
                        : 'Assigned to ${(item['assignedTo'] as Map)['name']}'),
                  ),
                ),
              Row(
                children: [
                  Expanded(
                      child: TextField(
                          controller: reply,
                          decoration: _input(_admin
                              ? 'Reply or internal note'
                              : 'Write a response'))),
                  IconButton.filled(
                    onPressed: () async {
                      if (reply.text.trim().isEmpty) return;
                      try {
                        await _api.reply('${item['id']}', reply.text.trim());
                        if (sheetContext.mounted) Navigator.pop(sheetContext);
                        _load();
                      } catch (e) {
                        _snack('Reply failed: $e', error: true);
                      }
                    },
                    icon: const Icon(Icons.send),
                    style: IconButton.styleFrom(backgroundColor: _navy),
                  ),
                ],
              ),
              if (_admin)
                TextButton(
                  onPressed: () async {
                    if (reply.text.trim().isEmpty) return;
                    try {
                      await _api.reply('${item['id']}', reply.text.trim(),
                          internal: true);
                      if (sheetContext.mounted) Navigator.pop(sheetContext);
                      _load();
                    } catch (e) {
                      _snack('Note failed: $e', error: true);
                    }
                  },
                  child: const Text('Add internal note'),
                ),
            ],
          ),
        ),
      ),
    );
    reply.dispose();
  }
}

class _FeedbackDonutPainter extends CustomPainter {
  final List<double> values;
  final List<Color> colors;
  final double progress;

  const _FeedbackDonutPainter(this.values, this.colors, [this.progress = 1]);

  @override
  void paint(Canvas canvas, Size size) {
    final center = Offset(size.width / 2, size.height / 2);
    final radius = math.min(size.width, size.height) / 2 - 9;
    final rect = Rect.fromCircle(center: center, radius: radius);
    final total = values.fold<double>(0, (sum, value) => sum + value);
    final base = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = 16
      ..strokeCap = StrokeCap.butt
      ..color = const Color(0xFFE8EDF5);
    canvas.drawArc(rect, 0, math.pi * 2, false, base);
    if (total <= 0) return;
    var start = -math.pi / 2;
    for (var i = 0; i < values.length; i++) {
      if (values[i] <= 0) continue;
      final sweep = math.pi * 2 * values[i] / total * progress;
      final paint = Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 16
        ..strokeCap = StrokeCap.butt
        ..color = colors[i % colors.length];
      canvas.drawArc(rect, start, sweep, false, paint);
      start += sweep;
    }
  }

  @override
  bool shouldRepaint(covariant _FeedbackDonutPainter oldDelegate) =>
      oldDelegate.values != values ||
      oldDelegate.colors != colors ||
      oldDelegate.progress != progress;
}
