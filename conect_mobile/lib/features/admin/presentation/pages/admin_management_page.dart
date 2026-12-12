import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/admin/admin_ui.dart';

class AdminManagementPage extends ConsumerStatefulWidget {
  final int initialTab;
  const AdminManagementPage({super.key, this.initialTab = 0});

  @override
  ConsumerState<AdminManagementPage> createState() =>
      _AdminManagementPageState();
}

class _AdminManagementPageState extends ConsumerState<AdminManagementPage>
    with SingleTickerProviderStateMixin {
  late final TabController _tabs;

  static const _tabTitles = ['Modules', 'Payments', 'Reports', 'Settings'];
  static const _tabIcons = [
    Icons.extension_outlined,
    Icons.payments_outlined,
    Icons.insights_outlined,
    Icons.settings_outlined,
  ];

  @override
  void initState() {
    super.initState();
    _tabs = TabController(
      length: _tabTitles.length,
      vsync: this,
      initialIndex: widget.initialTab.clamp(0, _tabTitles.length - 1),
    );
    _tabs.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _tabs.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    return Scaffold(
      backgroundColor: t.background,
      appBar: PreferredSize(
        preferredSize: const Size.fromHeight(140),
        child: Container(
          decoration: BoxDecoration(
            color: t.primary,
            border: Border(bottom: BorderSide(color: t.border)),
          ),
          child: SafeArea(
            bottom: false,
            child: Column(
              children: [
                // Top bar with back + title
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 12, 16, 12),
                  child: Row(
                    children: [
                      // White back button
                      IconButton(
                        onPressed: () {
                          if (context.canPop()) {
                            context.pop();
                          } else {
                            context.go('/admin/dashboard');
                          }
                        },
                        icon: const Icon(Icons.arrow_back_rounded,
                            color: Colors.white),
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Platform Management',
                        style: TextStyle(
                          color: t.textOnPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w600,
                          letterSpacing: -0.3,
                        ),
                      ),
                    ],
                  ),
                ),
                // Tab bar
                TabBar(
                  controller: _tabs,
                  isScrollable: true,
                  tabAlignment: TabAlignment.start,
                  indicatorColor: Colors.white,
                  indicatorWeight: 3,
                  labelColor: Colors.white,
                  unselectedLabelColor: Colors.white.withOpacity(0.65),
                  dividerColor: Colors.transparent,
                  labelStyle: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600),
                  unselectedLabelStyle: const TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w500),
                  tabs: List.generate(
                    _tabTitles.length,
                    (i) => Tab(
                      height: 64,
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(_tabIcons[i],
                              size: 22,
                              color: _tabs.index == i
                                  ? Colors.white
                                  : Colors.white.withOpacity(0.65)),
                          const SizedBox(height: 6),
                          Text(_tabTitles[i]),
                        ],
                      ),
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
      body: TabBarView(
        controller: _tabs,
        children: const [
          _ModulesTab(),
          _PaymentsTab(),
          _ReportsTab(),
          _SettingsTab(),
        ],
      ),
    );
  }
}

// ─── MODULES TAB ───
class _ModulesTab extends ConsumerWidget {
  const _ModulesTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return ListView(
      padding: const EdgeInsets.all(AdminSpacing.xxl),
      children: [
        AdminCard(
          child: Row(
            children: [
              Icon(Icons.extension_outlined, color: t.primary, size: 24),
              const SizedBox(width: AdminSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Module Management', style: AdminText.bodyStrong(t)),
                    Text('Enable or disable modules for institutions',
                        style: AdminText.caption(t)),
                  ],
                ),
              ),
              AdminButton(
                label: 'Open',
                icon: Icons.arrow_forward,
                onPressed: () => context.push('/admin/modules'),
              ),
            ],
          ),
        ),
        const SizedBox(height: AdminSpacing.lg),
        AdminCard(
          child: Row(
            children: [
              Icon(Icons.card_membership_outlined, color: t.primary, size: 24),
              const SizedBox(width: AdminSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Subscription & Plans',
                        style: AdminText.bodyStrong(t)),
                    Text('Manage subscription tiers',
                        style: AdminText.caption(t)),
                  ],
                ),
              ),
              AdminButton(
                label: 'Open',
                icon: Icons.arrow_forward,
                onPressed: () => context.push('/admin/subscriptions'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── PAYMENTS TAB ───
class _PaymentsTab extends ConsumerWidget {
  const _PaymentsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return ListView(
      padding: const EdgeInsets.all(AdminSpacing.xxl),
      children: [
        AdminCard(
          child: Row(
            children: [
              Icon(Icons.payments_outlined, color: t.primary, size: 24),
              const SizedBox(width: AdminSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('All Payments', style: AdminText.bodyStrong(t)),
                    Text('View transaction history',
                        style: AdminText.caption(t)),
                  ],
                ),
              ),
              AdminButton(
                label: 'View',
                icon: Icons.arrow_forward,
                onPressed: () => context.push('/admin/payments'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── REPORTS TAB ───
class _ReportsTab extends ConsumerWidget {
  const _ReportsTab();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return ListView(
      padding: const EdgeInsets.all(AdminSpacing.xxl),
      children: [
        AdminCard(
          child: Row(
            children: [
              Icon(Icons.insights_outlined, color: t.primary, size: 24),
              const SizedBox(width: AdminSpacing.md),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Platform Analytics', style: AdminText.bodyStrong(t)),
                    Text('Revenue, growth and adoption',
                        style: AdminText.caption(t)),
                  ],
                ),
              ),
              AdminButton(
                label: 'View',
                icon: Icons.arrow_forward,
                onPressed: () => context.push('/admin/reports'),
              ),
            ],
          ),
        ),
      ],
    );
  }
}

// ─── SETTINGS TAB ───
class _SettingsTab extends ConsumerStatefulWidget {
  const _SettingsTab();

  @override
  ConsumerState<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends ConsumerState<_SettingsTab> {
  bool _maintenanceMode = false;
  bool _emailNotifications = true;

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    return ListView(
      padding: const EdgeInsets.all(AdminSpacing.xxl),
      children: [
        Text('General Configuration', style: AdminText.sectionTitle(t)),
        const SizedBox(height: AdminSpacing.lg),
        AdminCard(
          child: Column(
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Maintenance Mode',
                            style: AdminText.bodyStrong(t)),
                        Text('Take the platform offline for updates.',
                            style: AdminText.caption(t)),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _maintenanceMode,
                    activeColor: t.primary,
                    onChanged: (v) => setState(() => _maintenanceMode = v),
                  ),
                ],
              ),
              const Divider(height: AdminSpacing.xxl),
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Email Notifications',
                            style: AdminText.bodyStrong(t)),
                        Text('Send automated emails for payments.',
                            style: AdminText.caption(t)),
                      ],
                    ),
                  ),
                  Switch.adaptive(
                    value: _emailNotifications,
                    activeColor: t.primary,
                    onChanged: (v) => setState(() => _emailNotifications = v),
                  ),
                ],
              ),
            ],
          ),
        ),
        const SizedBox(height: AdminSpacing.xxl),
        AdminButton(
          label: 'Save Changes',
          icon: Icons.check,
          expand: true,
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: const Text('Settings saved'),
                backgroundColor: t.textPrimary,
                behavior: SnackBarBehavior.floating,
              ),
            );
          },
        ),
      ],
    );
  }
}
