import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../college_theme.dart';
import '../../data/college_api.dart';
import '../../data/college_models.dart';

class AllCollegesPage extends StatefulWidget {
  const AllCollegesPage({super.key});

  @override
  State<AllCollegesPage> createState() => _AllCollegesPageState();
}

class _AllCollegesPageState extends State<AllCollegesPage> {
  final _searchCtrl = TextEditingController();
  String _search = '';
  String _statusFilter = 'All';
  String _sortBy = 'Recent';

  List<CollegeListItem> _colleges = [];
  CollegeStats _stats = CollegeStats.empty();
  bool _loading = true;
  String? _error;

  static const _statuses = ['All', 'ACTIVE', 'PENDING', 'SUSPENDED'];
  static const _sortOptions = ['Recent', 'Name A→Z', 'Name Z→A', 'Most Users', 'Most Modules'];

  @override
  void initState() {
    super.initState();
    _load();
  }

  @override
  void dispose() {
    _searchCtrl.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        CollegeApi.instance.list(),
        CollegeApi.instance.stats(),
      ]);
      if (!mounted) return;
      setState(() {
        _colleges = results[0] as List<CollegeListItem>;
        _stats = results[1] as CollegeStats;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  List<CollegeListItem> get _filtered {
    var list = _colleges;
    if (_search.isNotEmpty) {
      final q = _search.toLowerCase();
      list = list.where((c) =>
          c.name.toLowerCase().contains(q) ||
          c.code.toLowerCase().contains(q) ||
          (c.city ?? '').toLowerCase().contains(q) ||
          (c.affiliatedUniversity ?? '').toLowerCase().contains(q)).toList();
    }
    if (_statusFilter != 'All') {
      list = list.where((c) => c.status == _statusFilter).toList();
    }
    switch (_sortBy) {
      case 'Name A→Z':
        list = [...list]..sort((a, b) => a.name.compareTo(b.name));
        break;
      case 'Name Z→A':
        list = [...list]..sort((a, b) => b.name.compareTo(a.name));
        break;
      case 'Most Users':
        list = [...list]..sort((a, b) => b.studentCount.compareTo(a.studentCount));
        break;
      case 'Most Modules':
        list = [...list]..sort((a, b) => b.modulesEnabled.compareTo(a.modulesEnabled));
        break;
      default:
        list = [...list]..sort((a, b) => b.createdAt.compareTo(a.createdAt));
    }
    return list;
  }

  Future<void> _changeStatus(CollegeListItem college, String newStatus) async {
    try {
      await CollegeApi.instance.updateStatus(college.id, newStatus);
      if (!mounted) return;
      _snack('Status updated to $newStatus');
      _load();
    } catch (e) {
      if (!mounted) return;
      _snack('Failed: $e', isError: true);
    }
  }

  Future<void> _deleteCollege(CollegeListItem college) async {
    final shouldDelete = await showDialog<bool>(
      context: context,
      builder: (d) => AlertDialog(
        title: const Text('Delete College?'),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              'Delete "${college.name}" (${college.code})?',
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 12),
            const Text(
              'This will soft-delete the college and remove all its admins. '
              'Students, staff, and users will be orphaned unless transferred first.',
              style: TextStyle(fontSize: 12, color: CollegeColors.textMuted),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Checkbox(
                  value: false,
                  onChanged: (_) {},
                ),
                const Expanded(
                  child: Text(
                    'Force delete (ignore dependent records)',
                    style: TextStyle(fontSize: 11),
                  ),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(d, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(
              backgroundColor: CollegeColors.danger,
            ),
            onPressed: () => Navigator.pop(d, true),
            child: const Text('Delete', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
    if (shouldDelete != true || !mounted) return;

    setState(() => _loading = true);
    try {
      await CollegeApi.instance.deleteCollege(college.id, force: shouldDelete == true);
      if (!mounted) return;
      _snack('College deleted', isError: false);
      _load();
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _snack('Failed: $e', isError: true);
    }
  }

  void _snack(String msg, {bool isError = false}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(
        content: Text(msg),
        backgroundColor: isError ? CollegeColors.danger : CollegeColors.success,
        behavior: SnackBarBehavior.floating,
      ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CollegeColors.background,
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'College Management',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Add College',
            icon: const Icon(Icons.add_circle_outline, color: Colors.white),
            onPressed: () => context.push('/admin/colleges/create').then((_) => _load()),
          ),
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _load,
          ),
        ],
      ),
      body: Column(
        children: [
          _buildStatsStrip(),
          _buildSearchAndSort(),
          _buildStatusChips(),
          Expanded(child: _buildBody()),
        ],
      ),
    );
  }

  Widget _buildStatsStrip() {
    return Container(
      color: Colors.white,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 14),
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: Row(
          children: [
            _statTile('Total', _stats.total, CollegeColors.maroon, Icons.account_balance_rounded),
            const SizedBox(width: 8),
            _statTile('Active', _stats.active, CollegeColors.success, Icons.check_circle_outline),
            const SizedBox(width: 8),
            _statTile('Pending', _stats.pending, CollegeColors.warning, Icons.hourglass_empty),
            const SizedBox(width: 8),
            _statTile('Suspended', _stats.suspended, CollegeColors.danger, Icons.pause_circle_outline),
            const SizedBox(width: 8),
            _statTile('Expired', _stats.expired, CollegeColors.textMuted, Icons.event_busy),
            const SizedBox(width: 8),
            _statTile('Users', _stats.totalUsers, CollegeColors.gold, Icons.people_outline),
          ],
        ),
      ),
    );
  }

  Widget _statTile(String label, int value, Color color, IconData icon) {
    return Container(
      width: 108,
      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.25)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 14, color: color),
              const SizedBox(width: 4),
              Expanded(
                child: Text(label,
                    style: TextStyle(
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        color: color),
                    overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Text('$value',
              style: TextStyle(
                  fontSize: 20, fontWeight: FontWeight.w800, color: color)),
        ],
      ),
    );
  }

  Widget _buildSearchAndSort() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 6),
      child: Row(
        children: [
          Expanded(
            child: TextField(
              controller: _searchCtrl,
              onChanged: (v) => setState(() => _search = v.trim()),
              decoration: InputDecoration(
                hintText: 'Search college, code, city, university…',
                hintStyle:
                    const TextStyle(fontSize: 13, color: CollegeColors.textMuted),
                prefixIcon:
                    const Icon(Icons.search_rounded, color: CollegeColors.maroon, size: 20),
                suffixIcon: _searchCtrl.text.isNotEmpty
                    ? IconButton(
                        icon: const Icon(Icons.close, size: 18),
                        onPressed: () {
                          _searchCtrl.clear();
                          setState(() => _search = '');
                        },
                      )
                    : null,
                filled: true,
                fillColor: Colors.white,
                contentPadding:
                    const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide.none,
                ),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: CollegeColors.border),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide:
                      const BorderSide(color: CollegeColors.maroon, width: 1.5),
                ),
              ),
            ),
          ),
          const SizedBox(width: 8),
          PopupMenuButton<String>(
            tooltip: 'Sort',
            icon: Container(
              padding: const EdgeInsets.all(11),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: CollegeColors.border),
              ),
              child: const Icon(Icons.sort_rounded,
                  size: 20, color: CollegeColors.maroon),
            ),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            onSelected: (v) => setState(() => _sortBy = v),
            itemBuilder: (_) => _sortOptions
                .map((s) => PopupMenuItem(
                      value: s,
                      child: Row(
                        children: [
                          Icon(
                            _sortBy == s
                                ? Icons.radio_button_checked
                                : Icons.radio_button_off,
                            size: 16,
                            color: CollegeColors.maroon,
                          ),
                          const SizedBox(width: 8),
                          Text(s),
                        ],
                      ),
                    ))
                .toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildStatusChips() {
    return SizedBox(
      height: 44,
      child: ListView.separated(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 4),
        scrollDirection: Axis.horizontal,
        itemCount: _statuses.length,
        separatorBuilder: (_, __) => const SizedBox(width: 8),
        itemBuilder: (_, i) {
          final s = _statuses[i];
          final active = _statusFilter == s;
          return GestureDetector(
            onTap: () {
              HapticFeedback.selectionClick();
              setState(() => _statusFilter = s);
            },
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
              decoration: BoxDecoration(
                color: active ? CollegeColors.maroon : Colors.white,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(
                    color: active ? CollegeColors.maroon : CollegeColors.border),
              ),
              child: Text(
                s,
                style: TextStyle(
                  color: active ? Colors.white : CollegeColors.textPrimary,
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: CollegeColors.maroon),
      );
    }
    if (_error != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.cloud_off_rounded,
                  size: 48, color: CollegeColors.danger),
              const SizedBox(height: 12),
              const Text('Could not load colleges',
                  style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
              const SizedBox(height: 6),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 12, color: CollegeColors.textMuted)),
              const SizedBox(height: 16),
              FilledButton.icon(
                style: FilledButton.styleFrom(
                    backgroundColor: CollegeColors.maroon),
                onPressed: _load,
                icon: const Icon(Icons.refresh, size: 18),
                label: const Text('Retry'),
              ),
            ],
          ),
        ),
      );
    }
    final list = _filtered;
    if (list.isEmpty) return _emptyState();

    return RefreshIndicator(
      color: CollegeColors.maroon,
      onRefresh: _load,
      child: ListView.builder(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        itemCount: list.length,
        itemBuilder: (_, i) => _CollegeCard(
          college: list[i],
          onChanged: _load,
          onStatusChange: (s) => _changeStatus(list[i], s),
          onDelete: () => _deleteCollege(list[i]),
        ),
      ),
    );
  }

  Widget _emptyState() {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                  color: CollegeColors.maroonSoft, shape: BoxShape.circle),
              child: const Icon(Icons.account_balance_outlined,
                  size: 48, color: CollegeColors.maroon),
            ),
            const SizedBox(height: 16),
            const Text('No colleges yet',
                style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            const Text('Register your first college to get started',
                style: TextStyle(fontSize: 13, color: CollegeColors.textMuted)),
            const SizedBox(height: 20),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: CollegeColors.maroon,
                minimumSize: const Size(200, 48),
              ),
              onPressed: () =>
                  context.push('/admin/colleges/create').then((_) => _load()),
              icon: const Icon(Icons.add),
              label: const Text('Add College'),
            ),
          ],
        ),
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════
// CARD
// ══════════════════════════════════════════════════════════════════════════
class _CollegeCard extends StatelessWidget {
  final CollegeListItem college;
  final VoidCallback onChanged;
  final Function(String) onStatusChange;
  final VoidCallback onDelete;

