import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/college_academic_provider.dart';
import '../widgets/academic_widgets.dart';

const double _maxWidth = 900;
const double _gap = 12;

class AcademicYearListPage extends ConsumerStatefulWidget {
  final String collegeId;
  const AcademicYearListPage({super.key, required this.collegeId});

  @override
  ConsumerState<AcademicYearListPage> createState() =>
      _AcademicYearListPageState();
}

class _AcademicYearListPageState extends ConsumerState<AcademicYearListPage> {
  bool _isLoading = true;
  String _error = '';

  String get _base => '/college/${widget.collegeId}/academic';

  @override
  void initState() {
    super.initState();
    // Run after the first frame so the provider is not changed during build.
    WidgetsBinding.instance.addPostFrameCallback((_) => _load());
  }

  Future<void> _load() async {
    if (!mounted) return;
    setState(() => _error = '');
    try {
      await ref
          .read(collegeAcademicProviderFamily(widget.collegeId).notifier)
          .loadAcademicYears(widget.collegeId);
    } catch (e) {
      _error = e.toString();
    }
    if (mounted) setState(() => _isLoading = false);
  }

  Future<void> _setCurrent(dynamic year) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape:
            RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Change current year?'),
        content: Text('${year.name} will become the current academic year.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Set as current'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final ok = await ref
        .read(collegeAcademicProviderFamily(widget.collegeId).notifier)
        .updateAcademicYear(
          collegeId: widget.collegeId,
          yearId: year.id,
          isCurrent: true,
        );
    if (!mounted) return;
    if (ok) {
      showAcademicSnackBar(context,
          message: '${year.name} set as current year');
      await _load();
    } else {
      showAcademicSnackBar(context,
          message: 'Failed to set current year', isError: true);
    }
  }

  void _edit(dynamic year) => context.push('$_base/years/${year.id}/edit');

  @override
  Widget build(BuildContext context) {
    // Watch so the list rebuilds when the data changes.
    ref.watch(collegeAcademicProviderFamily(widget.collegeId));
    final List<dynamic> years = ref
        .read(collegeAcademicProviderFamily(widget.collegeId).notifier)
        .years;

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: const Text('Academic Years',
            style: TextStyle(fontWeight: FontWeight.w800, letterSpacing: -0.5)),
        centerTitle: false,
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
      ),
      body: _buildBody(years),
      bottomNavigationBar: _isLoading || _error.isNotEmpty
          ? null
          : _BottomActions(
              onRollover: () => context.push('$_base/rollover'),
              onAdd: () => context.push('$_base/years/add'),
            ),
    );
  }

  Widget _buildBody(List<dynamic> years) {
    if (_isLoading) {
      return const AcademicLoadingState(message: 'Loading academic years…');
    }
    if (_error.isNotEmpty) {
      return AcademicErrorState(message: _error, onRetry: _load);
    }
    if (years.isEmpty) {
      return AcademicEmptyState(
        icon: Icons.calendar_today_rounded,
        title: 'No academic years yet',
        subtitle: 'Create your first academic year (e.g. 2026-2027).',
        onAction: () => context.push('$_base/years/add'),
        actionLabel: 'Add Year',
      );
    }

    final currentIndex = years.indexWhere((y) => y.isCurrent == true);
    final current = currentIndex == -1 ? null : years[currentIndex];
    final others = [
      for (var i = 0; i < years.length; i++)
        if (i != currentIndex) years[i],
    ];

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _load,
      child: ListView(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          _Header(
            year: current,
            onTap: current == null ? null : () => _edit(current),
          ),
          if (others.isNotEmpty)
            Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: _maxWidth),
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 4, 16, 0),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Text(
                        current == null
                            ? 'All years (${others.length})'
                            : 'Other years (${others.length})',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                          color: AppColors.textPrimary,
                        ),
                      ),
                      const SizedBox(height: _gap),
                      LayoutBuilder(
                        builder: (_, box) {
                          final columns = box.maxWidth >= 600 ? 2 : 1;
                          final width =
                              (box.maxWidth - _gap * (columns - 1)) / columns;
                          return Wrap(
                            spacing: _gap,
                            runSpacing: _gap,
                            children: [
                              for (final y in others)
                                SizedBox(
                                  width: width,
                                  child: _YearCard(
                                    year: y,
                                    onTap: () => _edit(y),
                                    onSetCurrent: () => _setCurrent(y),
                                  ),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                  ),
                ),
              ),
            ),
        ],
      ),
    );
  }
}

