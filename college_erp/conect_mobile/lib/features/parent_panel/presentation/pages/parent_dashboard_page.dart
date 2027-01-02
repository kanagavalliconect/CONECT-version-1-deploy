import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../core/modules/modules_provider.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../chat/presentation/pages/chat_list_page.dart';
import '../../data/parent_repository.dart';
import '../widgets/parent_dashboard_widgets.dart';
import 'parent_attendance_page.dart';
import 'parent_profile_page.dart';
import 'parent_section_page.dart';

/// Parent Campus dashboard.
/// When [embedded] is true it is rendered inside `ParentHomeShell`
/// (no bottom nav): header, child selector and the selected child's modules.
class ParentDashboardPage extends ConsumerStatefulWidget {
  final bool embedded;
  const ParentDashboardPage({super.key, this.embedded = false});

  @override
  ConsumerState<ParentDashboardPage> createState() =>
      _ParentDashboardPageState();
}

class _ParentDashboardPageState extends ConsumerState<ParentDashboardPage> {
  late Future<Map<String, dynamic>> _future;
  String? _selectedChildId;
  String? _selectedChildName;

  @override
  void initState() {
    super.initState();
    _future = _load();
  }

  Future<Map<String, dynamic>> _load() => parentRepositoryProvider.dashboard();

  Future<void> _refresh() async {
    setState(() {
      _future = _load();
    });
    try {
      await _future;
    } catch (_) {
      // FutureBuilder shows the error state.
    }
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  void _push(Widget page) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
  }

  void _openSection(ParentSection s) =>
      _push(ParentSectionPage(section: s, childId: _selectedChildId));

  void _openAttendance() => _push(ParentAttendancePage(
      childId: _selectedChildId, childName: _selectedChildName ?? 'Child'));

  // Indian digit grouping: 1,00,000
  String _inr(int amount) {
    final s = amount.abs().toString();
    final head = s.length > 3 ? s.substring(0, s.length - 3) : '';
    final grouped = head.isEmpty
        ? s
        : '${head.replaceAllMapped(RegExp(r'\B(?=(\d{2})+$)'), (_) => ',')},${s.substring(s.length - 3)}';
    return '${amount < 0 ? '-' : ''}₹$grouped';
  }

  // ═════════════════════════ UI ═════════════════════════

  Text _t(String v, double size,
          [Color c = AppColors.textPrimary,
          FontWeight w = FontWeight.w600,
          int lines = 1]) =>
      Text(v,
          maxLines: lines,
          overflow: TextOverflow.ellipsis,
          style:
              TextStyle(fontSize: size, color: c, fontWeight: w, height: 1.25));

  Color _tint(Color c, [double o = 0.1]) =>
      Color.alphaBlend(c.withOpacity(o), AppColors.surface);

