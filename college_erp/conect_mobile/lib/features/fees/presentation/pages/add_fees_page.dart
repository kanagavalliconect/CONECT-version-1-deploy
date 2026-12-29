import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../student/data/models/student_model.dart';
import '../../../student/data/repositories/student_repository.dart';
import '../../data/fees_models.dart';
import '../fees_providers.dart';

// ADD FEES PAGE: loads students via StudentRepository and assigns fees
// via FeesRepository (/colleges/:id/fees/assign).

class _C {
  static const Color primary = AppColors.primary;
  static const Color primaryDark = AppColors.secondary;
  static const Color primaryLight = AppColors.surfaceAlt;
  static const Color background = Color(0xFFFAF9FC);
  static const Color surface = Color(0xFFFFFFFF);
  static const Color success = Color(0xFF16834A);
  static const Color warning = Color(0xFFF59E0B);
  static const Color textPrimary = Color(0xFF1F1420);
  static const Color textMuted = Color(0xFF6B6472);
  static const Color border = Color(0xFFECE7EE);
  static const LinearGradient gradient = LinearGradient(
    colors: [primary, primaryDark],
    begin: Alignment.topLeft,
    end: Alignment.bottomRight,
  );
}

TextStyle _ts(double size,
        [Color color = _C.textPrimary, FontWeight weight = FontWeight.w600]) =>
    TextStyle(fontSize: size, color: color, fontWeight: weight);

enum _SelMode { all, course, department, individual }

class _Student {
  final String id;
  final String name;
  final String admissionNo;
  final String course;
  final String department;
  final int? semester;
  const _Student(this.id, this.name, this.admissionNo, this.course,
      this.department, this.semester);

  factory _Student.fromModel(StudentModel m) => _Student(m.id, m.name,
      m.admissionNo, m.course ?? '', m.department ?? '', m.semester);
}

class _Installment {
  final TextEditingController nameCtrl;
  final TextEditingController amountCtrl = TextEditingController();
  DateTime? dueDate;
  _Installment(String name) : nameCtrl = TextEditingController(text: name);
  double get amount => double.tryParse(amountCtrl.text) ?? 0;
  void dispose() {
    nameCtrl.dispose();
    amountCtrl.dispose();
  }
}

// Fee categories mapped to backend FeeType enum.
const _feeCategories = {
  'Tuition Fee': 'TUITION',
  'Hostel Fee': 'HOSTEL',
  'Library Fee': 'LIBRARY',
  'Examination Fee': 'EXAM',
  'Transport Fee': 'TRANSPORT',
  'Laboratory Fee': 'OTHER',
  'Admission Fee': 'OTHER',
  'Sports Fee': 'OTHER',
  'Development Fee': 'OTHER',
  'Miscellaneous Fee': 'OTHER',
  'Custom Fee': 'OTHER',
};

class AddFeesPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AddFeesPage({super.key, this.collegeId});

  @override
  ConsumerState<AddFeesPage> createState() => _AddFeesPageState();
}

class _AddFeesPageState extends ConsumerState<AddFeesPage> {
  List<_Student> _students = [];
  bool _loadingStudents = true;
  String? _studentsError;

  String _year = '';
  String _dept = '';
  String _course = '';
  int? _semester;

  _SelMode _mode = _SelMode.all;
  final Set<String> _selectedStudents = {};
  final _studentSearch = TextEditingController();

  final _nameCtrl = TextEditingController();
  final _codeCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _amountCtrl = TextEditingController();
  final _customCategoryCtrl = TextEditingController();
  String _category = _feeCategories.keys.first;
  DateTime? _dueDate;

  bool _installmentsEnabled = false;
  String _paymentMode = 'full'; // full | installment
  final List<_Installment> _installments = [];

  bool _discountEnabled = false;
  String _discountType = 'fixed'; // fixed | percentage
  final _discountAmountCtrl = TextEditingController();
  final _discountReasonCtrl = TextEditingController();
  final _scholarshipCtrl = TextEditingController();
  bool _approvalRequired = false;

