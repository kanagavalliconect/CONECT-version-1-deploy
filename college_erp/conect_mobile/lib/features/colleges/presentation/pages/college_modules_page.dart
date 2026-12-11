import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../../college_theme.dart';
import '../../data/college_api.dart';
import '../../data/college_models.dart';

class CollegeModulesPage extends ConsumerStatefulWidget {
  final String collegeId;
  const CollegeModulesPage({super.key, required this.collegeId});
  @override
  ConsumerState<CollegeModulesPage> createState() => _CollegeModulesPageState();
}

class _CollegeModulesPageState extends ConsumerState<CollegeModulesPage> {
  bool _loading = true;
  String? _error;
  String _collegeName = '';
  final Map<String, List<ModuleItem>> _byCategory = {};
  int _enabledCount = 0;
  int _totalCount = 0;
  final _searchCtrl = TextEditingController();
  String _search = '';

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
      final res = await CollegeApi.instance.modulesFor(widget.collegeId);
      final college = res['college'] as Map<String, dynamic>?;
      final cats = (res['categories'] as Map?)?.cast<String, dynamic>() ?? {};
      final byCat = <String, List<ModuleItem>>{};
      for (final entry in cats.entries) {
        byCat[entry.key] = (entry.value as List)
            .cast<Map<String, dynamic>>()
            .map(ModuleItem.fromJson)
            .toList();
      }
      if (!mounted) return;
      setState(() {
        _collegeName = college?['name']?.toString() ?? 'College';
        _byCategory
          ..clear()
          ..addAll(byCat);
        _enabledCount = (res['enabledCount'] as num?)?.toInt() ?? 0;
        _totalCount = (res['totalModules'] as num?)?.toInt() ?? 0;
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

  Future<void> _toggle(String moduleKey, bool enabled) async {
    // Optimistic update
    for (final cat in _byCategory.values) {
      for (var i = 0; i < cat.length; i++) {
        if (cat[i].moduleKey == moduleKey) {
          cat[i] = ModuleItem(
            moduleKey: cat[i].moduleKey,
            name: cat[i].name,
            description: cat[i].description,
            category: cat[i].category,
            icon: cat[i].icon,
            defaultPrice: cat[i].defaultPrice,
            isCore: cat[i].isCore,
            enabled: enabled,
            activatedAt: cat[i].activatedAt,
            expiresAt: cat[i].expiresAt,
            price: cat[i].price,
            remarks: cat[i].remarks,
          );
        }
      }
    }
    setState(() {
      _enabledCount += enabled ? 1 : -1;
    });

    try {
      await CollegeApi.instance.toggleModule(widget.collegeId, moduleKey, enabled);
      if (!mounted) return;
      // Refresh the authenticated user's profile so `modules` (and the bottom nav Feeds tab)
      // reflects the newly enabled/disabled module immediately.
      await ref.read(authProvider.notifier).refreshProfile();
      ScaffoldMessenger.of(context)
        ..hideCurrentSnackBar()
        ..showSnackBar(SnackBar(
          content: Text(enabled ? '$moduleKey enabled' : '$moduleKey disabled'),
          backgroundColor: CollegeColors.success,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ));
    } catch (e) {
      // Revert on error
      if (!mounted) return;
      _load();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        content: Text('Failed: $e'),
        backgroundColor: CollegeColors.danger,
        behavior: SnackBarBehavior.floating,
      ));
    }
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
        title: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Text('Manage Modules',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 16)),
            Text(_collegeName,
                style: TextStyle(
                    color: Colors.white.withOpacity(0.85),
                    fontWeight: FontWeight.w500,
                    fontSize: 11)),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _load,
          ),
        ],
      ),
      body: _buildBody(),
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
                  size: 44, color: CollegeColors.danger),
              const SizedBox(height: 12),
              const Text('Could not load modules',
                  style: TextStyle(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(_error!,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 12, color: CollegeColors.textMuted)),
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

    return Column(
      children: [
        _headerCard(),
        _searchBar(),
        Expanded(child: _categoryList()),
      ],
    );
  }

  Widget _headerCard() {
    final pct = _totalCount == 0 ? 0.0 : _enabledCount / _totalCount;
    return Container(
      margin: const EdgeInsets.fromLTRB(16, 16, 16, 0),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: CollegeColors.maroonGradient,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.tune, color: Colors.white, size: 20),
              const SizedBox(width: 8),
              const Expanded(
                child: Text('Module Access',
                    style: TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 15)),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.2),
                  borderRadius: BorderRadius.circular(6),
                ),
                child: Text('$_enabledCount / $_totalCount',
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 12)),
              ),
            ],
          ),
          const SizedBox(height: 12),
          ClipRRect(
            borderRadius: BorderRadius.circular(4),
            child: LinearProgressIndicator(
              value: pct,
              minHeight: 6,
              backgroundColor: Colors.white.withOpacity(0.2),
              valueColor: const AlwaysStoppedAnimation(CollegeColors.gold),
            ),
          ),
          const SizedBox(height: 6),
          Text('${(pct * 100).round()}% modules enabled for this college',
              style: TextStyle(
                  color: Colors.white.withOpacity(0.85), fontSize: 11)),
        ],
      ),
    );
  }

  Widget _searchBar() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
      child: TextField(
        controller: _searchCtrl,
        onChanged: (v) => setState(() => _search = v.trim().toLowerCase()),
        decoration: InputDecoration(
          hintText: 'Search modules…',
          prefixIcon: const Icon(Icons.search, size: 20, color: CollegeColors.maroon),
          filled: true,
          fillColor: Colors.white,
          contentPadding: const EdgeInsets.symmetric(vertical: 12, horizontal: 12),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12), borderSide: BorderSide.none),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: CollegeColors.border),
          ),
          focusedBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: CollegeColors.maroon, width: 1.5),
          ),
        ),
      ),
    );
  }

  Widget _categoryList() {
    final entries = _byCategory.entries
        .map((e) => MapEntry(
              e.key,
              e.value
                  .where((m) =>
                      _search.isEmpty ||
                      m.name.toLowerCase().contains(_search) ||
                      m.moduleKey.toLowerCase().contains(_search))
                  .toList(),
            ))
        .where((e) => e.value.isNotEmpty)
        .toList();

    if (entries.isEmpty) {
      return const Center(
        child: Padding(
          padding: EdgeInsets.all(32),
          child: Text('No modules found',
              style: TextStyle(color: CollegeColors.textMuted)),
        ),
      );
    }

    return ListView.builder(
      padding: const EdgeInsets.fromLTRB(16, 4, 16, 100),
      itemCount: entries.length,
      itemBuilder: (_, i) {
        final cat = entries[i];
        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
              child: Text(cat.key.toUpperCase(),
                  style: const TextStyle(
                      fontSize: 11,
                      fontWeight: FontWeight.w800,
                      color: CollegeColors.maroon,
                      letterSpacing: 1.2)),
            ),
            ...cat.value.map(_moduleTile),
          ],
        );
      },
    );
  }

  Widget _moduleTile(ModuleItem m) {
    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: m.enabled
              ? CollegeColors.maroon.withOpacity(0.4)
              : CollegeColors.border,
          width: m.enabled ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            padding: const EdgeInsets.all(10),
            decoration: BoxDecoration(
              color: m.enabled ? CollegeColors.maroon : CollegeColors.maroonSoft,
              borderRadius: BorderRadius.circular(10),
            ),
            child: Icon(_iconFor(m.icon),
                size: 20,
                color: m.enabled ? Colors.white : CollegeColors.maroon),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Flexible(
                      child: Text(m.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontSize: 14, fontWeight: FontWeight.w800)),
                    ),
                    if (m.isCore) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: CollegeColors.gold.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text('CORE',
                            style: TextStyle(
                                fontSize: 8,
                                fontWeight: FontWeight.w800,
                                color: CollegeColors.gold)),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(m.description,
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 11, color: CollegeColors.textMuted)),
                const SizedBox(height: 4),
                Row(
                  children: [
                    if (m.defaultPrice > 0) ...[
                      const Icon(Icons.currency_rupee,
                          size: 10, color: CollegeColors.textMuted),
                      Text('${m.defaultPrice}',
                          style: const TextStyle(
                              fontSize: 10, color: CollegeColors.textMuted)),
                      const SizedBox(width: 10),
                    ],
                    Text(m.moduleKey,
                        style: const TextStyle(
                            fontSize: 10,
                            fontFamily: 'monospace',
                            color: CollegeColors.textMuted)),
                  ],
                ),
              ],
            ),
          ),
          Switch(
            value: m.enabled,
            activeColor: CollegeColors.maroon,
            onChanged: m.isCore
                ? null
                : (v) => _toggle(m.moduleKey, v),
          ),
        ],
      ),
    );
  }

  IconData _iconFor(String? name) {
    switch (name) {
      case 'business_center': return Icons.business_center;
      case 'work_outline': return Icons.work_outline;
      case 'groups': return Icons.groups;
      case 'interests': return Icons.interests;
      case 'account_tree': return Icons.account_tree;
      case 'menu_book': return Icons.menu_book;
      case 'calendar_view_week': return Icons.calendar_view_week;
      case 'assessment': return Icons.assessment;
      case 'grading': return Icons.grading;
      default: return Icons.extension;
    }
  }
}