import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';
import '../../data/models/academic_models.dart';

class RolloverPage extends ConsumerStatefulWidget {
  final String collegeId;
  const RolloverPage({super.key, required this.collegeId});

  @override
  ConsumerState<RolloverPage> createState() => _RolloverPageState();
}

class _RolloverPageState extends ConsumerState<RolloverPage> {
  bool _isLoading = true;
  String _error = '';
  AcademicYearItem? _currentYear;
  List<AcademicYearItem> _allYears = [];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final current = await ref.read(collegeAcademicProviderFamily(widget.collegeId).notifier).getCurrentYearAndTerm(widget.collegeId);
      final years = await ref.read(collegeAcademicProviderFamily(widget.collegeId).notifier).loadAcademicYears(widget.collegeId).then((_) => ref.read(collegeAcademicProviderFamily(widget.collegeId).notifier).years);
      if (mounted) {
        setState(() {
          _currentYear = AcademicYearItem.fromJson(current?['academicYear'] ?? {});
          _allYears = years;
          _isLoading = false;
        });
      }
    } catch (e) {
      if (mounted) setState(() {
        _isLoading = false;
        _error = e.toString();
      });
    }
  }

  Future<void> _rollover(String targetYearId) async {
    final confirmed = await showAcademicConfirmDialog(
      context,
      title: 'Confirm Academic Year Rollover',
      subtitle: 'This will copy fees, attendance, homework, events, and jobs from the current year to the selected year. Current year data will remain unchanged.',
    );
    if (confirmed != true) return;

    setState(() => _isLoading = true);
    final ok = await ref.read(collegeAcademicProviderFamily(widget.collegeId).notifier).rolloverYear(widget.collegeId, targetYearId);
    if (mounted) {
      setState(() => _isLoading = false);
      if (ok) {
        showAcademicSnackBar(context, message: 'Year rolled over successfully');
        _load();
      } else {
        showAcademicSnackBar(context, message: 'Rollover failed', isError: true);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Academic Year Rollover',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        centerTitle: false,
        elevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
      ),
      body: SafeArea(
        child: _isLoading
          ? const AcademicLoadingState(message: 'Loading years…')
          : _error.isNotEmpty
              ? AcademicErrorState(message: _error, onRetry: _load)
              : _currentYear == null
                  ? const AcademicEmptyState(
                      icon: Icons.warning_amber_rounded,
                      title: 'No current year',
                      subtitle: 'Set a current academic year before rolling over.',
                    )
                  : Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        // ── Current Year Card ──
                        AcademicCard(
                          child: Padding(
                            padding: const EdgeInsets.all(20),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Container(
                                      width: 44,
                                      height: 44,
                                      decoration: BoxDecoration(
                                        color: AppColors.primary.withOpacity(0.1),
                                        borderRadius: BorderRadius.circular(12),
                                      ),
                                      child: const Icon(Icons.check_circle_rounded,
                                          color: AppColors.primary, size: 24),
                                    ),
                                    const SizedBox(width: 12),
                                    Expanded(
                                      child: Column(
                                        crossAxisAlignment: CrossAxisAlignment.start,
                                        children: [
                                          const Text('Current Academic Year',
                                              style: TextStyle(
                                                fontSize: 12,
                                                fontWeight: FontWeight.w700,
                                                color: AppColors.textMuted,
                                                letterSpacing: 0.6,
                                              )),
                                          const SizedBox(height: 4),
                                          Text(_currentYear!.name,
                                              style: const TextStyle(
                                                fontSize: 20,
                                                fontWeight: FontWeight.w800,
                                                color: AppColors.textPrimary,
                                              )),
                                          const SizedBox(height: 2),
                                          Text(
                                            '${_fmt(_currentYear!.startDate)} → ${_fmt(_currentYear!.endDate)}',
                                            style: const TextStyle(
                                              fontSize: 12,
                                              color: AppColors.textMuted,
                                              fontWeight: FontWeight.w500,
                                            ),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                        ),

                        const SizedBox(height: 24),

                        // ── Target Year Selection ──
                        const Padding(
                          padding: EdgeInsets.fromLTRB(20, 0, 20, 12),
                          child: Text(
                            'Copy Data To',
                            style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w800,
                              color: AppColors.textPrimary,
                            ),
                          ),
                        ),

                        Expanded(
                          child: _allYears.isEmpty
                              ? const Center(
                                  child: Text('No other years available',
                                      style: TextStyle(
                                        color: AppColors.textMuted,
                                        fontWeight: FontWeight.w600,
                                      )),
                                )
                              : ListView.builder(
                                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 16),
                                  itemCount: _allYears.length,
                                  itemBuilder: (_, i) {
                                    final y = _allYears[i];
                                    if (y.id == _currentYear!.id) return const SizedBox.shrink();
                                    return AcademicCard(
                                      child: ListTile(
                                        leading: Container(
                                          width: 44,
                                          height: 44,
                                          decoration: BoxDecoration(
                                            color: AppColors.success.withOpacity(0.1),
                                            borderRadius: BorderRadius.circular(12),
                                          ),
                                          child: const Icon(Icons.copy_rounded,
                                              color: AppColors.success, size: 22),
                                        ),
                                        title: Text(y.name,
                                            style: const TextStyle(
                                              fontSize: 15,
                                              fontWeight: FontWeight.w800,
                                              color: AppColors.textPrimary,
                                            )),
                                        subtitle: Text(
                                          '${_fmt(y.startDate)} → ${_fmt(y.endDate)}',
                                          style: const TextStyle(
                                            fontSize: 12,
                                            color: AppColors.textMuted,
                                            fontWeight: FontWeight.w500,
                                          ),
                                        ),
                                        trailing: ElevatedButton.icon(
                                          onPressed: _isLoading
                                              ? null
                                              : () => _rollover(y.id),
                                          icon: _isLoading
                                              ? const SizedBox(
                                                  width: 16, height: 16,
                                                  child: CircularProgressIndicator(
                                                    color: Colors.white,
                                                    strokeWidth: 2,
                                                  ),
                                                )
                                              : const Icon(Icons.sync_rounded, size: 18),
                                          label: _isLoading
                                              ? const Text('Rolling…',
                                                  style: TextStyle(
                                                    fontSize: 12,
                                                    fontWeight: FontWeight.w800,
                                                  ))
                                              : const Text('Rollover',
                                                  style: TextStyle(
                                                    fontSize: 13,
                                                    fontWeight: FontWeight.w800,
                                                  )),
                                          style: ElevatedButton.styleFrom(
                                            backgroundColor: AppColors.success,
                                            foregroundColor: Colors.white,
                                            shape: RoundedRectangleBorder(
                                              borderRadius: BorderRadius.circular(10),
                                            ),
                                          ),
                                        ),
                                        onTap: () => _rollover(y.id),
                                      ),
                                    );
                                  },
                                ),
                        ),
                      ],
                    ),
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