  bool _lateEnabled = false;
  String _lateType = 'fixed'; // fixed | daily
  final _lateAmountCtrl = TextEditingController();
  final _graceCtrl = TextEditingController();
  final _maxLateCtrl = TextEditingController();
  DateTime? _fineStartDate;

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  @override
  void dispose() {
    for (final c in [
      _studentSearch,
      _nameCtrl,
      _codeCtrl,
      _descCtrl,
      _amountCtrl,
      _customCategoryCtrl,
      _discountAmountCtrl,
      _discountReasonCtrl,
      _scholarshipCtrl,
      _lateAmountCtrl,
      _graceCtrl,
      _maxLateCtrl,
    ]) {
      c.dispose();
    }
    for (final i in _installments) {
      i.dispose();
    }
    super.dispose();
  }

  // ── Data ──────────────────────────────────────────────────────────────
  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  Future<void> _loadStudents() async {
    setState(() {
      _loadingStudents = true;
      _studentsError = null;
    });
    try {
      final result = await StudentRepository().listStudents(
        overrideCollegeId: _college.isEmpty ? null : _college,
        take: 1000,
      );
      if (!mounted) return;
      setState(() {
        _students = result.students.map(_Student.fromModel).toList();
        _loadingStudents = false;
        if (_students.isNotEmpty) {
          final first = _students.first;
          if (first.department.isNotEmpty) _dept = first.department;
          if (first.course.isNotEmpty) _course = first.course;
          if ((first.semester ?? 0) > 0) _semester = first.semester;
        }
        _semester ??= 1;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _studentsError = e is DioException
            ? DioClient.handleError(e).toString()
            : e.toString();
        _loadingStudents = false;
      });
    }
  }

  // ── Derived ───────────────────────────────────────────────────────────
  double get _feeAmount => double.tryParse(_amountCtrl.text) ?? 0;

  double get _discountPerStudent {
    if (!_discountEnabled) return 0;
    final v = double.tryParse(_discountAmountCtrl.text) ?? 0;
    return _discountType == 'percentage' ? _feeAmount * v / 100 : v;
  }

  double get _finalPerStudent {
    final f = _feeAmount - _discountPerStudent;
    return f < 0 ? 0 : f;
  }

  List<_Student> get _eligibleStudents {
    switch (_mode) {
      case _SelMode.all:
        return _students;
      case _SelMode.course:
        return _students.where((s) => s.course == _course).toList();
      case _SelMode.department:
        return _students.where((s) => s.department == _dept).toList();
      case _SelMode.individual:
        return _students
            .where((s) => _selectedStudents.contains(s.id))
            .toList();
    }
  }

  int get _selectedCount => _eligibleStudents.length;
  double get _total => _finalPerStudent * _selectedCount;
  double get _installmentTotal =>
      _installments.fold<double>(0, (s, e) => s + e.amount);

  // ── Helpers ───────────────────────────────────────────────────────────
  String _money(double v) {
    final digits = v.round().toString();
    final buf = StringBuffer();
    for (var i = 0; i < digits.length; i++) {
      if (i > 0 && (digits.length - i) % 3 == 0) buf.write(',');
      buf.write(digits[i]);
    }
    return '₹$buf';
  }

