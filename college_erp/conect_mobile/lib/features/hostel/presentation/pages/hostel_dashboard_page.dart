import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

/// Hostel Dashboard. Providers, routes and models are unchanged.
class HostelDashboardPage extends ConsumerWidget {
  final String? collegeId;
  const HostelDashboardPage({super.key, this.collegeId});

  Future<void> _onRefresh(BuildContext context, WidgetRef ref) => ref
      .read(hostelStatsProvider.notifier)
      .load(overrideCollegeId: collegeId);

  String get _base => '/college/${collegeId ?? ''}/hostel';

  // Centres content and limits its width on tablets and web.
  Widget _boxed(Widget child) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: child,
        ),
      );

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final statsAsync = ref.watch(hostelStatsProvider);

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(children: [
            _header(context, ref),
            Expanded(
              child: statsAsync.when(
                loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
                error: (e, _) => HErrorState(
                  message: e.toString().replaceAll('Exception: ', ''),
                  onRetry: () => _onRefresh(context, ref),
                ),
                data: (s) {
                  final stats = s!;
                  final rate = stats.totalBeds > 0
                      ? (stats.occupiedBeds / stats.totalBeds) * 100
                      : 0.0;
                  return RefreshIndicator(
                    color: AppColors.primary,
                    onRefresh: () => _onRefresh(context, ref),
                    child: ListView(
                      physics: const AlwaysScrollableScrollPhysics(),
                      padding: EdgeInsets.fromLTRB(12, 8, 12,
                          16 + MediaQuery.of(context).padding.bottom),
                      children: [
                        _boxed(_statGrid(context, stats)),
                        const SizedBox(height: 14),
                        _boxed(_occupancy(stats, rate)),
                        const SizedBox(height: 14),
                        _boxed(_quickAccess(context)),
                      ],
                    ),
                  );
                },
              ),
            ),
          ]),
        ),
      ),
    );
  }

  Color _tint(Color color, [double opacity = 0.1]) =>
      Color.alphaBlend(color.withOpacity(opacity), AppColors.surface);

  Text _text(String value, double size,
          [Color color = AppColors.textPrimary,
          FontWeight weight = FontWeight.w600]) =>
      Text(value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: size, color: color, fontWeight: weight, height: 1.25));

  // ── Header ──
  Widget _header(BuildContext context, WidgetRef ref) {
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        padding: EdgeInsets.fromLTRB(
            4, MediaQuery.of(context).padding.top + 8, 12, 22),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _text('Hostel Management', 18, Colors.white, FontWeight.w800),
                _text('Manage campus accommodation', 12, Colors.white),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Refresh',
            style: IconButton.styleFrom(backgroundColor: Colors.white12),
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
            onPressed: () => _onRefresh(context, ref),
          ),
        ]),
      ),
    );
  }

  // ── Statistics ──
  Widget _statGrid(BuildContext context, HostelStats s) {
    Widget row(List<Widget> cards) => Row(children: [
          Expanded(child: cards[0]),
          const SizedBox(width: 8),
          Expanded(child: cards[1]),
          const SizedBox(width: 8),
          Expanded(child: cards[2]),
        ]);

    return Column(children: [
      row([
        _stat('Total Hostels', s.totalHostels, Icons.apartment_rounded,
            AppColors.primary,
            onTap: () => context.push('$_base/buildings')),
        _stat('Total Rooms', s.totalRooms, Icons.meeting_room_rounded,
            AppColors.purple),
        _stat('Total Beds', s.totalBeds, Icons.bed_rounded, AppColors.orange),
      ]),
      const SizedBox(height: 8),
      row([
        _stat('Occupied Beds', s.occupiedBeds, Icons.hotel_rounded,
            AppColors.danger),
        _stat('Available Beds', s.availableBeds, Icons.check_circle_rounded,
            AppColors.success),
        _stat('Students', s.totalHostelStudents, Icons.groups_rounded,
            AppColors.accent,
            onTap: () => context.push('$_base/allotments')),
      ]),
    ]);
  }

  Widget _stat(String title, int value, IconData icon, Color color,
      {VoidCallback? onTap}) {
    return Material(
      color: _tint(color),
      borderRadius: BorderRadius.circular(14),
      child: InkWell(
        borderRadius: BorderRadius.circular(14),
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 12),
          child: Column(children: [
            CircleAvatar(
                radius: 19,
                backgroundColor: color,
                child: Icon(icon, size: 21, color: Colors.white)),
            const SizedBox(height: 6),
            _text('$value', 20, color, FontWeight.w800),
            FittedBox(fit: BoxFit.scaleDown, child: _text(title, 12)),
          ]),
        ),
      ),
    );
  }

  Widget _section(String title, IconData icon, Widget child) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: AppColors.border),
        ),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(children: [
              Icon(icon, size: 20, color: Colors.white),
              const SizedBox(width: 10),
              _text(title, 15, Colors.white, FontWeight.w800),
            ]),
          ),
          Padding(padding: const EdgeInsets.all(14), child: child),
        ]),
      );

  // ── Occupancy ──
  Widget _occupancy(HostelStats s, double rate) {
    final hasBeds = s.totalBeds > 0;
    final progress = (rate / 100).clamp(0.0, 1.0).toDouble();
    final status = _statusColor(rate, hasBeds);

    Widget metric(String label, int value, Color color) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 5),
          child: Row(children: [
            CircleAvatar(radius: 5, backgroundColor: color),
            const SizedBox(width: 10),
            Expanded(child: _text(label, 13, AppColors.textMuted)),
            _text('$value', 16, AppColors.textPrimary, FontWeight.w800),
          ]),
        );

    return _section(
      'Occupancy Overview',
      Icons.bar_chart_rounded,
      Column(children: [
        Row(children: [
          SizedBox.square(
            dimension: 108,
            child: Stack(fit: StackFit.expand, children: [
              Padding(
                padding: const EdgeInsets.all(6),
                child: CircularProgressIndicator(
                  value: progress,
                  strokeWidth: 12,
                  color: AppColors.primary,
                  backgroundColor: AppColors.border,
                ),
              ),
              Center(
                child: _text('${rate.toStringAsFixed(1)}%', 18,
                    AppColors.textPrimary, FontWeight.w900),
              ),
            ]),
          ),
          const SizedBox(width: 18),
          Expanded(
            child: Column(children: [
              metric('Occupied Beds', s.occupiedBeds, AppColors.danger),
              metric('Available Beds', hasBeds ? s.availableBeds : 0,
                  AppColors.success),
              metric('Total Capacity', s.totalBeds, AppColors.primary),
            ]),
          ),
        ]),
        const SizedBox(height: 12),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(10),
          decoration: BoxDecoration(
              color: _tint(status), borderRadius: BorderRadius.circular(10)),
          child: Text(_occupancyStatus(rate, hasBeds),
              textAlign: TextAlign.center,
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: status)),
        ),
      ]),
    );
  }

  String _occupancyStatus(double rate, bool hasBeds) {
    if (!hasBeds) return 'No beds recorded';
    if (rate >= 75) return 'High occupancy — consider adding more beds';
    if (rate >= 40) return 'Moderate occupancy';
    return 'Low occupancy — plenty of space available';
  }

  Color _statusColor(double rate, bool hasBeds) {
    if (!hasBeds) return AppColors.textMuted;
    if (rate >= 75) return AppColors.danger;
    if (rate >= 40) return AppColors.warning;
    return AppColors.success;
  }

  // ── Quick Access ──
  Widget _quickAccess(BuildContext context) {
    Widget item(String title, String sub, IconData icon, String path) =>
        ListTile(
          dense: true,
          contentPadding: EdgeInsets.zero,
          leading: CircleAvatar(
              backgroundColor: _tint(AppColors.primary),
              child: Icon(icon, color: AppColors.primary)),
          title: _text(title, 14, AppColors.textPrimary, FontWeight.w800),
          subtitle: _text(sub, 12, AppColors.textMuted),
          trailing: const Icon(Icons.chevron_right_rounded,
              color: AppColors.primary),
          onTap: () => context.push('$_base/$path'),
        );

    return _section(
      'Quick Access',
      Icons.bolt_rounded,
      // Material lets the tap ripple show on top of the card colour.
      Material(
        color: Colors.transparent,
        child: Column(children: [
          item('Hostel Buildings', 'Manage hostels', Icons.apartment_rounded,
              'buildings'),
          item('Student Allotment', 'Allot students', Icons.groups_rounded,
              'allotments'),
          item('Hostel Attendance', 'View attendance', Icons.event_rounded,
              'attendance'),
        ]),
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