  Widget _tappable(VoidCallback onTap, Widget child) => Container(
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withOpacity(.10),
                blurRadius: 12,
                offset: const Offset(0, 4)),
          ],
        ),
        child: Material(
          color: Colors.transparent,
          child: InkWell(onTap: onTap, child: child),
        ),
      );

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;

    final body = ColoredBox(
      color: AppColors.background,
      child: FutureBuilder<Map<String, dynamic>>(
        future: _future,
        builder: (context, snapshot) {
          final data = snapshot.data;
          final children = ((data?['children'] as List?) ?? const [])
              .map((c) => (c as Map).cast<String, dynamic>())
              .toList();

          // Keep the current child if still present, else take the first.
          Map<String, dynamic>? selected;
          if (data?['hasChild'] == true && children.isNotEmpty) {
            selected = children.firstWhere(
                (c) => c['id']?.toString() == _selectedChildId,
                orElse: () => children.first);
            _selectedChildId = selected['id']?.toString();
            _selectedChildName = selected['name']?.toString() ?? 'Child';
          }

          final Widget content;
          if (snapshot.connectionState == ConnectionState.waiting &&
              data == null) {
            content = const Center(
                child: CircularProgressIndicator(color: AppColors.primary));
          } else if (snapshot.hasError) {
            content = _message(Icons.cloud_off_rounded,
                'Could not load your dashboard', '${snapshot.error}',
                button: 'Retry', onPressed: _refresh);
          } else if (selected == null) {
            content = _message(
                Icons.info_outline_rounded,
                'No student linked',
                'No student is linked to this parent account yet. Please contact the college office.',
                button: 'Refresh',
                onPressed: _refresh);
          } else {
            content = _content(children, selected);
          }

          return Column(children: [
            _header(user?.name ?? 'Parent', user?.avatarUrl?.trim() ?? ''),
            Expanded(child: content),
          ]);
        },
      ),
    );

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: widget.embedded ? body : Scaffold(body: body),
      ),
    );
  }

  Widget _header(String name, String url) => ClipPath(
        clipper: _WaveClipper(),
        child: Container(
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          padding: EdgeInsets.fromLTRB(
              16, MediaQuery.of(context).padding.top + 8, 8, 24),
          child: Row(children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _t('Parent Panel', 12, Colors.white70),
                  _t(name, 18, Colors.white, FontWeight.w800),
                ],
              ),
            ),
            if (widget.embedded) ...[
              // White circle keeps the bell visible on the gradient.
              CircleAvatar(
                radius: 20,
                backgroundColor: AppColors.surface,
                child: ParentNotificationsBell(
                  childId: _selectedChildId,
                  onTap: () => _openSection(ParentSection.notifications),
                ),
              ),
              IconButton(
                tooltip: 'Chat',
                icon: const Icon(Icons.forum_rounded, color: Colors.white),
                onPressed: () => _push(const ChatListPage()),
              ),
              IconButton(
                tooltip: 'Profile',
                onPressed: () => _push(const ParentProfilePage()),
                icon: CircleAvatar(
                  radius: 16,
                  backgroundColor: Colors.white24,
                  backgroundImage: url.isEmpty ? null : NetworkImage(url),
                  child: url.isEmpty
                      ? const Icon(Icons.person_rounded,
                          size: 18, color: Colors.white)
                      : null,
                ),
              ),
            ] else ...[
              IconButton(
                tooltip: 'Refresh',
                icon: const Icon(Icons.refresh_rounded, color: Colors.white),
                onPressed: _refresh,
              ),
              IconButton(
                tooltip: 'Logout',
                icon: const Icon(Icons.logout_rounded, color: Colors.white),
                onPressed: _logout,
              ),
            ],
          ]),
        ),
      );

  Widget _content(
      List<Map<String, dynamic>> children, Map<String, dynamic> selected) {
    final name = _selectedChildName ?? 'Child';
    final attendance = (selected['attendancePercent'] as num?)?.toInt() ?? 0;
    final totalDue = (selected['totalDue'] as num?)?.toInt() ?? 0;

    return RefreshIndicator(
      color: AppColors.primary,
      onRefresh: _refresh,
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 600),
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: EdgeInsets.fromLTRB(
                12, 10, 12, 24 + MediaQuery.of(context).padding.bottom),
            children: [
              _tabTitle('Your Children', Icons.family_restroom_rounded),
              const SizedBox(height: 10),
              _childSelector(children),
              const SizedBox(height: 12),
              Row(children: [
                _summary('Attendance', '$attendance%', Icons.fact_check_rounded,
                    AppColors.success, _openAttendance),
                const SizedBox(width: 8),
                _summary(
                    'Fees Due',
                    _inr(totalDue),
                    Icons.account_balance_wallet_rounded,
                    totalDue > 0 ? AppColors.danger : AppColors.success,
                    () => _openSection(ParentSection.fees)),
              ]),
              const SizedBox(height: 16),
              _tabTitle("$name's Modules", Icons.grid_view_rounded),
              const SizedBox(height: 10),
              _grid(_modules()),
            ],
          ),
        ),
      ),
    );
  }

  // One child fills the width; several peek so it is clear they scroll.
  Widget _childSelector(List<Map<String, dynamic>> children) => LayoutBuilder(
        builder: (_, box) {
          final width =
              children.length == 1 ? box.maxWidth : box.maxWidth * .82;
          return SingleChildScrollView(
            scrollDirection: Axis.horizontal,
            child: IntrinsicHeight(
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  for (var i = 0; i < children.length; i++) ...[
                    if (i > 0) const SizedBox(width: 10),
                    SizedBox(width: width, child: _childCard(children[i])),
                  ],
                ],
              ),
            ),
          );
        },
      );

  Widget _childCard(Map<String, dynamic> c) {
    final id = c['id']?.toString();
    final selected = id == _selectedChildId;
    final name = c['name']?.toString() ?? 'Child';
    final subtitle = [c['relation'], c['collegeName']]
        .where((v) => v != null && '$v'.isNotEmpty)
        .join(' · ');
    final fg = selected ? Colors.white : AppColors.textPrimary;

    return Material(
      color: Colors.transparent,
      child: InkWell(
        borderRadius: BorderRadius.circular(18),
        onTap: () => setState(() => _selectedChildId = id),
        child: Ink(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: selected ? AppColors.primaryGradient : null,
            color: selected ? null : AppColors.surface,
            borderRadius: BorderRadius.circular(18),
            border: selected ? null : Border.all(color: AppColors.border),
          ),
          child: Row(children: [
            CircleAvatar(
              radius: 24,
              backgroundColor:
                  selected ? Colors.white24 : _tint(AppColors.primary, .12),
              child: _t(
                  name.isEmpty ? 'C' : name[0].toUpperCase(),
                  18,
                  selected ? Colors.white : AppColors.primary,
                  FontWeight.w900),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  _t(name, 15, fg, FontWeight.w800, 2),
                  if (subtitle.isNotEmpty) ...[
                    const SizedBox(height: 3),
                    _t(subtitle, 12, selected ? Colors.white70 : AppColors.textMuted,
                        FontWeight.w600, 2),
                  ],
                ],
              ),
            ),
            if (selected)
              const Icon(Icons.check_circle_rounded,
                  color: Colors.white, size: 20),
          ]),
        ),
      ),
    );
  }

  Widget _tabTitle(String title, IconData icon) => Align(
        alignment: Alignment.centerLeft,
        child: ClipPath(
          clipper: _TabClipper(),
          child: Container(
            height: 36,
            constraints: const BoxConstraints(minWidth: 200, maxWidth: 300),
            padding: const EdgeInsets.only(left: 14, right: 40),
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              Icon(icon, size: 18, color: Colors.white),
              const SizedBox(width: 8),
              Flexible(child: _t(title, 14, Colors.white, FontWeight.w800)),
            ]),
          ),
        ),
      );

  List<_ModuleTile> _modules() => [
        _ModuleTile('Homework', 'Assignments & tasks', Icons.assignment_rounded,
            AppColors.primary, () => _openSection(ParentSection.homework)),
        if (moduleEnabled(ref.watch(modulesProvider), 'lesson_plan'))
          _ModuleTile(
              "Child's Lesson Plans",
              'View lesson plans',
              Icons.auto_stories_rounded,
              AppColors.primary,
              () => context.push(
                  '/college/${ref.read(authProvider).user?.collegeId ?? ''}/lesson-plans')),
        _ModuleTile('Exams', 'Examination schedule',
            Icons.assignment_turned_in_rounded, AppColors.accent,
            () => _openSection(ParentSection.exams)),
        _ModuleTile('Results', 'Marks & grades', Icons.grade_rounded,
            AppColors.success, () => _openSection(ParentSection.results)),
        _ModuleTile('Subjects', 'Enrolled subjects', Icons.menu_book_rounded,
            AppColors.purple, () => _openSection(ParentSection.subjects)),
        _ModuleTile('Attendance', 'Period-wise report',
            Icons.fact_check_rounded, AppColors.success, _openAttendance),
        _ModuleTile('Fees', 'Payments & dues',
            Icons.account_balance_wallet_rounded, AppColors.danger,
            () => _openSection(ParentSection.fees)),
        _ModuleTile('Discipline', 'Child discipline records',
            Icons.flag_rounded, AppColors.warning,
            () => _openSection(ParentSection.discipline)),
      ];

  Widget _summary(String label, String value, IconData icon, Color color,
          VoidCallback onTap) =>
      Expanded(
        child: _tappable(
          onTap,
          Padding(
            padding: const EdgeInsets.all(12),
            child: Row(children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: _tint(color, .14),
                child: Icon(icon, size: 19, color: color),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Shrinks large fee amounts instead of cutting them off.
                    FittedBox(
                        fit: BoxFit.scaleDown,
                        child: _t(value, 18, color, FontWeight.w900)),
                    _t(label, 10.5, AppColors.textPrimary, FontWeight.w700, 2),
                  ],
                ),
              ),
            ]),
          ),
        ),
      );

  Widget _grid(List<_ModuleTile> tiles) => LayoutBuilder(
        builder: (_, box) => GridView.builder(
          padding: EdgeInsets.zero,
          shrinkWrap: true,
          physics: const NeverScrollableScrollPhysics(),
          gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
            crossAxisCount: box.maxWidth >= 520 ? 3 : 2,
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            mainAxisExtent: 136,
          ),
          itemCount: tiles.length,
          itemBuilder: (_, i) {
            final m = tiles[i];
            return _tappable(
              m.onTap,
              Padding(
                padding: const EdgeInsets.all(12),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    CircleAvatar(
                      radius: 20,
                      backgroundColor: _tint(m.color, .14),
                      child: Icon(m.icon, size: 21, color: m.color),
                    ),
                    const Spacer(),
                    _t(m.label, 13.5, AppColors.textPrimary, FontWeight.w800),
                    const SizedBox(height: 2),
                    _t(m.subtitle, 11, AppColors.textMuted, FontWeight.w500, 2),
                  ],
                ),
              ),
            );
          },
        ),
      );

  Widget _message(IconData icon, String title, String text,
          {required String button, required VoidCallback onPressed}) =>
      Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(28),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            CircleAvatar(
              radius: 36,
              backgroundColor: _tint(AppColors.primary),
              child: Icon(icon, size: 36, color: AppColors.primary),
            ),
            const SizedBox(height: 16),
            _t(title, 16, AppColors.textPrimary, FontWeight.w800, 2),
            const SizedBox(height: 6),
            _t(text, 12.5, AppColors.textMuted, FontWeight.w500, 4),
            const SizedBox(height: 18),
            FilledButton(
              onPressed: onPressed,
              style: FilledButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  foregroundColor: AppColors.textOnPrimary),
              child: Text(button),
            ),
          ]),
        ),
      );
}

class _ModuleTile {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ModuleTile(
      this.label, this.subtitle, this.icon, this.color, this.onTap);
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

class _TabClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..quadraticBezierTo(s.width - 14, s.height, s.width - 40, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}