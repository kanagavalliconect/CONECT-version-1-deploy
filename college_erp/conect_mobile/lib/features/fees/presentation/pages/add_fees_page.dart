import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../student/data/models/student_model.dart';
import '../../../student/data/repositories/student_repository.dart';
import '../../data/fees_models.dart';
import '../fees_providers.dart';

// ═══════════════════════════════════════════════════════════════════════════
//  ADD FEES PAGE — real data. Loads students via StudentRepository and
//  assigns fees via FeesRepository (/colleges/:id/fees/assign).
// ═══════════════════════════════════════════════════════════════════════════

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

enum _SelMode { all, course, department, individual }

class _Student {
  final String id; // real student id (cuid)
  final String name;
  final String admissionNo;
  final String course;
  final String department;
  final int? semester;
  const _Student(this.id, this.name, this.admissionNo, this.course,
      this.department, this.semester);

  factory _Student.fromModel(StudentModel m) => _Student(
        m.id,
        m.name,
        m.admissionNo,
        m.course ?? '',
        m.department ?? '',
        m.semester,
      );
}

class _Installment {
  final TextEditingController nameCtrl;
  final TextEditingController amountCtrl;
  DateTime? dueDate;
  _Installment({String name = '', String amount = ''})
      : nameCtrl = TextEditingController(text: name),
        amountCtrl = TextEditingController(text: amount);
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
  // Real students loaded from backend.
  List<_Student> _students = [];
  bool _loadingStudents = true;
  String? _studentsError;

  // Academic — populated from real student data after load.
  String _year = '';
  String _dept = '';
  String _course = '';
  int? _semester;

  // Student selection
  _SelMode _mode = _SelMode.all;
  final Set<String> _selectedStudents = {}; // by student.id
  final TextEditingController _studentSearch = TextEditingController();

  // Fee info
  final TextEditingController _nameCtrl = TextEditingController();
  final TextEditingController _codeCtrl = TextEditingController();
  final TextEditingController _descCtrl = TextEditingController();
  final TextEditingController _amountCtrl = TextEditingController();
  final TextEditingController _customCategoryCtrl = TextEditingController();
  String _category = _feeCategories.keys.first;
  DateTime? _dueDate;

  // Installments
  bool _installmentsEnabled = false;
  String _paymentMode = 'full'; // full | installment
  final List<_Installment> _installments = [];

  // Discount
  bool _discountEnabled = false;
  String _discountType = 'fixed'; // fixed | percentage
  final TextEditingController _discountAmountCtrl = TextEditingController();
  final TextEditingController _discountReasonCtrl = TextEditingController();
  final TextEditingController _scholarshipCtrl = TextEditingController();
  bool _approvalRequired = false;

  // Late fee
  bool _lateEnabled = false;
  String _lateType = 'fixed'; // fixed | daily
  final TextEditingController _lateAmountCtrl = TextEditingController();
  final TextEditingController _graceCtrl = TextEditingController();
  final TextEditingController _maxLateCtrl = TextEditingController();
  DateTime? _fineStartDate;

  bool _submitting = false;

