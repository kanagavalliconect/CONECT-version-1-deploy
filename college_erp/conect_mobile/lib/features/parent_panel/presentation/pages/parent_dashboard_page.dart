import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../chat/presentation/pages/chat_list_page.dart';
import '../../data/parent_repository.dart';
import '../widgets/parent_dashboard_widgets.dart';
import 'parent_attendance_page.dart';
import 'parent_profile_page.dart';
import 'parent_section_page.dart';

/// Parent Campus dashboard.
///
/// When [embedded] is true it is rendered inside `ParentHomeShell` (no own
/// AppBar / bottom nav). Shows a top bar (bell + profile), the parent's children
/// (son / daughter) as selectable cards, and the selected child's modules.
class ParentDashboardPage extends ConsumerStatefulWidget {
  final bool embedded;
  const ParentDashboardPage({super.key, this.embedded = false});

  @override
  ConsumerState<ParentDashboardPage> createState() => _ParentDashboardPageState();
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

  Future<Map<String, dynamic>> _load() =>
      parentRepositoryProvider.dashboard();

  Future<void> _refresh() async {
    setState(() => _future = _load());
    await _future;
  }

  Future<void> _logout() async {
    await ref.read(authProvider.notifier).logout();
    if (mounted) context.go('/login');
  }

  void _openSection(ParentSection s) {
    Navigator.of(context).push(
      MaterialPageRoute(
          builder: (_) => ParentSectionPage(section: s, childId: _selectedChildId)),
    );
  }

