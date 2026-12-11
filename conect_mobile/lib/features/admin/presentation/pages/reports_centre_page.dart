import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/admin/admin_ui.dart';
import '../../data/models/report_models.dart';
import '../providers/reports_provider.dart';

class ReportsCentrePage extends ConsumerStatefulWidget {
  const ReportsCentrePage({super.key});
  @override
  ConsumerState<ReportsCentrePage> createState() => _ReportsCentrePageState();
}

class _ReportsCentrePageState extends ConsumerState<ReportsCentrePage> {
  String _activeCategory = 'Attendance';
  String _exportType = 'all';
  String _exportStatus = 'ALL';
  String _exportGender = 'ALL';

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final filter = ref.watch(reportFilterProvider);

    final categories =
        kReportDefinitions.map((r) => r.category).toSet().toList();
    final visible =
        kReportDefinitions.where((r) => r.category == _activeCategory).toList();

    return Material(
      color: t.background,
      child: AdminPage(
        onRefresh: () async => setState(() {}),
        header: AdminPageHeader(
          title: 'Reports Centre',
          subtitle: 'Generate, filter and export institution reports',
          includeHome: false,
          primaryAction: AdminAction(
            label: 'Change Date Range',
            icon: Icons.date_range,
            onPressed: () => _pickDateRange(context),
          ),
        ),
        children: [
          _activeFilterStrip(t, filter),
          const SizedBox(height: 16),
          _institutionExportCard(t, filter),
          const SizedBox(height: 16),
          _categoryChips(categories, t),
          const SizedBox(height: 16),
          ...visible.map((r) => _ReportCard(definition: r, filter: filter)),
        ],
      ),
    );
  }

  Widget _activeFilterStrip(ThemeTokens t, ReportFilter filter) {
    final from = filter.from ?? 'Start';
    final to = filter.to ?? 'Today';
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AdminRadius.card),
        border: Border.all(color: t.border),
      ),
      child: Row(
        children: [
          Icon(Icons.filter_alt_outlined, color: t.primary, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              'Date range: $from → $to',
              style: AdminText.caption(t),
            ),
          ),
          TextButton.icon(
            onPressed: () => ref.read(reportFilterProvider.notifier).state =
                const ReportFilter(),
            icon: Icon(Icons.refresh, size: 16, color: t.primary),
            label:
                Text('Reset', style: TextStyle(color: t.primary, fontSize: 12)),
          ),
        ],
      ),
    );
  }

  Widget _categoryChips(List<String> categories, ThemeTokens t) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: categories.map((c) {
          final active = _activeCategory == c;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: GestureDetector(
              onTap: () => setState(() => _activeCategory = c),
              child: Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: active ? t.primary : t.surface,
                  borderRadius: BorderRadius.circular(AdminRadius.pill),
                  border: Border.all(color: active ? t.primary : t.border),
                ),
                child: Text(c,
                    style: TextStyle(
                        color: active ? Colors.white : t.textPrimary,
                        fontSize: 12,
                        fontWeight: FontWeight.w700)),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _institutionExportCard(ThemeTokens t, ReportFilter filter) {
    final downloading = ref.watch(reportDownloadingProvider);

    const exportTypes = [
      DropdownMenuItem(value: 'all', child: Text('All Institution Data')),
      DropdownMenuItem(value: 'classes', child: Text('Classes')),
      DropdownMenuItem(value: 'students', child: Text('Students')),
      DropdownMenuItem(value: 'teachers', child: Text('Teaching Staff')),
      DropdownMenuItem(value: 'principal', child: Text('Principal')),
      DropdownMenuItem(value: 'staff', child: Text('Non-Teaching Staff')),
      DropdownMenuItem(value: 'coordinators', child: Text('Coordinators')),
    ];

    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(AdminSpacing.lg),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AdminRadius.card),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.file_download_outlined, color: t.primary, size: 22),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  'Institution Data Export',
                  style: AdminText.bodyStrong(t),
                ),
              ),
              Icon(Icons.table_view_rounded, color: t.success),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            'Download real institution records as an Excel workbook.',
            style: AdminText.caption(t),
          ),
          const SizedBox(height: 18),
          DropdownButtonFormField<String>(
            value: _exportType,
            decoration: const InputDecoration(
              labelText: 'Export category',
              border: OutlineInputBorder(),
            ),
            items: exportTypes,
            onChanged: downloading
                ? null
                : (value) {
                    if (value != null) {
                      setState(() => _exportType = value);
                    }
                  },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _exportStatus,
            decoration: const InputDecoration(
              labelText: 'Record status',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'ALL', child: Text('All statuses')),
              DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
              DropdownMenuItem(value: 'INACTIVE', child: Text('Inactive')),
            ],
            onChanged: downloading
                ? null
                : (value) {
                    if (value != null) {
                      setState(() => _exportStatus = value);
                    }
                  },
          ),
          if (_exportType == 'students') ...[
            const SizedBox(height: 12),
            DropdownButtonFormField<String>(
              value: _exportGender,
              decoration: const InputDecoration(
                labelText: 'Gender',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('All genders')),
                DropdownMenuItem(value: 'Male', child: Text('Male')),
                DropdownMenuItem(value: 'Female', child: Text('Female')),
              ],
              onChanged: downloading
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() => _exportGender = value);
                      }
                    },
            ),
          ],
          const SizedBox(height: 12),
          if (filter.academicYear != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Academic year: ${filter.academicYear}',
                style: AdminText.caption(t),
              ),
            ),
          if (filter.classRoomId != null)
            Align(
              alignment: Alignment.centerLeft,
              child: Text(
                'Class filter is currently applied.',
                style: AdminText.caption(t),
              ),
            ),
          const SizedBox(height: 16),
          SizedBox(
            width: double.infinity,
            child: FilledButton.icon(
              onPressed:
                  downloading ? null : () => _downloadInstitutionExport(filter),
              icon: downloading
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.download_rounded),
              label: Text(
                downloading ? 'Preparing Excel...' : 'Download Excel',
              ),
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _downloadInstitutionExport(ReportFilter filter) async {
    ref.read(reportDownloadingProvider.notifier).state = true;

    try {
      final queryParameters = <String, dynamic>{
        'type': _exportType,
        if (filter.classRoomId != null) 'classRoomId': filter.classRoomId,
        if (filter.academicYear != null) 'academicYear': filter.academicYear,
        if (_exportStatus != 'ALL') 'status': _exportStatus,
        if (_exportType == 'students' && _exportGender != 'ALL')
          'gender': _exportGender,
      };

      await ReportDownloader.downloadAndShare(
        endpoint: '/admin/reports/export',
        filename:
            'institution-${_exportType}-${DateTime.now().millisecondsSinceEpoch}.xlsx',
        queryParameters: queryParameters,
      );

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Institution Excel export downloaded successfully.'),
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Excel export failed: $e')),
        );
      }
    } finally {
      ref.read(reportDownloadingProvider.notifier).state = false;
    }
  }

  Future<void> _pickDateRange(BuildContext context) async {
    final picked = await showDateRangePicker(
      context: context,
      firstDate: DateTime(2020),
      lastDate: DateTime.now(),
    );
    if (picked != null) {
      final f = DateFormat('yyyy-MM-dd');
      ref.read(reportFilterProvider.notifier).state =
          ref.read(reportFilterProvider).copyWith(
                from: f.format(picked.start),
                to: f.format(picked.end),
              );
    }
  }
}

