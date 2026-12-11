import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../campus/presentation/providers/substitution_providers.dart';
import '../widgets/report_shared_widgets.dart';

class SubstituteCoverageReportPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const SubstituteCoverageReportPage({super.key, this.collegeId});

  @override
  ConsumerState<SubstituteCoverageReportPage> createState() => _SubstituteCoverageReportPageState();
}

class _SubstituteCoverageReportPageState extends ConsumerState<SubstituteCoverageReportPage> {
  DateTime? _fromDate;
  DateTime? _toDate;
  String? _staffFilter;
  String? _courseOfferingFilter;
  String? _semesterFilter;
  String? _subjectFilter;

  String? get _collegeId => widget.collegeId ?? ref.read(authProvider).user?.collegeId;

  String _fmtDate(DateTime d) => DateFormat('dd MMM yyyy').format(d);

  Future<void> _pickDateRange() async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      initialDateRange: _fromDate != null && _toDate != null
          ? DateTimeRange(start: _fromDate!, end: _toDate!)
          : null,
    );
    if (picked != null) {
      setState(() {
        _fromDate = picked.start;
        _toDate = picked.end;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final reportAsync = ref.watch(substituteCoverageReportProvider((
      collegeId: _collegeId ?? '',
      fromDate: _fromDate != null ? DateFormat('yyyy-MM-dd').format(_fromDate!) : null,
      toDate: _toDate != null ? DateFormat('yyyy-MM-dd').format(_toDate!) : null,
      date: null,
      courseOfferingId: _courseOfferingFilter,
      semesterId: _semesterFilter,
      subjectId: _subjectFilter,
      staffId: _staffFilter,
    )));

    return ReportScaffold(
      title: 'Substitute Coverage Report',
      body: reportAsync.when(
        data: (items) {
          final totalPresent = items.fold<int>(0, (s, i) => s + i.presentCount);
          final totalAbsent = items.fold<int>(0, (s, i) => s + i.absentCount);
          final totalLate = items.fold<int>(0, (s, i) => s + i.lateCount);
          final totalStudents = items.fold<int>(0, (s, i) => s + i.totalStudents);

          return Column(
            children: [
              // Filters
              Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Filters', style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: ReportColors.greyText)),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: InkWell(
                            onTap: _pickDateRange,
                            child: Container(
                              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 14),
                              decoration: BoxDecoration(
                                color: AppColors.surface,
                                borderRadius: BorderRadius.circular(10),
                                border: Border.all(color: ReportColors.border),
                              ),
                              child: Row(
                                children: [
                                  const Icon(Icons.date_range_rounded, size: 18, color: AppColors.primary),
                                  const SizedBox(width: 8),
                                  Expanded(
                                    child: Text(
                                      _fromDate != null && _toDate != null
                                          ? '${_fmtDate(_fromDate!)} – ${_fmtDate(_toDate!)}'
                                          : 'Select date range',
                                      style: TextStyle(
                                        fontWeight: FontWeight.w800,
                                        fontSize: 13,
                                        color: _fromDate != null ? AppColors.primary : AppColors.textMuted,
                                      ),
                                    ),
                                  ),
                                  const Icon(Icons.keyboard_arrow_down_rounded, size: 18, color: AppColors.textMuted),
                                ],
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: OutlinedButton.icon(
                            onPressed: () => setState(() {
                              _fromDate = null;
                              _toDate = null;
                              _staffFilter = null;
                              _courseOfferingFilter = null;
                              _semesterFilter = null;
                              _subjectFilter = null;
                            }),
                            icon: const Icon(Icons.clear_all, size: 16),
                            label: const Text('Clear', style: TextStyle(fontSize: 12)),
                            style: OutlinedButton.styleFrom(
                              padding: const EdgeInsets.symmetric(vertical: 14),
                              side: BorderSide(color: ReportColors.border),
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                  ],
                ),
              ),

              // Summary cards
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: SummaryCardsRow(cards: [
                  SummaryCardData(label: 'Cover Classes', value: '${items.length}', valueColor: AppColors.primary),
                  SummaryCardData(label: 'Students Marked', value: '$totalStudents', valueColor: AppColors.success),
                  SummaryCardData(label: 'Present', value: '$totalPresent', valueColor: AppColors.success),
                  SummaryCardData(label: 'Absent', value: '$totalAbsent', valueColor: AppColors.danger),
                  SummaryCardData(label: 'Late', value: '$totalLate', valueColor: AppColors.warning),
                ]),
              ),

              const SizedBox(height: 16),

              // Data table
              Expanded(
                child: items.isEmpty
                    ? const ReportEmptyState()
                    : SingleChildScrollView(
                        scrollDirection: Axis.horizontal,
                        child: DataTable(
                          headingRowColor: WidgetStateProperty.all(AppColors.primary),
                          headingTextStyle: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold, fontSize: 11),
                          dataRowColor: WidgetStateProperty.resolveWith((states) =>
                              states.contains(WidgetState.selected) ? AppColors.primary.withValues(alpha: 0.08) : Colors.white),
                          columns: const [
                            DataColumn(label: Text('Date', style: TextStyle(fontSize: 11))),
                            DataColumn(label: Text('Class / Semester', style: TextStyle(fontSize: 11))),
                            DataColumn(label: Text('Period', style: TextStyle(fontSize: 11)), numeric: true),
                            DataColumn(label: Text('Subject', style: TextStyle(fontSize: 11))),
                            DataColumn(label: Text('Scheduled Teacher', style: TextStyle(fontSize: 11))),
                            DataColumn(label: Text('Cover Teacher', style: TextStyle(fontSize: 11))),
                            DataColumn(label: Text('Attendance Marked By', style: TextStyle(fontSize: 11))),
                            DataColumn(label: Text('Students', style: TextStyle(fontSize: 11)), numeric: true),
                          ],
                          rows: items.map((item) {
                            return DataRow(
                              cells: [
                                DataCell(Text(item.date, style: const TextStyle(fontSize: 11))),
                                DataCell(Text(item.classLabel, style: const TextStyle(fontSize: 11))),
                                DataCell(Text('P${item.period}', style: const TextStyle(fontSize: 11, fontWeight: FontWeight.bold))),
                                DataCell(Text('${item.subjectName} (${item.subjectCode})', style: const TextStyle(fontSize: 11))),
                                DataCell(Text(item.scheduledTeacherName, style: const TextStyle(fontSize: 11))),
                                DataCell(Text(item.coverTeacherName, style: const TextStyle(fontSize: 11))),
                                DataCell(Text(item.attendanceMarkedByName, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700))),
                                DataCell(Text(
                                  'P:${item.presentCount} A:${item.absentCount} L:${item.lateCount}',
                                  style: const TextStyle(fontSize: 11),
                                )),
                              ],
                            );
                          }).toList(),
                        ),
                      ),
              ),
              const SizedBox(height: 16),
            ],
          );
        },
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline, size: 48, color: AppColors.danger),
              const SizedBox(height: 16),
              Text('Failed to load report', style: const TextStyle(fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
              const SizedBox(height: 6),
              Text(e.toString(), textAlign: TextAlign.center, style: TextStyle(fontSize: 12, color: AppColors.danger), overflow: TextOverflow.ellipsis),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: () => setState(() {}),
                icon: const Icon(Icons.refresh_rounded, size: 16),
                label: const Text('Retry'),
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: Colors.white,
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