  @override
  void initState() {
    super.initState();
    _loadStudents();
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  Future<void> _loadStudents() async {
    setState(() {
      _loadingStudents = true;
      _studentsError = null;
    });
    try {
      final repo = StudentRepository();
      final result = await repo.listStudents(
        overrideCollegeId: _college.isEmpty ? null : _college,
        take: 1000,
      );
      if (!mounted) return;
      setState(() {
        _students = result.students.map(_Student.fromModel).toList();
        _loadingStudents = false;
        _initAcademicDefaults();
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _studentsError =
            e is DioException ? DioClient.handleError(e).toString() : e.toString();
        _loadingStudents = false;
      });
    }
  }

  @override
  void dispose() {
    _studentSearch.dispose();
    _nameCtrl.dispose();
    _codeCtrl.dispose();
    _descCtrl.dispose();
    _amountCtrl.dispose();
    _customCategoryCtrl.dispose();
    _discountAmountCtrl.dispose();
    _discountReasonCtrl.dispose();
    _scholarshipCtrl.dispose();
    _lateAmountCtrl.dispose();
    _graceCtrl.dispose();
    _maxLateCtrl.dispose();
    for (final i in _installments) {
      i.dispose();
    }
    super.dispose();
  }

  void _initAcademicDefaults() {
    // Prefill from first student as a fallback; _academicCard() will
    // override with catalog data from feesFiltersProvider.
    if (_students.isNotEmpty) {
      final first = _students.first;
      if (first.department.isNotEmpty) _dept = first.department;
      if (first.course.isNotEmpty) _course = first.course;
      if (first.semester != null && first.semester! > 0) _semester = first.semester;
    }
    _semester ??= 1;
  }

  // ── Derived ───────────────────────────────────────────────────────────
  double get _feeAmount => double.tryParse(_amountCtrl.text) ?? 0;

  double get _discountPerStudent {
    if (!_discountEnabled) return 0;
    final v = double.tryParse(_discountAmountCtrl.text) ?? 0;
    if (_discountType == 'percentage') return _feeAmount * v / 100;
    return v;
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

  Future<void> _pickDate({required bool isDue}) async {
    final picked = await showDatePicker(
      context: context,
      initialDate: isDue
          ? (_dueDate ?? DateTime.now())
          : (_fineStartDate ?? DateTime.now()),
      firstDate: DateTime.now().subtract(const Duration(days: 365)),
      lastDate: DateTime.now().add(const Duration(days: 730)),
    );
    if (picked == null) return;
    setState(() {
      if (isDue) {
        _dueDate = picked;
      } else {
        _fineStartDate = picked;
      }
    });
  }

  void _addInstallment() {
    setState(() {
      _installments.add(_Installment(
        name: 'Installment ${_installments.length + 1}',
        amount: '',
      ));
    });
  }

  // ── Validation / actions ──────────────────────────────────────────────
  String? _validate() {
    if (_nameCtrl.text.trim().isEmpty) return 'Enter a fee name';
    if (_feeAmount <= 0) return 'Enter a valid fee amount';
    if (_selectedCount == 0) return 'Select at least one student';
    if (_installmentsEnabled && _paymentMode == 'installment') {
      if (_installments.isEmpty) return 'Add at least one installment';
      final diff = (_installmentTotal - _feeAmount).abs();
      if (diff > 1) {
        return 'Installments must total ${_money(_feeAmount)}';
      }
    }
    return null;
  }

  void _saveDraft() {
    ScaffoldMessenger.of(context).showSnackBar(
      const SnackBar(content: Text('Draft saved')),
    );
    Navigator.of(context).pop();
  }

  void _preview() {
    final rows = <Widget>[
      _summaryRow('Selected Students', '$_selectedCount'),
      _summaryRow('Fee Per Student', _money(_feeAmount)),
      _summaryRow('Discount Per Student', _money(_discountPerStudent)),
      _summaryRow('Final Fee Per Student', _money(_finalPerStudent)),
      _summaryRow('Total Assigned Amount', _money(_total), bold: true),
    ];
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Preview Assignment',
            style: TextStyle(fontWeight: FontWeight.w800, color: _C.primary)),
        content: SizedBox(
          width: double.maxFinite,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ...rows,
              const SizedBox(height: 12),
              const Text('Students',
                  style: TextStyle(
                      fontWeight: FontWeight.w800, color: _C.textPrimary)),
              const SizedBox(height: 6),
              SizedBox(
                height: 180,
                child: _eligibleStudents.isEmpty
                    ? const Center(
                        child: Text('No students selected',
                            style: TextStyle(color: _C.textMuted)))
                    : ListView.builder(
                        itemCount: _eligibleStudents.length,
                        itemBuilder: (_, i) {
                          final s = _eligibleStudents[i];
                          return ListTile(
                            dense: true,
                            contentPadding: EdgeInsets.zero,
                            leading: const Icon(Icons.person_rounded,
                                color: _C.primary, size: 18),
                            title: Text(s.name,
                                style: const TextStyle(
                                    fontSize: 13,
                                    fontWeight: FontWeight.w600)),
                            subtitle: Text(s.admissionNo,
                                style: const TextStyle(
                                    fontSize: 11, color: _C.textMuted)),
                          );
                        },
                      ),
              ),
            ],
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Close',
                style: TextStyle(
                    color: _C.primary, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _assign() {
    final error = _validate();
    if (error != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(error)),
      );
      return;
    }
    if (_dueDate == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Select a due date')),
      );
      return;
    }
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Assign Fees?',
            style: TextStyle(fontWeight: FontWeight.w800, color: _C.primary)),
        content: Text(
          'Assign "${_nameCtrl.text.trim()}" to $_selectedCount student(s) '
          'for a total of ${_money(_total)}?',
          style: const TextStyle(fontSize: 13.5, color: _C.textPrimary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel',
                style: TextStyle(
                    color: _C.textMuted, fontWeight: FontWeight.w700)),
          ),
          FilledButton(
            onPressed: () {
              Navigator.of(ctx).pop();
              _submitAssignment();
            },
            style: FilledButton.styleFrom(
                backgroundColor: _C.primary,
                foregroundColor: Colors.white),
            child: const Text('Confirm',
                style: TextStyle(fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
  }

  Future<void> _submitAssignment() async {
    setState(() => _submitting = true);
    try {
      final repo = ref.read(feesRepositoryProvider);
      // De-duplicate by id so a course/department selection can never collapse.
      final seen = <String>{};
      final students = <_Student>[
        for (final s in _eligibleStudents)
          if (seen.add(s.id)) s,
      ];
      final dueDate = _dueDate!;
      final request = AssignFeesRequest(
        feeType: _feeCategories[_category] ?? 'OTHER',
        academicYear: _year,
        semester: _semester ?? 1,
        dueDate:
            '${dueDate.year}-${dueDate.month.toString().padLeft(2, '0')}-${dueDate.day.toString().padLeft(2, '0')}',
        students: [
          for (final s in students)
            AssignFeeItem(
              studentId: s.id,
              // Send the GROSS fee; the backend subtracts the discount once.
              // (Sending the net amount here would double-subtract the discount.)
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
      final msg = (created != null && updated != null)
          ? (updated > 0
              ? 'Fees assigned to $assigned student(s) ($created new, $updated updated)'
              : 'Fees assigned to $assigned student(s)')
          : 'Fees assigned to $assigned student(s)';
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(msg)),
      );
      Navigator.of(context).pop();
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.toString().replaceFirst('Exception: ', ''))),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  // ── Build ─────────────────────────────────────────────────────────────
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _C.background,
      body: SafeArea(
        child: Column(
          children: [
            _header(),
            Expanded(
              child: ListView(
                padding: EdgeInsets.fromLTRB(
                  16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
                ),
                children: [
                  _academicCard(),
                  const SizedBox(height: 16),
                  _studentsCard(),
                  const SizedBox(height: 16),
                  _feeInfoCard(),
                  const SizedBox(height: 16),
                  _installmentCard(),
                  const SizedBox(height: 16),
                  _discountCard(),
                  const SizedBox(height: 16),
                  _lateFeeCard(),
                  const SizedBox(height: 16),
                  _summaryCard(),
                ],
              ),
            ),
            SafeArea(
              top: false,
              bottom: true,
              child: _bottomBar(),
            ),
          ],
        ),
      ),
    );
  }

  Widget _header() {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.fromLTRB(8, 10, 16, 18),
      decoration: BoxDecoration(
        gradient: _C.gradient,
        borderRadius: const BorderRadius.vertical(bottom: Radius.circular(24)),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Row(
        children: [
          IconButton(
            onPressed: () => Navigator.of(context).pop(),
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          ),
          const SizedBox(width: 4),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: const [
                Text('Add Fees',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 20,
                        fontWeight: FontWeight.w900)),
                SizedBox(height: 3),
                Text('Create and Assign Fees to Students',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 12.5,
                        fontWeight: FontWeight.w600)),
              ],
            ),
          ),
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.16),
              shape: BoxShape.circle,
            ),
            child: const Icon(Icons.school_rounded,
                color: Colors.white, size: 24),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _C.surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _C.border),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.05),
            blurRadius: 14,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: child,
    );
  }

  Widget _cardTitle(String title, IconData icon) {
    return Row(
      children: [
        Container(
          width: 32,
          height: 32,
          decoration: BoxDecoration(
            color: _C.primary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(10),
          ),
          child: Icon(icon, color: _C.primary, size: 18),
        ),
        const SizedBox(width: 10),
        Text(title,
            style: const TextStyle(
                fontSize: 15.5,
                fontWeight: FontWeight.w800,
                color: _C.textPrimary)),
      ],
    );
  }

  Widget _academicCard() {
    final filtersAsync = ref.watch(feesFiltersProvider(_college));
    final filters = filtersAsync.maybeWhen(
      data: (f) => f,
      orElse: () => FeesFilters.empty,
    );
    final years = filters.academicYears;
    // Prefer the academic year selected on the Dashboard (shared across pages).
    final sharedYear = ref.watch(feesAcademicYearProvider);
    if (sharedYear != null && years.contains(sharedYear)) {
      _year = sharedYear;
    } else if (years.isNotEmpty && (_year.isEmpty || !years.contains(_year))) {
      _year = years.first;
    }

    // Use catalog data from filters (not just loaded students).
    final departments = filters.departments;
    final courses = filters.courses;
    final semesters = filters.semesters.map((s) => s.value).toList();

    // Ensure selections are valid.
    if (departments.isNotEmpty && ( _dept.isEmpty || !departments.contains(_dept))) {
      _dept = departments.first;
    }
    if (courses.isNotEmpty && ( _course.isEmpty || !courses.contains(_course))) {
      _course = courses.first;
    }
    if (semesters.isNotEmpty && ( _semester == null || !semesters.contains(_semester))) {
      _semester = semesters.first;
    }

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle('Academic Details', Icons.menu_book_rounded),
          const SizedBox(height: 14),
          _row2(
            _dropdown('Academic Year', Icons.calendar_today_rounded, _year,
                years, (v) {
              setState(() => _year = v!);
              // Keep the Dashboard's shared year in sync.
              ref.read(feesAcademicYearProvider.notifier).state = v;
            }),
            _dropdown('Department', Icons.account_tree_rounded, _dept,
                departments, (v) {
              setState(() {
                _dept = v!;
                // Reset course to first available.
                _course = courses.isNotEmpty ? courses.first : '';
              });
            }),
          ),
          const SizedBox(height: 12),
          _row2(
            _dropdown('Course / Program', Icons.school_rounded, _course,
                courses, (v) => setState(() => _course = v!)),
            _dropdownSemester('Semester', Icons.event_rounded, _semester,
                semesters, (v) => setState(() => _semester = v)),
          ),
        ],
      ),
    );
  }

  Widget _studentsCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle('Select Students', Icons.groups_rounded),
          const SizedBox(height: 14),
          Row(
            children: [
              Expanded(
                  child: _selCard(_SelMode.all, 'All Students', 'Entire College',
                      Icons.public_rounded)),
              const SizedBox(width: 12),
              Expanded(
                  child: _selCard(_SelMode.course, 'Course-wise',
                      'Selected Course', Icons.school_rounded)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                  child: _selCard(_SelMode.department, 'Department-wise',
                      'Selected Department', Icons.account_tree_rounded)),
              const SizedBox(width: 12),
              Expanded(
                  child: _selCard(_SelMode.individual, 'Individual',
                      'Specific Students', Icons.person_search_rounded)),
            ],
          ),
          const SizedBox(height: 14),
          if (_mode == _SelMode.individual) ...[
            TextField(
              controller: _studentSearch,
              onChanged: (_) => setState(() {}),
              decoration: InputDecoration(
                hintText: 'Search name or admission no.',
                prefixIcon: const Icon(Icons.search_rounded,
                    color: _C.primary, size: 20),
                filled: true,
                fillColor: _C.background,
                contentPadding:
                    const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _C.border),
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: _C.border),
                ),
              ),
            ),
            const SizedBox(height: 8),
            SizedBox(
              height: 200,
              child: _studentCheckList(),
            ),
          ] else
            _selectionSummary(),
        ],
      ),
    );
  }

  Widget _studentCheckList() {
    if (_loadingStudents) {
      return const Center(
          child: CircularProgressIndicator(color: _C.primary));
    }
    if (_studentsError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_studentsError!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: _C.textMuted)),
              const SizedBox(height: 8),
              TextButton(
                onPressed: _loadStudents,
                child: const Text('Retry',
                    style: TextStyle(color: _C.primary, fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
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
      return const Center(
          child: Text('No students found',
              style: TextStyle(color: _C.textMuted)));
    }
    return ListView.builder(
      itemCount: list.length,
      itemBuilder: (_, i) {
        final s = list[i];
        final selected = _selectedStudents.contains(s.id);
        return CheckboxListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          activeColor: _C.primary,
          value: selected,
          onChanged: (v) => setState(() {
            if (v == true) {
              _selectedStudents.add(s.id);
            } else {
              _selectedStudents.remove(s.id);
            }
          }),
          title: Text(s.name,
              style: const TextStyle(
                  fontSize: 13.5, fontWeight: FontWeight.w600)),
          subtitle: Text('${s.admissionNo} · ${s.course}',
              style: const TextStyle(fontSize: 11, color: _C.textMuted)),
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
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.check_circle_rounded,
                  color: _C.primary, size: 18),
              const SizedBox(width: 8),
              Text('$_selectedCount student(s) selected',
                  style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: _C.primary)),
            ],
          ),
          if (students.isNotEmpty) ...[
            const SizedBox(height: 8),
            Text(
              students.take(3).map((s) => s.name).join(', '),
              style: const TextStyle(fontSize: 12, color: _C.textMuted),
            ),
            if (students.length > 3)
              Text('+${students.length - 3} more',
                  style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: _C.primary)),
          ],
        ],
      ),
    );
  }

  Widget _feeInfoCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _cardTitle('Fee Information', Icons.receipt_long_rounded),
          const SizedBox(height: 14),
          _input('Fee Name', Icons.title_rounded, _nameCtrl,
              hint: 'e.g. Tuition Fee'),
          const SizedBox(height: 12),
          _dropdown('Fee Category', Icons.category_rounded, _category,
              _feeCategories.keys.toList(), (v) => setState(() => _category = v!)),
          if (_category == 'Custom Fee') ...[
            const SizedBox(height: 12),
            _input('Custom Category Name', Icons.edit_rounded,
                _customCategoryCtrl,
                hint: 'Enter custom category'),
          ],
          const SizedBox(height: 12),
          _row2(
            _input('Fee Code', Icons.qr_code_rounded, _codeCtrl,
                hint: 'e.g. TU2026'),
            _input('Fee Amount (₹)', Icons.currency_rupee_rounded, _amountCtrl,
                hint: '0', keyboard: TextInputType.number, refresh: true),
          ),
          const SizedBox(height: 12),
          _input('Description', Icons.notes_rounded, _descCtrl,
              hint: 'Optional notes', multiline: true),
          const SizedBox(height: 12),
          _dateButton('Due Date', _dueDate, () => _pickDate(isDue: true)),
        ],
      ),
    );
  }

  Widget _installmentCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: _cardTitle(
                      'Installment Configuration', Icons.splitscreen_rounded)),
              Switch(
                value: _installmentsEnabled,
                activeColor: _C.primary,
                onChanged: (v) => setState(() => _installmentsEnabled = v),
              ),
            ],
          ),
          if (_installmentsEnabled) ...[
            const SizedBox(height: 14),
            _segmented(
              const ['Full', 'Installment'],
              _paymentMode == 'full' ? 'Full' : 'Installment',
              (v) => setState(
                  () => _paymentMode = v == 'Full' ? 'full' : 'installment'),
            ),
            const SizedBox(height: 14),
            if (_paymentMode == 'installment') ...[
              for (var i = 0; i < _installments.length; i++)
                _installmentRow(i),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _addInstallment,
                icon: const Icon(Icons.add_rounded, size: 18),
                label: const Text('Add Installment'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: _C.primary,
                  side: const BorderSide(color: _C.primary),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12)),
                ),
              ),
              const SizedBox(height: 10),
              Row(
                children: [
                  const Text('Remaining to allocate',
                      style: TextStyle(
                          fontSize: 12.5,
                          fontWeight: FontWeight.w600,
                          color: _C.textMuted)),
                  const Spacer(),
                  Text(
                    _money(_feeAmount - _installmentTotal),
                    style: TextStyle(
                        fontSize: 13.5,
                        fontWeight: FontWeight.w800,
                        color: (_feeAmount - _installmentTotal).abs() > 1
                            ? _C.warning
                            : _C.success),
                  ),
                ],
              ),
            ] else
              const Text('Full payment (no installments)',
                  style: TextStyle(fontSize: 12.5, color: _C.textMuted)),
          ],
        ],
      ),
    );
  }

  Widget _installmentRow(int index) {
    final inst = _installments[index];
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: _C.background,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _C.border),
      ),
      child: Column(
        children: [
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: inst.nameCtrl,
                  decoration: InputDecoration(
                    labelText: 'Installment name',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: _C.border),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              IconButton(
                onPressed: () => setState(() {
                  inst.dispose();
                  _installments.removeAt(index);
                }),
                icon: const Icon(Icons.delete_outline_rounded,
                    color: _C.warning),
              ),
            ],
          ),
          const SizedBox(height: 8),
          Row(
            children: [
              Expanded(
                child: TextField(
                  controller: inst.amountCtrl,
                  keyboardType: TextInputType.number,
                  onChanged: (_) => setState(() {}),
                  decoration: InputDecoration(
                    labelText: 'Amount (₹)',
                    isDense: true,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: _C.border),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(child: _dateButton('Due date', inst.dueDate, () async {
                final picked = await showDatePicker(
                  context: context,
                  initialDate: inst.dueDate ?? DateTime.now(),
                  firstDate: DateTime.now().subtract(const Duration(days: 365)),
                  lastDate: DateTime.now().add(const Duration(days: 730)),
                );
                if (picked != null) {
                  setState(() => inst.dueDate = picked);
                }
              })),
            ],
          ),
        ],
      ),
    );
  }

  Widget _discountCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: _cardTitle(
                      'Discount & Scholarship', Icons.local_offer_rounded)),
              Switch(
                value: _discountEnabled,
                activeColor: _C.primary,
                onChanged: (v) => setState(() => _discountEnabled = v),
              ),
            ],
          ),
          if (_discountEnabled) ...[
            const SizedBox(height: 14),
            _segmented(const ['Fixed Amount', 'Percentage'],
                _discountType == 'fixed' ? 'Fixed Amount' : 'Percentage', (v) {
              setState(() => _discountType =
                  v == 'Fixed Amount' ? 'fixed' : 'percentage');
            }),
            const SizedBox(height: 12),
            _row2(
              _input('Discount Amount', Icons.confirmation_number_rounded,
                  _discountAmountCtrl,
                  hint: _discountType == 'percentage' ? '%' : '₹',
                  keyboard: TextInputType.number,
                  refresh: true),
              _input('Scholarship Name (optional)', Icons.emoji_events_rounded,
                  _scholarshipCtrl,
                  hint: 'e.g. Merit'),
            ),
            const SizedBox(height: 12),
            _input('Reason for Discount', Icons.notes_rounded,
                _discountReasonCtrl,
                hint: 'Optional', multiline: true),
            const SizedBox(height: 8),
            Row(
              children: [
                Expanded(
                  child: Text('Approval required',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: _C.textPrimary)),
                ),
                Switch(
                  value: _approvalRequired,
                  activeColor: _C.primary,
                  onChanged: (v) => setState(() => _approvalRequired = v),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }

  Widget _lateFeeCard() {
    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Expanded(
                  child: _cardTitle(
                      'Late Fee Configuration', Icons.timer_rounded)),
              Switch(
                value: _lateEnabled,
                activeColor: _C.primary,
                onChanged: (v) => setState(() => _lateEnabled = v),
              ),
            ],
          ),
          if (_lateEnabled) ...[
            const SizedBox(height: 14),
            _segmented(const ['Fixed Amount', 'Daily'],
                _lateType == 'fixed' ? 'Fixed Amount' : 'Daily', (v) {
              setState(
                  () => _lateType = v == 'Fixed Amount' ? 'fixed' : 'daily');
            }),
            const SizedBox(height: 12),
            _row2(
              _input('Late Fee Amount', Icons.currency_rupee_rounded,
                  _lateAmountCtrl,
                  hint: '₹', keyboard: TextInputType.number),
              _input('Grace Period (Days)', Icons.calendar_month_rounded,
                  _graceCtrl,
                  hint: '0', keyboard: TextInputType.number),
            ),
            const SizedBox(height: 12),
            _row2(
              _input('Maximum Late Fee', Icons.money_off_rounded, _maxLateCtrl,
                  hint: '₹', keyboard: TextInputType.number),
              _dateButton('Fine Start Date', _fineStartDate,
                  () => _pickDate(isDue: false)),
            ),
          ],
        ],
      ),
    );
  }

  Widget _summaryCard() {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: _C.gradient,
        borderRadius: BorderRadius.circular(20),
        boxShadow: [
          BoxShadow(
            color: _C.primary.withOpacity(0.28),
            blurRadius: 20,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Fee Assignment Summary',
              style: TextStyle(
                  color: Colors.white,
                  fontSize: 16,
                  fontWeight: FontWeight.w800)),
          const SizedBox(height: 14),
          _summaryRowLight('Selected Students', '$_selectedCount'),
          _summaryRowLight('Fee Per Student', _money(_feeAmount)),
          _summaryRowLight('Discount Per Student', _money(_discountPerStudent)),
          _summaryRowLight('Final Fee Per Student', _money(_finalPerStudent)),
          const Divider(color: Colors.white24, height: 18),
          _summaryRowLight('Total Assigned Amount', _money(_total), bold: true),
        ],
      ),
    );
  }

  Widget _bottomBar() {
    return Container(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
      decoration: BoxDecoration(
        color: _C.surface,
        borderRadius: const BorderRadius.vertical(top: Radius.circular(20)),
        border: const Border(top: BorderSide(color: _C.border)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.06),
            blurRadius: 16,
            offset: const Offset(0, -4),
          ),
        ],
      ),
      child: Row(
        children: [
          Expanded(
            child: _barButton('Save Draft', Icons.save_alt_rounded,
                _C.surface, _C.primary, _saveDraft, filled: false),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _barButton('Preview', Icons.visibility_rounded,
                _C.primaryLight, _C.primary, _preview),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: _submitting
                ? Container(
                    padding: const EdgeInsets.symmetric(vertical: 12),
                    decoration: BoxDecoration(
                      color: _C.primary,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white),
                    ),
                  )
                : _barButton('Assign', Icons.check_circle_rounded, _C.primary,
                    Colors.white, _assign, filled: true),
          ),
        ],
      ),
    );
  }

  Widget _barButton(String label, IconData icon, Color bg, Color fg,
      VoidCallback onTap,
      {bool filled = false}) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(14),
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: bg,
          borderRadius: BorderRadius.circular(14),
          border: filled
              ? null
              : Border.all(color: fg.withOpacity(0.35), width: 1.4),
        ),
        child: Column(
          children: [
            Icon(icon, color: fg, size: 20),
            const SizedBox(height: 4),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    color: fg,
                    fontSize: 11.5,
                    fontWeight: FontWeight.w800)),
          ],
        ),
      ),
    );
  }

  // ── Reusable field widgets ────────────────────────────────────────────
  Widget _row2(Widget a, Widget b) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: a),
        const SizedBox(width: 12),
        Expanded(child: b),
      ],
    );
  }

  Widget _label(String text) {
    return Text(text,
        style: const TextStyle(
            fontSize: 12.5,
            fontWeight: FontWeight.w700,
            color: _C.textMuted));
  }

  Widget _input(String label, IconData icon, TextEditingController ctrl,
      {String? hint, TextInputType? keyboard, bool multiline = false,
      bool refresh = false}) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        const SizedBox(height: 6),
        TextField(
          controller: ctrl,
          keyboardType: keyboard,
          maxLines: multiline ? 3 : 1,
          minLines: multiline ? 3 : 1,
          onChanged: refresh ? (_) => setState(() {}) : null,
          decoration: InputDecoration(
            hintText: hint,
            prefixIcon: multiline
                ? null
                : Icon(icon, color: _C.primary, size: 20),
            filled: true,
            fillColor: _C.surface,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _C.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _C.border),
            ),
            focusedBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _C.primary, width: 1.5),
            ),
          ),
        ),
      ],
    );
  }

  Widget _dropdown(String label, IconData icon, String value, List<String> items,
      ValueChanged<String?> onChanged) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: items.contains(value) ? value : (items.isNotEmpty ? items.first : null),
          isExpanded: true,
          icon: const Icon(Icons.expand_more_rounded, color: _C.primary),
          style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _C.textPrimary),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: _C.primary, size: 20),
            filled: true,
            fillColor: _C.surface,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _C.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _C.border),
            ),
          ),
          items: [
            for (final e in items)
              DropdownMenuItem<String>(
                value: e,
                child: Text(e,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600)),
              ),
          ],
          onChanged: items.isEmpty ? null : onChanged,
        ),
      ],
    );
  }

  Widget _dropdownSemester(String label, IconData icon, int? value,
      List<int> items, ValueChanged<int?> onChanged) {
    final labels = [for (final n in items) 'Semester $n'];
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: value != null && items.contains(value)
              ? 'Semester $value'
              : (items.isNotEmpty ? 'Semester ${items.first}' : null),
          isExpanded: true,
          icon: const Icon(Icons.expand_more_rounded, color: _C.primary),
          style: const TextStyle(
              fontSize: 13.5,
              fontWeight: FontWeight.w700,
              color: _C.textPrimary),
          decoration: InputDecoration(
            prefixIcon: Icon(icon, color: _C.primary, size: 20),
            filled: true,
            fillColor: _C.surface,
            contentPadding:
                const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _C.border),
            ),
            enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: _C.border),
            ),
          ),
          items: [
            for (var i = 0; i < items.length; i++)
              DropdownMenuItem<String>(
                value: labels[i],
                child: Text(labels[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 13.5, fontWeight: FontWeight.w600)),
              ),
          ],
          onChanged: items.isEmpty
              ? null
              : (v) {
                  if (v != null) {
                    final n = int.tryParse(v.replaceFirst('Semester ', ''));
                    if (n != null) onChanged(n);
                  }
                },
        ),
      ],
    );
  }

  Widget _dateButton(String label, DateTime? value, VoidCallback onTap) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _label(label),
        const SizedBox(height: 6),
        InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
            decoration: BoxDecoration(
              color: _C.surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _C.border),
            ),
            child: Row(
              children: [
                const Icon(Icons.event_rounded, color: _C.primary, size: 18),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(_fmtDate(value),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w600,
                          color: value == null
                              ? _C.textMuted
                              : _C.textPrimary)),
                ),
              ],
            ),
          ),
        ),
      ],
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
      child: Row(
        children: [
          for (final l in labels)
            Expanded(
              child: InkWell(
                onTap: () => onChanged(l),
                borderRadius: BorderRadius.circular(8),
                child: AnimatedContainer(
                  duration: const Duration(milliseconds: 160),
                  padding: const EdgeInsets.symmetric(vertical: 9),
                  decoration: BoxDecoration(
                    color: l == selected ? _C.primary : Colors.transparent,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Center(
                    child: Text(l,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                            fontSize: 12,
                            fontWeight:
                                l == selected ? FontWeight.w800 : FontWeight.w700,
                            color:
                                l == selected ? Colors.white : _C.primary)),
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Widget _selCard(_SelMode mode, String title, String subtitle, IconData icon) {
    final selected = _mode == mode;
    return InkWell(
      onTap: () => setState(() => _mode = mode),
      borderRadius: BorderRadius.circular(14),
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 160),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: selected ? _C.primaryLight : _C.background,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(
            color: selected ? _C.primary : _C.border,
            width: selected ? 1.6 : 1,
          ),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon,
                    color: selected ? _C.primary : _C.textMuted, size: 20),
                const Spacer(),
                if (selected)
                  const Icon(Icons.check_circle_rounded,
                      color: _C.primary, size: 18),
              ],
            ),
            const SizedBox(height: 8),
            Text(title,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                    color:
                        selected ? _C.primary : _C.textPrimary)),
            const SizedBox(height: 2),
            Text(subtitle,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 11,
                    fontWeight: FontWeight.w500,
                    color: _C.textMuted)),
          ],
        ),
      ),
    );
  }

  Widget _summaryRow(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight:
                        bold ? FontWeight.w800 : FontWeight.w600,
                    color: _C.textPrimary)),
          ),
          Text(value,
              style: TextStyle(
                  fontSize: 13.5,
                  fontWeight: FontWeight.w800,
                  color: _C.primary)),
        ],
      ),
    );
  }

  Widget _summaryRowLight(String label, String value, {bool bold = false}) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        children: [
          Expanded(
            child: Text(label,
                style: TextStyle(
                    fontSize: 13,
                    fontWeight: bold ? FontWeight.w800 : FontWeight.w600,
                    color: Colors.white.withOpacity(bold ? 1 : 0.85))),
          ),
          Text(value,
              style: TextStyle(
                  fontSize: bold ? 16 : 13.5,
                  fontWeight: FontWeight.w900,
                  color: Colors.white)),
        ],
      ),
    );
  }
}