  const _CollegeCard({
    required this.college,
    required this.onChanged,
    required this.onStatusChange,
    required this.onDelete,
  });

  @override
  Widget build(BuildContext context) {
    final statusColor = CollegeColors.statusColor(college.status);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: CollegeColors.border),
        boxShadow: [
          BoxShadow(
            color: CollegeColors.maroon.withOpacity(0.04),
            blurRadius: 8,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          borderRadius: BorderRadius.circular(16),
          onTap: () =>
              context.push('/admin/colleges/${college.id}').then((_) => onChanged()),
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _logo(),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(college.name,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 15, fontWeight: FontWeight.w800)),
                          const SizedBox(height: 3),
                          Text('${college.code} · ${college.type}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 11, color: CollegeColors.textMuted)),
                          if (college.affiliatedUniversity != null &&
                              college.affiliatedUniversity!.isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(
                                  'Affil: ${college.affiliatedUniversity}',
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 11,
                                      color: CollegeColors.textMuted)),
                            ),
                          if ((college.city ?? '').isNotEmpty ||
                              (college.state ?? '').isNotEmpty)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Row(
                                children: [
                                  const Icon(Icons.place_outlined,
                                      size: 11,
                                      color: CollegeColors.textMuted),
                                  const SizedBox(width: 3),
                                  Expanded(
                                    child: Text(
                                      [college.city, college.state]
                                          .where((e) =>
                                              e != null && e!.isNotEmpty)
                                          .join(', '),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 11,
                                          color: CollegeColors.textMuted),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 8, vertical: 4),
                          decoration: BoxDecoration(
                            color: statusColor.withOpacity(0.12),
                            borderRadius: BorderRadius.circular(6),
                          ),
                          child: Text(
                            college.status,
                            style: TextStyle(
                                fontSize: 9,
                                fontWeight: FontWeight.w800,
                                color: statusColor,
                                letterSpacing: 0.3),
                          ),
                        ),
                        const SizedBox(height: 4),
                        _menu(context),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                _statsRow(),
                if (college.subscriptionEnd != null) ...[
                  const SizedBox(height: 8),
                  _expiryBadge(),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _logo() {
    if (college.logoUrl != null && college.logoUrl!.startsWith('data:image')) {
      try {
        return ClipRRect(
          borderRadius: BorderRadius.circular(12),
          child: Image.memory(
            Uri.parse(college.logoUrl!).data!.contentAsBytes(),
            width: 52,
            height: 52,
            fit: BoxFit.cover,
          ),
        );
      } catch (_) {}
    }
    return Container(
      width: 52,
      height: 52,
      decoration: BoxDecoration(
        gradient: CollegeColors.maroonGradient,
        borderRadius: BorderRadius.circular(12),
      ),
      child: const Icon(Icons.account_balance_rounded,
          color: Colors.white, size: 26),
    );
  }

  Widget _menu(BuildContext context) {
    return PopupMenuButton<String>(
      icon: const Icon(Icons.more_vert,
          color: CollegeColors.textMuted, size: 20),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
      onSelected: (v) {
        HapticFeedback.selectionClick();
        switch (v) {
          case 'details':
            context
                .push('/admin/colleges/${college.id}')
                .then((_) => onChanged());
            break;
          case 'modules':
            context
                .push('/admin/colleges/${college.id}/modules')
                .then((_) => onChanged());
            break;
          case 'activate':
            onStatusChange('ACTIVE');
            break;
          case 'suspend':
            onStatusChange('SUSPENDED');
            break;
          case 'pending':
            onStatusChange('PENDING');
            break;
          case 'delete':
            onDelete();
            break;
        }
      },
      itemBuilder: (_) => [
        const PopupMenuItem(
          value: 'details',
          child: Row(children: [
            Icon(Icons.info_outline, size: 18),
            SizedBox(width: 8),
            Text('View Details'),
          ]),
        ),
        const PopupMenuItem(
          value: 'modules',
          child: Row(children: [
            Icon(Icons.tune, size: 18),
            SizedBox(width: 8),
            Text('Manage Modules'),
          ]),
        ),
        const PopupMenuDivider(),
        if (college.status != 'ACTIVE')
          const PopupMenuItem(
            value: 'activate',
            child: Row(children: [
              Icon(Icons.check_circle_outline,
                  size: 18, color: CollegeColors.success),
              SizedBox(width: 8),
              Text('Activate'),
            ]),
          ),
        if (college.status != 'SUSPENDED')
          const PopupMenuItem(
            value: 'suspend',
            child: Row(children: [
              Icon(Icons.pause_circle_outline,
                  size: 18, color: CollegeColors.danger),
              SizedBox(width: 8),
              Text('Suspend'),
            ]),
          ),
        if (college.status != 'PENDING')
          const PopupMenuItem(
            value: 'pending',
            child: Row(children: [
              Icon(Icons.hourglass_empty,
                  size: 18, color: CollegeColors.warning),
              SizedBox(width: 8),
              Text('Mark Pending'),
            ]),
          ),
        const PopupMenuDivider(),
        const PopupMenuItem(
          value: 'delete',
          child: Row(children: [
            Icon(Icons.delete_outline,
                size: 18, color: CollegeColors.danger),
            SizedBox(width: 8),
            Text('Delete College',
                style: TextStyle(color: CollegeColors.danger, fontWeight: FontWeight.w700)),
          ]),
        ),
      ],
    );
  }

  Widget _statsRow() {
    return Row(
      children: [
        _miniStat(Icons.people_outline, '${college.studentCount} users'),
        const SizedBox(width: 10),
        _miniStat(Icons.tune, '${college.modulesEnabled} modules'),
        const SizedBox(width: 10),
        _miniStat(Icons.workspace_premium_outlined, college.subscriptionPlan),
      ],
    );
  }

  Widget _miniStat(IconData icon, String text) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
        decoration: BoxDecoration(
          color: CollegeColors.maroonSoft,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Row(
          children: [
            Icon(icon, size: 12, color: CollegeColors.maroon),
            const SizedBox(width: 4),
            Expanded(
              child: Text(
                text,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    color: CollegeColors.maroon),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _expiryBadge() {
    final daysLeft = college.subscriptionEnd!.difference(DateTime.now()).inDays;
    final color = daysLeft < 0
        ? CollegeColors.danger
        : daysLeft < 30
            ? CollegeColors.warning
            : CollegeColors.success;
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(6),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(Icons.calendar_today_outlined, size: 11, color: color),
          const SizedBox(width: 5),
          Text(
            daysLeft < 0
                ? 'Expired ${DateFormat('MMM dd').format(college.subscriptionEnd!)}'
                : 'Expires ${DateFormat('MMM dd, yyyy').format(college.subscriptionEnd!)}',
            style: TextStyle(
                fontSize: 10, fontWeight: FontWeight.w700, color: color),
          ),
        ],
      ),
    );
  }
}