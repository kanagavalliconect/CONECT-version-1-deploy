import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../fees/presentation/fees_providers.dart';
import '../widgets/report_shared_widgets.dart';

class ReportFilterPopup extends ConsumerStatefulWidget {
  final String collegeId;
  final ({
    String? academicYear,
    String? department,
    String? course,
    int? semester,
    String? feeType,
    String? fromDate,
    String? toDate,
    String? student,
    String? status,
    String groupBy,
  }) initial;

  const ReportFilterPopup({
    super.key,
    required this.collegeId,
    required this.initial,
  });

  @override
  ConsumerState<ReportFilterPopup> createState() => _ReportFilterPopupState();
}

class _ReportFilterPopupState extends ConsumerState<ReportFilterPopup> {
  String? _academicYear;
  String? _department;
  String? _course;
  int? _semester;
  String? _feeType;
  String? _fromDate;
  String? _toDate;
  String? _student;
  String? _status;
  String _groupBy = 'date';

  List<FeeStudentRow> _students = [];
  bool _studentsLoading = false;

  final List<String> _feeTypes = const ['All', 'TUITION', 'HOSTEL', 'LIBRARY', 'EXAM', 'TRANSPORT', 'OTHER'];
  final List<String> _statuses = const ['All', 'PENDING', 'PARTIAL', 'PAID', 'OVERDUE', 'REFUNDED', 'REJECTED', 'FAILED', 'SUCCESS', 'APPROVED'];
  final List<DropdownMenuItem<String>> _groupByItems = const [
    DropdownMenuItem(value: 'date', child: Text('Day Wise')),
    DropdownMenuItem(value: 'month', child: Text('Month Wise')),
    DropdownMenuItem(value: 'year', child: Text('Year Wise')),
  ];

  @override
  void initState() {
    super.initState();
    _academicYear = widget.initial.academicYear;
    _department = widget.initial.department;
    _course = widget.initial.course;
    _semester = widget.initial.semester;
    _feeType = widget.initial.feeType;
    _fromDate = widget.initial.fromDate;
    _toDate = widget.initial.toDate;
    _student = widget.initial.student;
    _status = widget.initial.status;
    _groupBy = widget.initial.groupBy;
  }

  Future<void> _loadStudents() async {
    setState(() => _studentsLoading = true);
    try {
      final res = await ref.read(feesStudentsProvider((
        collegeId: widget.collegeId,
        search: null,
        status: null,
        department: _department,
        academicYear: _academicYear,
        course: _course,
        semester: _semester,
      )).future);
      setState(() => _students = res.students);
    } catch (_) {
      setState(() => _students = []);
    } finally {
      setState(() => _studentsLoading = false);
    }
  }