/// Wave-clipped gradient header showing the current year and its progress.
class _Header extends StatelessWidget {
  final dynamic year;
  final VoidCallback? onTap;
  const _Header({required this.year, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: BoxDecoration(gradient: AppColors.primaryGradient),
        padding: const EdgeInsets.fromLTRB(16, 12, 16, 48),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: _maxWidth - 32),
            child: year == null ? _noCurrent() : _current(),
          ),
        ),
      ),
    );
  }

  Widget _noCurrent() => const SizedBox(
        width: double.infinity,
        child: Text(
          'No current year set.\nTap "Set as current" on a year below.',
          style: TextStyle(
            color: Colors.white,
            fontSize: 16,
            height: 1.5,
            fontWeight: FontWeight.w700,
          ),
        ),
      );

  Widget _current() {
    final start = _parse(year.startDate);
    final end = _parse(year.endDate);
    double? progress;
    String remaining = '';
    if (start != null && end != null && end.isAfter(start)) {
      final now = DateUtils.dateOnly(DateTime.now());
      final total = end.difference(start).inDays;
      progress = (now.difference(start).inDays / total).clamp(0.0, 1.0);
      final left = end.difference(now).inDays;
      if (now.isBefore(start)) {
        remaining = 'Not started yet';
      } else if (left < 0) {
        remaining = 'Ended';
      } else {
        remaining = left == 1 ? '1 day left' : '$left days left';
      }
    }

    return Material(
      color: Colors.white.withOpacity(0.14),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(22),
        side: BorderSide(color: Colors.white.withOpacity(0.28)),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.all(20),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Row(
                children: [
                  const Icon(Icons.check_circle_rounded,
                      color: Colors.white, size: 18),
                  const SizedBox(width: 6),
                  const Expanded(
                    child: Text('Current year',
                        style: TextStyle(
                            color: Colors.white,
                            fontSize: 13,
                            fontWeight: FontWeight.w700)),
                  ),
                  Container(
                    decoration: BoxDecoration(
                      color: Colors.white,
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: AcademicStatusBadge(status: year.status),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              Text('${year.name}',
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 32,
                      letterSpacing: -1,
                      fontWeight: FontWeight.w900)),
              const SizedBox(height: 4),
              Text('${_fmt(year.startDate)}  to  ${_fmt(year.endDate)}',
                  style: const TextStyle(color: Colors.white, fontSize: 13)),
              if (progress != null) ...[
                const SizedBox(height: 18),
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: LinearProgressIndicator(
                    value: progress,
                    minHeight: 8,
                    backgroundColor: Colors.white.withOpacity(0.25),
                    valueColor:
                        const AlwaysStoppedAnimation<Color>(Colors.white),
                  ),
                ),
                const SizedBox(height: 8),
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text('${(progress * 100).round()}% completed',
                        style: const TextStyle(
                            color: Colors.white,
                            fontSize: 12,
                            fontWeight: FontWeight.w700)),
                    Text(remaining,
                        style: const TextStyle(
                            color: Colors.white, fontSize: 12)),
                  ],
                ),
              ],
            ],
          ),
        ),
      ),
    );
  }
}

class _YearCard extends StatelessWidget {
  final dynamic year;
  final VoidCallback onTap;
  final VoidCallback onSetCurrent;
  const _YearCard({
    required this.year,
    required this.onTap,
    required this.onSetCurrent,
  });

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(16),
        side: const BorderSide(color: AppColors.border),
      ),
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Container(
                    width: 46,
                    height: 46,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(14),
                    ),
                    child: const Icon(Icons.calendar_month_rounded,
                        color: AppColors.primary, size: 22),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${year.name}',
                            style: const TextStyle(
                                fontSize: 16,
                                fontWeight: FontWeight.w800,
                                color: AppColors.textPrimary)),
                        const SizedBox(height: 4),
                        Text(
                            '${_fmt(year.startDate)}  to  ${_fmt(year.endDate)}',
                            style: const TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                                color: AppColors.textMuted)),
                      ],
                    ),
                  ),
                  const SizedBox(width: 8),
                  AcademicStatusBadge(status: year.status),
                ],
              ),
            ),
            const Divider(height: 1, color: AppColors.border),
            TextButton.icon(
              onPressed: onSetCurrent,
              style: TextButton.styleFrom(
                foregroundColor: AppColors.primary,
                minimumSize: const Size.fromHeight(46),
                shape: const RoundedRectangleBorder(),
              ),
              icon: const Icon(Icons.check_circle_outline_rounded, size: 18),
              label: const Text('Set as current',
                  style: TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
            ),
          ],
        ),
      ),
    );
  }
}

/// Fixed bar, so the actions never cover the list.
class _BottomActions extends StatelessWidget {
  final VoidCallback onRollover;
  final VoidCallback onAdd;
  const _BottomActions({required this.onRollover, required this.onAdd});

  @override
  Widget build(BuildContext context) {
    final shape =
        RoundedRectangleBorder(borderRadius: BorderRadius.circular(14));
    const label = TextStyle(fontWeight: FontWeight.w800, fontSize: 14);

    return Container(
      decoration: const BoxDecoration(
        color: Colors.white,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Center(
            heightFactor: 1,
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: _maxWidth - 32),
              child: Row(
                children: [
                  Expanded(
                    child: OutlinedButton.icon(
                      onPressed: onRollover,
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.success,
                        side: const BorderSide(color: AppColors.success),
                        minimumSize: const Size.fromHeight(50),
                        shape: shape,
                      ),
                      icon: const Icon(Icons.sync_rounded, size: 18),
                      label: const Text('Rollover', style: label),
                    ),
                  ),
                  const SizedBox(width: _gap),
                  Expanded(
                    child: FilledButton.icon(
                      onPressed: onAdd,
                      style: FilledButton.styleFrom(
                        backgroundColor: AppColors.primary,
                        foregroundColor: AppColors.textOnPrimary,
                        minimumSize: const Size.fromHeight(50),
                        shape: shape,
                      ),
                      icon: const Icon(Icons.add_rounded, size: 18),
                      label: const Text('Add Year', style: label),
                    ),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size size) {
    final w = size.width;
    final h = size.height;
    return Path()
      ..lineTo(0, h - 26)
      ..quadraticBezierTo(w * 0.25, h, w * 0.5, h - 16)
      ..quadraticBezierTo(w * 0.75, h - 32, w, h - 10)
      ..lineTo(w, 0)
      ..close();
  }

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

DateTime? _parse(dynamic d) {
  if (d == null) return null;
  final parsed = DateTime.tryParse(d.toString());
  return parsed == null ? null : DateUtils.dateOnly(parsed);
}

String _fmt(dynamic d) {
  if (d == null) return '-';
  final dt = DateTime.tryParse(d.toString());
  if (dt == null) return d.toString();
  const months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', //
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];
  return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
}