  String _fmtDate(DateTime? d) {
    if (d == null) return 'Select date';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
    ];
    return '${d.day.toString().padLeft(2, '0')} ${months[d.month - 1]} ${d.year}';
  }

  void _snack(String message) {
    ScaffoldMessenger.of(context)
        .showSnackBar(SnackBar(content: Text(message)));
  }

  // ── Actions ───────────────────────────────────────────────────────────
  String? _validate() {
    if (_nameCtrl.text.trim().isEmpty) return 'Enter a fee name';
    if (_feeAmount <= 0) return 'Enter a valid fee amount';
    if (_selectedCount == 0) return 'Select at least one student';
    if (_installmentsEnabled && _paymentMode == 'installment') {
      if (_installments.isEmpty) return 'Add at least one installment';
      if ((_installmentTotal - _feeAmount).abs() > 1) {
        return 'Installments must total ${_money(_feeAmount)}';
      }
    }
    if (_dueDate == null) return 'Select a due date';
    return null;
  }

  void _saveDraft() {
    _snack('Draft saved');
    Navigator.of(context).pop();
  }

  void _preview() {
    final students = _eligibleStudents;
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text('Preview Assignment',
            style: _ts(18, _C.primary, FontWeight.w800)),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            ..._summaryRows(),
            const SizedBox(height: 12),
            SizedBox(
              height: 180,
              child: students.isEmpty
                  ? Center(
                      child: Text('No students selected',
                          style: _ts(13, _C.textMuted)))
                  : ListView.builder(
                      itemCount: students.length,
                      itemBuilder: (_, i) => ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(Icons.person_rounded,
                            color: _C.primary, size: 18),
                        title: Text(students[i].name, style: _ts(13)),
                        subtitle: Text(students[i].admissionNo,
                            style: _ts(11, _C.textMuted)),
                      ),
                    ),
            ),
          ]),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Close', style: _ts(14, _C.primary, FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _assign() {
    final error = _validate();
    if (error != null) {
      _snack(error);
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title:
            Text('Assign Fees?', style: _ts(18, _C.primary, FontWeight.w800)),
        content: Text(
            'Assign "${_nameCtrl.text.trim()}" to $_selectedCount student(s) '
            'for a total of ${_money(_total)}?',
            style: _ts(13.5)),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child:
                Text('Cancel', style: _ts(14, _C.textMuted, FontWeight.w700)),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _submitAssignment();
            },
            style: FilledButton.styleFrom(
                backgroundColor: _C.primary, foregroundColor: Colors.white),
            child: const Text('Confirm'),
          ),
        ],
      ),
    );
  }

  Future<void> _submitAssignment() async {
    setState(() => _submitting = true);
    try {
      final repo = ref.read(feesRepositoryProvider);
      final seen = <String>{};
      final students = <_Student>[
        for (final s in _eligibleStudents)
          if (seen.add(s.id)) s,
      ];
      final due = _dueDate!;
      final request = AssignFeesRequest(
        feeType: _feeCategories[_category] ?? 'OTHER',
        academicYear: _year,
        semester: _semester ?? 1,
        dueDate:
            '${due.year}-${due.month.toString().padLeft(2, '0')}-${due.day.toString().padLeft(2, '0')}',
        students: [
          for (final s in students)
            AssignFeeItem(
              studentId: s.id,
              // Gross fee: the backend subtracts the discount once.
              amount: _feeAmount,
              discount: _discountEnabled ? _discountPerStudent : null,
            ),
        ],
      );
      final res = await repo.assignFees(collegeId: _college, request: request);
      if (!mounted) return;
      final created = (res['created'] as num?)?.toInt();
      final updated = (res['updated'] as num?)?.toInt();
      final assigned = (res['assigned'] as num?)?.toInt() ?? students.length;
      _snack(created != null && updated != null && updated > 0
          ? 'Fees assigned to $assigned student(s) ($created new, $updated updated)'
          : 'Fees assigned to $assigned student(s)');
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      _snack(e.toString().replaceFirst('Exception: ', ''));
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    // Academic card goes first: it sets the year, department and course.
    final sections = [
      _academicCard(),
      _studentsCard(),
      _feeInfoCard(),
      _installmentCard(),
      _discountCard(),
      _lateFeeCard(),
      _panel('Fee Assignment Summary', Icons.summarize_rounded, _summaryRows()),
    ];
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: _C.background,
          body: Column(children: [
            _header(),
            Expanded(
              child: ListView(
                padding: const EdgeInsets.fromLTRB(12, 10, 12, 20),
                children: [
                  Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: Column(children: [
                        for (final section in sections) ...[
                          section,
                          const SizedBox(height: 14),
                        ],
                      ]),
                    ),
                  ),
                ],
              ),
            ),
            SafeArea(top: false, child: _bottomBar()),
          ]),
        ),
      ),
    );
  }

  Widget _header() {
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: _C.gradient),
        padding: EdgeInsets.fromLTRB(
            4, MediaQuery.of(context).padding.top + 8, 12, 24),
        child: Row(children: [
          IconButton(
            onPressed: () => Navigator.of(context).maybePop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const Icon(Icons.add_circle_rounded, size: 32, color: Colors.white),
          const SizedBox(width: 10),
          Container(width: 1, height: 34, color: Colors.white38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Add Fees',
                    style: _ts(18, Colors.white, FontWeight.w800)),
                Text('Create and assign fees to students',
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: _ts(12, Colors.white)),
              ],
            ),
          ),
        ]),
      ),
    );
  }

  /// Dashboard-style panel with a gradient title bar and optional switch.
  Widget _panel(String title, IconData icon, List<Widget> children,
      {bool? toggled, ValueChanged<bool>? onToggle}) {
    return Container(
      width: double.infinity,
      clipBehavior: Clip.antiAlias,
      decoration: BoxDecoration(
        color: _C.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: _C.primary.withOpacity(0.10),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      ),
      child: Column(children: [
        Container(
          height: 44,
          padding: const EdgeInsets.symmetric(horizontal: 14),
          decoration: const BoxDecoration(gradient: _C.gradient),
          child: Row(children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 10),
            Expanded(
              child: Text(title,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: _ts(14, Colors.white, FontWeight.w800)),
            ),
            if (toggled != null)
              Switch(
                value: toggled,
                activeColor: Colors.white,
                onChanged: onToggle,
              ),
          ]),
        ),
        if (children.isNotEmpty)
          Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: children),
          ),
      ]),
    );
  }

  Widget _academicCard() {
    final filters = ref.watch(feesFiltersProvider(_college)).maybeWhen(
          data: (f) => f,
          orElse: () => FeesFilters.empty,
        );
    final years = filters.academicYears;
    final departments = filters.departments;
    final courses = filters.courses;
    final semesters = filters.semesters.map((s) => s.value).toList();

    // Prefer the academic year selected on the Dashboard.
    final sharedYear = ref.watch(feesAcademicYearProvider);
    if (sharedYear != null && years.contains(sharedYear)) {
      _year = sharedYear;
    } else if (years.isNotEmpty && !years.contains(_year)) {
      _year = years.first;
    }
    if (departments.isNotEmpty && !departments.contains(_dept)) {
      _dept = departments.first;
    }
    if (courses.isNotEmpty && !courses.contains(_course)) {
      _course = courses.first;
    }
    if (semesters.isNotEmpty && !semesters.contains(_semester)) {
      _semester = semesters.first;
    }

    return _panel('Academic Details', Icons.menu_book_rounded, [
      _row2(
        _drop<String>('Academic Year', Icons.calendar_today_rounded, _year,
            years, (v) => v, (v) {
          setState(() => _year = v);
          ref.read(feesAcademicYearProvider.notifier).state = v;
        }),
        _drop<String>('Department', Icons.account_tree_rounded, _dept,
            departments, (v) => v, (v) {
          setState(() {
            _dept = v;
            _course = courses.isNotEmpty ? courses.first : '';
          });
        }),
      ),
      const SizedBox(height: 12),
      _row2(
        _drop<String>('Course / Program', Icons.school_rounded, _course,
            courses, (v) => v, (v) => setState(() => _course = v)),
        _drop<int>('Semester', Icons.event_rounded, _semester, semesters,
            (n) => 'Semester $n', (n) => setState(() => _semester = n)),
      ),
    ]);
  }

  Widget _studentsCard() {
    return _panel('Select Students', Icons.groups_rounded, [
      _row2(
        _selTile(_SelMode.all, 'All Students', 'Entire College',
            Icons.public_rounded),
        _selTile(_SelMode.course, 'Course-wise', 'Selected Course',
            Icons.school_rounded),
      ),
      const SizedBox(height: 10),
      _row2(
        _selTile(_SelMode.department, 'Department-wise', 'Selected Department',
            Icons.account_tree_rounded),
        _selTile(_SelMode.individual, 'Individual', 'Specific Students',
            Icons.person_search_rounded),
      ),
      const SizedBox(height: 14),
      if (_mode == _SelMode.individual) ...[
        TextField(
          controller: _studentSearch,
          onChanged: (_) => setState(() {}),
          decoration: _decoration(
              hint: 'Search name or admission no.', icon: Icons.search_rounded),
        ),
        const SizedBox(height: 8),
        SizedBox(height: 200, child: _studentCheckList()),
      ] else
        _selectionSummary(),
    ]);
  }

  Widget _studentCheckList() {
    if (_loadingStudents) {
      return const Center(child: CircularProgressIndicator(color: _C.primary));
    }
    if (_studentsError != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text(_studentsError!,
              textAlign: TextAlign.center, style: _ts(12, _C.textMuted)),
          TextButton(
            onPressed: _loadStudents,
            child: Text('Retry', style: _ts(14, _C.primary, FontWeight.w700)),
          ),
        ]),
      );
    }
    final q = _studentSearch.text.trim().toLowerCase();
    final list = _students
        .where((s) =>
            (q.isEmpty ||
                s.name.toLowerCase().contains(q) ||
                s.admissionNo.toLowerCase().contains(q)) &&
            (_dept.isEmpty || s.department == _dept))
        .toList();
    if (list.isEmpty) {
      return Center(
          child: Text('No students found', style: _ts(13, _C.textMuted)));
    }
    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (_, i) {
        final s = list[i];
        return CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          activeColor: _C.primary,
          value: _selectedStudents.contains(s.id),
          onChanged: (v) => setState(() {
            if (v == true) {
              _selectedStudents.add(s.id);
            } else {
              _selectedStudents.remove(s.id);
            }
          }),
          title: Text(s.name, style: _ts(13.5)),
          subtitle: Text('${s.admissionNo} · ${s.course}',
              style: _ts(11, _C.textMuted)),
        );
      },
    );
  }

  Widget _selectionSummary() {
    final students = _eligibleStudents;
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _C.primaryLight,
        borderRadius: BorderRadius.circular(14),
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text('${students.length} student(s) selected',
            style: _ts(14, _C.primary, FontWeight.w800)),
        if (students.isNotEmpty) ...[
          const SizedBox(height: 8),
          Text(students.take(3).map((s) => s.name).join(', '),
              style: _ts(12, _C.textMuted)),
          if (students.length > 3)
            Text('+${students.length - 3} more',
                style: _ts(12, _C.primary, FontWeight.w700)),
        ],
      ]),
    );
  }

  Widget _feeInfoCard() {
    return _panel('Fee Information', Icons.receipt_long_rounded, [
      _input('Fee Name', _nameCtrl,
          icon: Icons.title_rounded, hint: 'e.g. Tuition Fee'),
      const SizedBox(height: 12),
      _drop<String>(
          'Fee Category',
          Icons.category_rounded,
          _category,
          _feeCategories.keys.toList(),
          (v) => v,
          (v) => setState(() => _category = v)),
      if (_category == 'Custom Fee') ...[
        const SizedBox(height: 12),
        _input('Custom Category Name', _customCategoryCtrl,
            icon: Icons.edit_rounded, hint: 'Enter custom category'),
      ],
      const SizedBox(height: 12),
      _row2(
        _input('Fee Code', _codeCtrl,
            icon: Icons.qr_code_rounded, hint: 'e.g. TU2026'),
        _input('Fee Amount (₹)', _amountCtrl,
            icon: Icons.currency_rupee_rounded,
            hint: '0',
            number: true,
            refresh: true),
      ),
      const SizedBox(height: 12),
      _input('Description', _descCtrl, hint: 'Optional notes', lines: 3),
      const SizedBox(height: 12),
      _date('Due Date', _dueDate, (d) => _dueDate = d),
    ]);
  }

  Widget _installmentCard() {
    final remaining = _feeAmount - _installmentTotal;
    return _panel(
      'Installment Configuration',
      Icons.splitscreen_rounded,
      [
        if (_installmentsEnabled) ...[
          _segmented(
            const ['Full', 'Installment'],
            _paymentMode == 'full' ? 'Full' : 'Installment',
            (v) => setState(
                () => _paymentMode = v == 'Full' ? 'full' : 'installment'),
          ),
          const SizedBox(height: 14),
          if (_paymentMode == 'installment') ...[
            for (var i = 0; i < _installments.length; i++) _installmentRow(i),
            OutlinedButton.icon(
              onPressed: () => setState(() => _installments.add(
                  _Installment('Installment ${_installments.length + 1}'))),
              icon: const Icon(Icons.add_rounded, size: 18),
              label: const Text('Add Installment'),
              style: OutlinedButton.styleFrom(
                foregroundColor: _C.primary,
                side: const BorderSide(color: _C.primary),
              ),
            ),
            const SizedBox(height: 10),
            Row(children: [
              Expanded(
                  child: Text('Remaining to allocate',
                      style: _ts(12.5, _C.textMuted))),
              Text(_money(remaining),
                  style: _ts(
                      13.5,
                      remaining.abs() > 1 ? _C.warning : _C.success,
                      FontWeight.w800)),
            ]),
          ] else
            Text('Full payment (no installments)',
                style: _ts(12.5, _C.textMuted)),
        ],
      ],
      toggled: _installmentsEnabled,
      onToggle: (v) => setState(() => _installmentsEnabled = v),
    );
  }

  Widget _installmentRow(int index) {
    final inst = _installments[index];
    return Container(
      key: ObjectKey(inst),
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _C.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _C.border),
      ),
      child: Column(children: [
        Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
          Expanded(child: _input('Installment name', inst.nameCtrl)),
          IconButton(
            onPressed: () {
              setState(() => _installments.removeAt(index));
              WidgetsBinding.instance
                  .addPostFrameCallback((_) => inst.dispose());
            },
            icon:
                const Icon(Icons.delete_outline_rounded, color: _C.warning),
          ),
        ]),
        const SizedBox(height: 8),
        _row2(
          _input('Amount (₹)', inst.amountCtrl, number: true, refresh: true),
          _date('Due date', inst.dueDate, (d) => inst.dueDate = d),
        ),
      ]),
    );
  }

  Widget _discountCard() {
    return _panel(
      'Discount & Scholarship',
      Icons.local_offer_rounded,
      [
        if (_discountEnabled) ...[
          _segmented(
            const ['Fixed Amount', 'Percentage'],
            _discountType == 'fixed' ? 'Fixed Amount' : 'Percentage',
            (v) => setState(() => _discountType =
                v == 'Fixed Amount' ? 'fixed' : 'percentage'),
          ),
          const SizedBox(height: 12),
          _row2(
            _input('Discount Amount', _discountAmountCtrl,
                icon: Icons.confirmation_number_rounded,
                hint: _discountType == 'percentage' ? '%' : '₹',
                number: true,
                refresh: true),
            _input('Scholarship (optional)', _scholarshipCtrl,
                icon: Icons.emoji_events_rounded, hint: 'e.g. Merit'),
          ),
          const SizedBox(height: 12),
          _input('Reason for Discount', _discountReasonCtrl,
              hint: 'Optional', lines: 3),
          const SizedBox(height: 8),
          Row(children: [
            Expanded(child: Text('Approval required', style: _ts(13))),
            Switch(
              value: _approvalRequired,
              activeColor: _C.primary,
              onChanged: (v) => setState(() => _approvalRequired = v),
            ),
          ]),
        ],
      ],
      toggled: _discountEnabled,
      onToggle: (v) => setState(() => _discountEnabled = v),
    );
  }

  Widget _lateFeeCard() {
    return _panel(
      'Late Fee Configuration',
      Icons.timer_rounded,
      [
        if (_lateEnabled) ...[
          _segmented(
            const ['Fixed Amount', 'Daily'],
            _lateType == 'fixed' ? 'Fixed Amount' : 'Daily',
            (v) => setState(
                () => _lateType = v == 'Fixed Amount' ? 'fixed' : 'daily'),
          ),
          const SizedBox(height: 12),
          _row2(
            _input('Late Fee Amount', _lateAmountCtrl,
                icon: Icons.currency_rupee_rounded, hint: '₹', number: true),
            _input('Grace Period (Days)', _graceCtrl,
                icon: Icons.calendar_month_rounded, hint: '0', number: true),
          ),
          const SizedBox(height: 12),
          _row2(
            _input('Maximum Late Fee', _maxLateCtrl,
                icon: Icons.money_off_rounded, hint: '₹', number: true),
            _date('Fine Start Date', _fineStartDate,
                (d) => _fineStartDate = d),
          ),
        ],
      ],
      toggled: _lateEnabled,
      onToggle: (v) => setState(() => _lateEnabled = v),
    );
  }

  List<Widget> _summaryRows() => [
        _summaryRow('Selected Students', '$_selectedCount'),
        _summaryRow('Fee Per Student', _money(_feeAmount)),
        _summaryRow('Discount Per Student', _money(_discountPerStudent)),
        _summaryRow('Final Fee Per Student', _money(_finalPerStudent)),
        const Divider(color: _C.border, height: 18),
        _summaryRow('Total Assigned Amount', _money(_total), bold: true),
      ];

  Widget _summaryRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(children: [
        Expanded(
            child: Text(label,
                style: _ts(13, _C.textPrimary,
                    bold ? FontWeight.w800 : FontWeight.w600))),
        Text(value,
            style: _ts(bold ? 16 : 13.5, _C.primary, FontWeight.w800)),
      ]),
    );
  }

  Widget _bottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: const BoxDecoration(
        color: _C.surface,
        border: Border(top: BorderSide(color: _C.border)),
      ),
      child: Row(children: [
        Expanded(
            child: _barButton('Save Draft', Icons.save_alt_rounded, _C.surface,
                _C.primary, _saveDraft)),
        const SizedBox(width: 10),
        Expanded(
            child: _barButton('Preview', Icons.visibility_rounded,
                _C.primaryLight, _C.primary, _preview)),
        const SizedBox(width: 10),
        Expanded(
          child: _barButton(
              _submitting ? 'Assigning...' : 'Assign',
              Icons.check_circle_rounded,
              _C.primary,
              Colors.white,
              _submitting ? null : _assign),
        ),
      ]),
    );
  }

  Widget _barButton(String label, IconData icon, Color bg, Color fg,
      VoidCallback? onTap) {
    return Material(
      color: bg,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(14),
        side: BorderSide(color: _C.primary.withOpacity(0.35)),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(14),
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            Icon(icon, color: fg, size: 20),
            const SizedBox(height: 4),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _ts(11.5, fg, FontWeight.w800)),
          ]),
        ),
      ),
    );
  }

  // ── Reusable fields ───────────────────────────────────────────────────
  Widget _row2(Widget a, Widget b) {
    return Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Expanded(child: a),
      const SizedBox(width: 10),
      Expanded(child: b),
    ]);
  }

  Widget _labelled(String label, Widget field) {
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: _ts(12.5, _C.textMuted, FontWeight.w700)),
      const SizedBox(height: 6),
      field,
    ]);
  }

  InputDecoration _decoration({String? hint, IconData? icon}) {
    OutlineInputBorder line(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: c),
        );
    return InputDecoration(
      hintText: hint,
      prefixIcon:
          icon == null ? null : Icon(icon, color: _C.primary, size: 20),
      filled: true,
      fillColor: _C.surface,
      contentPadding:
          const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
      border: line(_C.border),
      enabledBorder: line(_C.border),
      focusedBorder: line(_C.primary),
    );
  }

  Widget _input(String label, TextEditingController ctrl,
      {IconData? icon,
      String? hint,
      bool number = false,
      bool refresh = false,
      int lines = 1}) {
    return _labelled(
      label,
      TextField(
        controller: ctrl,
        keyboardType: number ? TextInputType.number : null,
        minLines: lines,
        maxLines: lines,
        onChanged: refresh ? (_) => setState(() {}) : null,
        decoration: _decoration(hint: hint, icon: icon),
      ),
    );
  }

  Widget _drop<T>(String label, IconData icon, T? value, List<T> items,
      String Function(T) text, ValueChanged<T> onChanged) {
    return _labelled(
      label,
      DropdownButtonFormField<T>(
        value: items.contains(value)
            ? value
            : (items.isEmpty ? null : items.first),
        isExpanded: true,
        icon: const Icon(Icons.expand_more_rounded, color: _C.primary),
        style: _ts(13.5, _C.textPrimary, FontWeight.w700),
        decoration: _decoration(icon: icon),
        items: [
          for (final e in items)
            DropdownMenuItem<T>(
              value: e,
              child: Text(text(e),
                  maxLines: 1, overflow: TextOverflow.ellipsis),
            ),
        ],
        onChanged: items.isEmpty
            ? null
            : (v) {
                if (v != null) onChanged(v);
              },
      ),
    );
  }

  Widget _date(
      String label, DateTime? value, ValueChanged<DateTime> onPicked) {
    return _labelled(
      label,
      InkWell(
        borderRadius: BorderRadius.circular(12),
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: value ?? DateTime.now(),
            firstDate: DateTime.now().subtract(const Duration(days: 365)),
            lastDate: DateTime.now().add(const Duration(days: 730)),
          );
          if (picked != null && mounted) setState(() => onPicked(picked));
        },
        child: InputDecorator(
          decoration: _decoration(icon: Icons.event_rounded),
          child: Text(_fmtDate(value),
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: _ts(13, value == null ? _C.textMuted : _C.textPrimary)),
        ),
      ),
    );
  }

  Widget _segmented(List<String> labels, String selected,
      ValueChanged<String> onChanged) {
    return Container(
      padding: const EdgeInsets.all(4),
      decoration: BoxDecoration(
        color: _C.primaryLight,
        borderRadius: BorderRadius.circular(12),
      ),
      child: Row(children: [
        for (final l in labels)
          Expanded(
            child: InkWell(
              onTap: () => onChanged(l),
              borderRadius: BorderRadius.circular(8),
              child: Container(
                padding: const EdgeInsets.symmetric(vertical: 9),
                alignment: Alignment.center,
                decoration: BoxDecoration(
                  color: l == selected ? _C.primary : Colors.transparent,
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Text(l,
                    style: _ts(12, l == selected ? Colors.white : _C.primary,
                        FontWeight.w700)),
              ),
            ),
          ),
      ]),
    );
  }

  /// Same look as the dashboard's quick-action tiles.
  Widget _selTile(
      _SelMode mode, String title, String subtitle, IconData icon) {
    final selected = _mode == mode;
    return Material(
      color: selected ? _C.primary : _C.primary.withOpacity(0.07),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        onTap: () => setState(() => _mode = mode),
        borderRadius: BorderRadius.circular(14),
        child: Container(
          width: double.infinity,
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(children: [
            Icon(icon, color: selected ? Colors.white : _C.primary, size: 28),
            const SizedBox(height: 6),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _ts(12, selected ? Colors.white : _C.textPrimary,
                    FontWeight.w700)),
            Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: _ts(10.5, selected ? Colors.white70 : _C.textMuted)),
          ]),
        ),
      ),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - 8)
    ..quadraticBezierTo(s.width * .45, s.height + 4, s.width * .75, s.height - 3)
    ..quadraticBezierTo(s.width * .9, s.height - 7, s.width, s.height - 18)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}