class _ReportCard extends ConsumerWidget {
  final ReportDefinition definition;
  final ReportFilter filter;
  const _ReportCard({required this.definition, required this.filter});

  IconData _iconFor(String name) {
    switch (name) {
      case 'calendar_today':
        return Icons.calendar_today_rounded;
      case 'calendar_month':
        return Icons.calendar_month_rounded;
      case 'groups':
        return Icons.groups_rounded;
      case 'co_present':
        return Icons.co_present_rounded;
      case 'person_off':
        return Icons.person_off_rounded;
      case 'schedule':
        return Icons.schedule_rounded;
      case 'receipt_long':
        return Icons.receipt_long_rounded;
      case 'analytics':
        return Icons.analytics_rounded;
      case 'check_circle':
        return Icons.check_circle_outline;
      case 'hourglass_bottom':
        return Icons.hourglass_bottom_rounded;
      case 'cancel':
        return Icons.cancel_outlined;
      case 'error_outline':
        return Icons.error_outline_rounded;
      case 'payments':
        return Icons.payments_rounded;
      case 'currency_exchange':
        return Icons.currency_exchange;
      case 'assignment':
        return Icons.assignment_rounded;
      case 'trending_up':
        return Icons.trending_up_rounded;
      case 'bar_chart':
        return Icons.bar_chart_rounded;
      case 'people':
        return Icons.people_alt_rounded;
      case 'pie_chart':
        return Icons.pie_chart_outline;
      case 'person_add':
        return Icons.person_add_alt_1_rounded;
      default:
        return Icons.description_outlined;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(reportResultProvider(definition.key));
    final downloading = ref.watch(reportDownloadingProvider);

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(AdminSpacing.lg),
      decoration: BoxDecoration(
        color: t.surface,
        borderRadius: BorderRadius.circular(AdminRadius.card),
        border: Border.all(color: t.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(7),
                decoration: BoxDecoration(
                  color: t.primary.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(AdminRadius.control),
                ),
                child:
                    Icon(_iconFor(definition.icon), color: t.primary, size: 18),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(definition.title, style: AdminText.bodyStrong(t)),
              ),
              IconButton(
                tooltip: 'Export Excel',
                onPressed:
                    downloading ? null : () => _export(context, ref, 'xlsx'),
                icon: Icon(Icons.table_view_rounded, color: t.success),
              ),
              IconButton(
                tooltip: 'Export PDF',
                onPressed:
                    downloading ? null : () => _export(context, ref, 'pdf'),
                icon: Icon(Icons.picture_as_pdf_rounded, color: t.danger),
              ),
            ],
          ),
          const SizedBox(height: 8),
          async.when(
            loading: () => Padding(
              padding: const EdgeInsets.symmetric(vertical: 12),
              child: Center(
                child: SizedBox(
                  width: 18,
                  height: 18,
                  child: CircularProgressIndicator(
                      strokeWidth: 2, color: t.primary),
                ),
              ),
            ),
            error: (e, _) => Padding(
              padding: const EdgeInsets.symmetric(vertical: 8),
              child: Text('Failed to load: $e',
                  style: TextStyle(color: t.danger, fontSize: 12)),
            ),
            data: (result) {
              if (result.rows.isEmpty) {
                return Padding(
                  padding: const EdgeInsets.symmetric(vertical: 8),
                  child: Text('No records in selected range',
                      style: AdminText.caption(t)),
                );
              }
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('${result.rows.length} rows',
                      style: AdminText.caption(t)),
                  if (result.summary?.isNotEmpty == true) ...[
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: result.summary!.entries.map((entry) {
                        return Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 7),
                          decoration: BoxDecoration(
                            color: t.primary.withOpacity(0.08),
                            borderRadius:
                                BorderRadius.circular(AdminRadius.control),
                          ),
                          child: Text(
                            '${entry.key}: ${entry.value}',
                            style: TextStyle(
                              color: t.primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                            ),
                          ),
                        );
                      }).toList(),
                    ),
                  ],
                  const SizedBox(height: 8),
                  _previewTable(result.rows, t),
                ],
              );
            },
          ),
        ],
      ),
    );
  }

  Widget _previewTable(List<Map<String, dynamic>> rows, ThemeTokens t) {
    final cols = rows.first.keys.take(6).toList();
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: DataTable(
        headingTextStyle: TextStyle(
            fontSize: 11, fontWeight: FontWeight.w800, color: t.textMuted),
        dataTextStyle: TextStyle(fontSize: 11, color: t.textPrimary),
        columnSpacing: 12,
        horizontalMargin: 0,
        columns:
            cols.map((c) => DataColumn(label: Text(_prettify(c)))).toList(),
        rows: rows.take(5).map((r) {
          return DataRow(
            cells: cols.map((c) => DataCell(Text('${r[c] ?? ''}'))).toList(),
          );
        }).toList(),
      ),
    );
  }

  String _prettify(String k) => k
      .replaceAllMapped(RegExp(r'([A-Z])'), (m) => ' ${m[1]}')
      .replaceAll('_', ' ')
      .trim()
      .replaceFirstMapped(
        RegExp(r'^.'),
        (m) => m[0]!.toUpperCase(),
      );

  Future<void> _export(
      BuildContext context, WidgetRef ref, String format) async {
    ref.read(reportDownloadingProvider.notifier).state = true;
    try {
      await ref.read(reportsRepositoryProvider).exportAndShare(
            reportKey: definition.key,
            format: format,
            from: filter.from,
            to: filter.to,
            classRoomId: filter.classRoomId,
            academicYear: filter.academicYear,
          );
    } catch (e) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Export failed: $e')),
        );
      }
    } finally {
      ref.read(reportDownloadingProvider.notifier).state = false;
    }
  }
}