  void _openProfile() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ParentProfilePage()),
    );
  }

  void _openChat() {
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => const ChatListPage()),
    );
  }

  void _openAttendance() {
    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ParentAttendancePage(
          childId: _selectedChildId,
          childName: _selectedChildName ?? 'Child',
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (widget.embedded) return _embeddedBody();

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Parent Panel',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh_rounded),
            tooltip: 'Refresh',
            onPressed: _refresh,
          ),
          IconButton(
            icon: const Icon(Icons.logout_rounded),
            tooltip: 'Logout',
            onPressed: _logout,
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: _embeddedBody(),
    );
  }

  Widget _embeddedBody() {
    return ColoredBox(
      color: AppColors.surfaceAlt,
      child: SafeArea(
        bottom: false,
        child: RefreshIndicator(
          color: AppColors.primary,
          onRefresh: _refresh,
          child: FutureBuilder<Map<String, dynamic>>(
            future: _future,
            builder: (context, snapshot) {
              if (snapshot.connectionState == ConnectionState.waiting) {
                return const Center(
                    child: CircularProgressIndicator(color: AppColors.primary));
              }
              final data = snapshot.data ?? const {};
              if (data['hasChild'] != true) {
                return _noChild();
              }
              return _buildBody(data);
            },
          ),
        ),
      ),
    );
  }

  Widget _noChild() {
    return ListView(
      padding: const EdgeInsets.all(24),
      children: const [
        SizedBox(height: 120),
        Icon(Icons.info_outline_rounded, size: 48, color: AppColors.textMuted),
        SizedBox(height: 12),
        Center(
          child: Text(
            'No student is linked to this parent account yet. Please contact the college office.',
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.textMuted, fontSize: 14),
          ),
        ),
      ],
    );
  }

  Widget _buildBody(Map<String, dynamic> data) {
    final children = (data['children'] as List?) ?? const [];
    if (children.isEmpty) return _noChild();

    // Resolve selected child (keep current selection if still valid).
    Map<String, dynamic> selected;
    try {
      selected = children.firstWhere(
              (c) => (c as Map)['id'] == _selectedChildId) as Map<String, dynamic>;
    } catch (_) {
      selected = (children.first as Map).cast<String, dynamic>();
    }
    _selectedChildId = selected['id']?.toString();

    final name = selected['name']?.toString() ?? 'Child';
    _selectedChildName = name;
    final relation = selected['relation']?.toString();
    final collegeName = selected['collegeName']?.toString();
    final attendance = (selected['attendancePercent'] as num?)?.toInt() ?? 0;
    final totalDue = (selected['totalDue'] as num?)?.toInt() ?? 0;
    final user = ref.watch(authProvider).user;

    return ListView(
      padding: EdgeInsets.fromLTRB(
        16, 10, 16, 10 + MediaQuery.of(context).padding.bottom,
      ),
      children: [
        ParentTopBar(
          name: user?.name ?? 'Parent',
          avatarUrl: user?.avatarUrl,
          onProfileTap: _openProfile,
          onChatTap: _openChat,
          bell: ParentNotificationsBell(
            childId: _selectedChildId,
            onTap: () => _openSection(ParentSection.notifications),
          ),
        ),
        const SizedBox(height: 18),
        const Text('Your Children',
            style: TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        const SizedBox(height: 12),
        SizedBox(
          height: 150,
          child: ListView.separated(
            scrollDirection: Axis.horizontal,
            itemCount: children.length,
            separatorBuilder: (_, __) => const SizedBox(width: 12),
            itemBuilder: (_, i) {
              final c = (children[i] as Map).cast<String, dynamic>();
              final cid = c['id']?.toString();
              return ParentChildCard(
                name: c['name']?.toString() ?? 'Child',
                relation: c['relation']?.toString(),
                college: c['collegeName']?.toString(),
                attendancePercent: (c['attendancePercent'] as num?)?.toInt() ?? 0,
                totalDue: (c['totalDue'] as num?)?.toInt() ?? 0,
                selected: cid == _selectedChildId,
                onTap: () => setState(() => _selectedChildId = cid),
              );
            },
          ),
        ),
        const SizedBox(height: 18),
        Row(
          children: [
            Expanded(
              child: ParentStatCard(
                label: '$name · Attendance',
                value: '$attendance%',
                icon: Icons.fact_check_rounded,
                color: AppColors.success,
                onTap: _openAttendance,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: ParentStatCard(
                label: '$name · Fees Due',
                value: _inr(totalDue),
                icon: Icons.account_balance_wallet_rounded,
                color: totalDue > 0 ? AppColors.danger : AppColors.success,
                onTap: () => _openSection(ParentSection.fees),
              ),
            ),
          ],
        ),
        const SizedBox(height: 20),
        Text('$name\'s Modules',
            style: const TextStyle(
                fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
        const SizedBox(height: 12),
        _modulesGrid(),
      ],
    );
  }

  Widget _modulesGrid() {
    final modules = <_ModuleTile>[
      _ModuleTile('Homework', 'Assignments & tasks', Icons.assignment_rounded,
          AppColors.primary, () => _openSection(ParentSection.homework)),
      _ModuleTile('Exams', 'Examination schedule', Icons.assignment_turned_in_rounded,
          AppColors.accent, () => _openSection(ParentSection.exams)),
      _ModuleTile('Results', 'Marks & grades', Icons.grade_rounded,
          AppColors.success, () => _openSection(ParentSection.results)),
      _ModuleTile('Subjects', 'Enrolled subjects', Icons.menu_book_rounded,
          AppColors.purple, () => _openSection(ParentSection.subjects)),
      _ModuleTile('Attendance', 'Period-wise report', Icons.fact_check_rounded,
          AppColors.success, _openAttendance),
      _ModuleTile('Fees', 'Payments & dues', Icons.account_balance_wallet_rounded,
          AppColors.danger, () => _openSection(ParentSection.fees)),
      _ModuleTile('Discipline', 'Child discipline records', Icons.flag_rounded,
          AppColors.warning, () => _openSection(ParentSection.discipline)),
    ];

    return GridView.count(
      crossAxisCount: 2,
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      mainAxisSpacing: 12,
      crossAxisSpacing: 12,
      mainAxisExtent: 150,
      children: [
        for (final m in modules)
          ParentModuleCard(
            title: m.label,
            subtitle: m.subtitle,
            icon: m.icon,
            color: m.color,
            onTap: m.onTap,
          ),
      ],
    );
  }

  String _inr(int amount) {
    final s = amount.toString();
    final buf = StringBuffer();
    for (int i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) buf.write(',');
      buf.write(s[i]);
    }
    return '₹$buf';
  }
}

class _ModuleTile {
  final String label;
  final String subtitle;
  final IconData icon;
  final Color color;
  final VoidCallback onTap;
  const _ModuleTile(this.label, this.subtitle, this.icon, this.color, this.onTap);
}