  Future<void> _pickDate(bool isFrom) async {
    final initial = isFrom
        ? (_fromDate != null ? DateTime.tryParse(_fromDate!) : null)
        : (_toDate != null ? DateTime.tryParse(_toDate!) : null);
    final picked = await showDatePicker(
      context: context,
      initialDate: initial ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
    );
    if (picked != null) {
      final formatted = DateFormat('yyyy-MM-dd').format(picked);
      setState(() {
        if (isFrom) {
          _fromDate = formatted;
          if (_toDate != null && formatted.compareTo(_toDate!) > 0) _toDate = null;
        } else {
          _toDate = formatted;
          if (_fromDate != null && formatted.compareTo(_fromDate!) < 0) _fromDate = null;
        }
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final filtersAsync = ref.watch(feesFiltersProvider(widget.collegeId));

    return AlertDialog(
      title: const Text('Filter Report', style: TextStyle(fontWeight: FontWeight.bold)),
      content: SizedBox(
        width: 620,
        child: filtersAsync.when(
          data: (filters) => SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: _dropdown(
                        label: 'Academic Year',
                        value: _academicYear ?? 'All',
                        items: ['All', ...filters.academicYears],
                        onChanged: (v) => setState(() => _academicYear = v == 'All' ? null : v),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _dropdown(
                        label: 'Department',
                        value: _department == null ? 'All' : _department!,
                        items: ['All', ...filters.departments],
                        onChanged: (v) {
                          setState(() {
                            _department = v == 'All' ? null : v;
                            _course = null;
                            _semester = null;
                            _student = null;
                          });
                          _loadStudents();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _dropdown(
                        label: 'Course',
                        value: _course == null ? 'All' : _course!,
                        items: ['All', ...filters.courses],
                        onChanged: (v) {
                          setState(() {
                            _course = v == 'All' ? null : v;
                            _semester = null;
                            _student = null;
                          });
                          _loadStudents();
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _dropdown(
                        label: 'Class / Semester',
                        value: _semester == null ? 'All' : _semester.toString(),
                        items: ['All', ...filters.semesters.map((s) => s.label)],
                        onChanged: (v) {
                          setState(() {
                            _semester = v == null || v == 'All' ? null : int.tryParse(v);
                            _student = null;
                          });
                          _loadStudents();
                        },
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _dropdown(
                        label: 'Fee Type',
                        value: _feeType ?? 'All',
                        items: _feeTypes,
                        onChanged: (v) => setState(() => _feeType = v == 'All' ? null : v),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _dropdown(
                        label: 'Status',
                        value: _status ?? 'All',
                        items: _statuses,
                        onChanged: (v) => setState(() => _status = v == 'All' ? null : v),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: _dropdown(
                        label: 'Report Wise',
                        value: _groupBy,
                        items: _groupByItems.map((e) => e.value!).toList(),
                        onChanged: (v) => setState(() => _groupBy = v!),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: _studentDropdown(filters),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Row(
                  children: [
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('From Date', style: TextStyle(fontSize: 11, color: ReportColors.greyText, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          FilledButton(
                            onPressed: () => _pickDate(true),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(_fromDate ?? 'Choose', style: const TextStyle(fontSize: 12)),
                                const Icon(Icons.calendar_today, size: 14),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const Text('To Date', style: TextStyle(fontSize: 11, color: ReportColors.greyText, fontWeight: FontWeight.w600)),
                          const SizedBox(height: 6),
                          FilledButton(
                            onPressed: () => _pickDate(false),
                            style: FilledButton.styleFrom(
                              backgroundColor: AppColors.primary,
                              minimumSize: Size.zero,
                              padding: const EdgeInsets.symmetric(vertical: 10),
                              tapTargetSize: MaterialTapTargetSize.shrinkWrap,
                            ),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.spaceBetween,
                              children: [
                                Text(_toDate ?? 'Choose', style: const TextStyle(fontSize: 12)),
                                const Icon(Icons.calendar_today, size: 14),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                Row(
                  children: [
                    OutlinedButton(
                      onPressed: () => setState(() {
                        _academicYear = null;
                        _department = null;
                        _course = null;
                        _semester = null;
                        _feeType = null;
                        _status = null;
                        _student = null;
                        _fromDate = null;
                        _toDate = null;
                        _groupBy = 'date';
                        _students = [];
                      }),
                      child: const Text('Clear'),
                    ),
                    const Spacer(),
                    FilledButton(
                      onPressed: () => Navigator.pop(context, {
                        'academicYear': _academicYear,
                        'department': _department,
                        'course': _course,
                        'semester': _semester,
                        'feeType': _feeType,
                        'fromDate': _fromDate,
                        'toDate': _toDate,
                        'student': _student,
                        'status': _status,
                        'groupBy': _groupBy,
                      }),
                      style: FilledButton.styleFrom(backgroundColor: ReportColors.maroon),
                      child: const Text('Apply'),
                    ),
                  ],
                ),
              ],
            ),
          ),
          loading: () => const Center(child: CircularProgressIndicator()),
          error: (e, _) => Center(child: Text('Failed to load filters: $e', style: const TextStyle(color: Colors.red))),
        ),
      ),
    );
  }

  Widget _dropdown({
    required String label,
    required String value,
    required List<String> items,
    required ValueChanged<String> onChanged,
  }) {
    final selected = items.contains(value) ? value : items.first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label, style: const TextStyle(fontSize: 11, color: ReportColors.greyText, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        DropdownButtonFormField<String>(
          value: selected,
          isExpanded: true,
          decoration: InputDecoration(
            border: const OutlineInputBorder(),
            filled: true,
            fillColor: ReportColors.background,
            contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
          ),
          items: items.map((it) => DropdownMenuItem(value: it, child: Text(it == 'All' ? label.replaceAll(' / ', ' ') : it))).toList(),
          onChanged: (v) => onChanged(v ?? 'All'),
        ),
      ],
    );
  }

  Widget _studentDropdown(FeesFilters filters) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Student', style: TextStyle(fontSize: 11, color: ReportColors.greyText, fontWeight: FontWeight.w600)),
        const SizedBox(height: 6),
        if (_studentsLoading)
          const SizedBox(height: 36, child: Center(child: CircularProgressIndicator(strokeWidth: 2)))
        else ...[
          DropdownButtonFormField<String>(
            value: _student,
            isExpanded: true,
            decoration: InputDecoration(
              border: const OutlineInputBorder(),
              filled: true,
              fillColor: ReportColors.background,
              contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
            ),
            items: [
              const DropdownMenuItem<String>(value: null, child: Text('All Students')),
              ..._students.map((s) {
                return DropdownMenuItem<String>(
                  value: s.studentId,
                  child: Text('${s.name} (${s.admissionNo.isNotEmpty ? s.admissionNo : s.studentId})', overflow: TextOverflow.ellipsis),
                );
              }),
            ].toList(),
            onChanged: (v) => setState(() => _student = v),
          ),
        ],
        if (_students.isEmpty && !_studentsLoading && _department != null)
          const Text('No students found for selected department/course.', style: TextStyle(fontSize: 10, color: ReportColors.greyText)),
      ],
    );
  }
}
