import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';

class AcademicYearListPage extends ConsumerStatefulWidget {
  final String collegeId;
  const AcademicYearListPage({super.key, required this.collegeId});

  @override
  ConsumerState<AcademicYearListPage> createState() => _AcademicYearListPageState();
}

class _AcademicYearListPageState extends ConsumerState<AcademicYearListPage> {
  bool _isLoading = true;
  String _error = '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      await ref.read(collegeAcademicProviderFamily(widget.collegeId).notifier).loadAcademicYears(widget.collegeId);
      if (mounted) setState(() => _isLoading = false);
    } catch (e) {
      if (mounted) setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final notifier = ref.read(collegeAcademicProviderFamily(widget.collegeId).notifier);
    final years = notifier.years;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Academic Years',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
      ),
      body: SafeArea(
        child: Stack(
          children: [
            _isLoading
          ? const AcademicLoadingState(message: 'Loading academic years…')
          : _error.isNotEmpty
              ? AcademicErrorState(message: _error, onRetry: _load)
              : years.isEmpty
                  ? AcademicEmptyState(
                      icon: Icons.calendar_today_rounded,
                      title: 'No academic years yet',
                      subtitle: 'Create your first academic year (e.g. 2026-2027).',
                      onAction: () => context.push('/college/${widget.collegeId}/academic/years/add'),
                      actionLabel: 'Add Year',
                    )
                  : RefreshIndicator(
                      color: AppColors.primary,
                      onRefresh: _load,
                      child: ListView.builder(
                        padding: EdgeInsets.fromLTRB(
                          20,
                          16,
                          20,
                          16 + MediaQuery.of(context).padding.bottom + 80,
                        ),
                        itemCount: years.length,
                        itemBuilder: (_, i) {
                          final y = years[i];
                          final isCurrent = y.isCurrent;
                          return AcademicCard(
                            child: ListTile(
                              leading: Container(
                                width: 44,
                                height: 44,
                                decoration: BoxDecoration(
                                  gradient: isCurrent
                                      ? AppColors.primaryGradient
                                      : null,
                                  color: isCurrent ? null : AppColors.surfaceAlt,
                                  borderRadius: BorderRadius.circular(12),
                                  border: isCurrent
                                      ? Border.all(color: Colors.white, width: 2)
                                      : Border.all(color: AppColors.border, width: 1.2),
                                ),
                                child: Icon(
                                  isCurrent ? Icons.check_circle_rounded : Icons.calendar_month_rounded,
                                  color: isCurrent ? Colors.white : AppColors.textMuted,
                                  size: 22,
                                ),
                              ),
                              title: Text(y.name,
                                  style: const TextStyle(
                                    fontSize: 15,
                                    fontWeight: FontWeight.w800,
                                    color: AppColors.textPrimary,
                                  )),
                              subtitle: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  const SizedBox(height: 4),
                                  Row(
                                    children: [
                                      AcademicStatusBadge(status: y.status),
                                      const SizedBox(width: 10),
                                      Text(
                                        '${_fmt(y.startDate)} → ${_fmt(y.endDate)}',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    isCurrent ? 'CURRENT YEAR' : 'Not current',
                                    style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: FontWeight.w700,
                                      color: isCurrent ? AppColors.success : AppColors.textMuted,
                                    ),
                                  ),
                                ],
                              ),
                              trailing: isCurrent
                                  ? Container(
                                      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                      decoration: BoxDecoration(
                                        color: AppColors.success.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(8),
                                        border: Border.all(color: AppColors.success.withOpacity(0.3), width: 1),
                                      ),
                                      child: const Text('Current',
                                          style: TextStyle(
                                            fontSize: 10,
                                            fontWeight: FontWeight.w900,
                                            color: AppColors.success,
                                          )),
                                    )
                                  : IconButton(
                                      icon: const Icon(Icons.check_circle_outline_rounded,
                                          size: 18, color: AppColors.primary),
                                      tooltip: 'Set as current',
                                  onPressed: () async {
                                    final notifier = ref.read(collegeAcademicProviderFamily(widget.collegeId).notifier);
                                    final ok = await notifier.updateAcademicYear(
                                      collegeId: widget.collegeId,
                                      yearId: y.id,
                                      isCurrent: true,
                                    );
                                        if (ok && mounted) {
                                          showAcademicSnackBar(context,
                                              message: '${y.name} set as current year');
                                        } else if (mounted) {
                                          showAcademicSnackBar(context,
                                              message: 'Failed to set current year', isError: true);
                                        }
                                      },
                                    ),
                            ),
                            onTap: () => context.push(
                              '/college/${widget.collegeId}/academic/years/${y.id}/edit',
                            ),
                          );
                        },
                      ),
                    ),
          Positioned(
            bottom: 16 + MediaQuery.of(context).padding.bottom,
            right: 16,
            child: FloatingActionButton.extended(
              heroTag: 'rollover',
              onPressed: () => context.push('/college/${widget.collegeId}/academic/rollover'),
              icon: const Icon(Icons.sync_rounded, size: 18),
              label: const Text('Rollover', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
              backgroundColor: AppColors.success,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
            ),
          ),
        ]),
      ),
      floatingActionButton: FloatingActionButton.extended(
        heroTag: 'add_year',
        onPressed: () => context.push('/college/${widget.collegeId}/academic/years/add'),
        icon: const Icon(Icons.add_rounded, size: 18),
        label: const Text('Add Year', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
        backgroundColor: AppColors.primary,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
      ),
    );
  }

  String _fmt(dynamic d) {
    if (d == null) return '-';
    final dt = DateTime.tryParse(d.toString());
    if (dt == null) return d.toString();
    return '${dt.month}/${dt.day}/${dt.year}';
  }
}

