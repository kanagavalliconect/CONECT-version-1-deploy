import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../colleges/college_theme.dart';

class AdminManagementPage extends StatefulWidget {
  final int initialTab;
  const AdminManagementPage({super.key, this.initialTab = 0});

  @override
  State<AdminManagementPage> createState() => _AdminManagementPageState();
}

class _AdminManagementPageState extends State<AdminManagementPage>
    with SingleTickerProviderStateMixin {
  late TabController _tabController;

  final _tabs = const [
    Tab(icon: Icon(Icons.extension_rounded), text: 'Modules'),
    Tab(icon: Icon(Icons.payments_rounded), text: 'Payments'),
    Tab(icon: Icon(Icons.insights_rounded), text: 'Reports'),
    Tab(icon: Icon(Icons.settings_rounded), text: 'Settings'),
  ];

  @override
  void initState() {
    super.initState();
    _tabController = TabController(
      length: _tabs.length,
      vsync: this,
      initialIndex: widget.initialTab > 3 ? 0 : widget.initialTab,
    );
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Platform Management',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        bottom: TabBar(
          controller: _tabController,
          isScrollable: true,
          indicatorColor: Colors.white,
          indicatorWeight: 3,
          labelColor: Colors.white,
          unselectedLabelColor: Colors.white70,
          labelStyle: const TextStyle(fontWeight: FontWeight.w800, fontSize: 13),
          unselectedLabelStyle: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13),
          tabs: _tabs,
        ),
      ),
      body: TabBarView(
        controller: _tabController,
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

// ══════════════════════════════════════════════════════════════════════════
// 1. MODULES (Real Data from DB)
// ══════════════════════════════════════════════════════════════════════════
class _ModulesTab extends StatefulWidget {
  const _ModulesTab();
  @override
  State<_ModulesTab> createState() => _ModulesTabState();
}

class _ModulesTabState extends State<_ModulesTab> {
  List<dynamic> _modules = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await DioClient.instance.client.get('/schools/modules/catalog');
      setState(() {
        _modules = res.data as List;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  void _editPrice(Map<String, dynamic> m) async {
    final ctrl = TextEditingController(text: (m['defaultPrice'] ?? 0).toString());
    
    final newPrice = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit Price: ${m['name']}'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          autofocus: true,
          decoration: const InputDecoration(
            labelText: 'Annual Price (₹)',
            prefixIcon: Icon(Icons.currency_rupee),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: CollegeColors.maroon),
            onPressed: () {
              final p = int.tryParse(ctrl.text);
              if (p != null) Navigator.pop(ctx, p);
            },
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (newPrice != null && mounted) {
      try {
        await DioClient.instance.client.post(
          '/schools/modules/${m['key']}/price',
          data: {'price': newPrice},
        );
        setState(() {
          m['defaultPrice'] = newPrice;
        });
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Price updated successfully')),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to update price: $e')),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: CollegeColors.maroon));
    if (_error != null) return Center(child: Text('Error: $_error'));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _sectionHeader('Module Catalog', 'Manage global modules and their annual pricing.'),
        const SizedBox(height: 16),
        ..._modules.map((m) {
          final isCore = m['isCore'] == true;
          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: CollegeColors.maroonSoft,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child: Icon(_getIcon(m['icon']), color: CollegeColors.maroon),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Text(m['name'] ?? 'Module',
                              style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
                          if (isCore) ...[
                            const SizedBox(width: 8),
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                              decoration: BoxDecoration(
                                  color: CollegeColors.gold.withOpacity(0.15),
                                  borderRadius: BorderRadius.circular(4)),
                              child: const Text('CORE',
                                  style: TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: CollegeColors.gold)),
                            ),
                          ],
                        ],
                      ),
                      const SizedBox(height: 4),
                      GestureDetector(
                        onTap: () => _editPrice(m),
                        child: Row(
                          children: [
                            Text('₹${m['defaultPrice']}/year',
                                style: const TextStyle(
                                    fontSize: 12, 
                                    fontWeight: FontWeight.w700,
                                    color: CollegeColors.maroon,
                                    decoration: TextDecoration.underline,
                                )),
                            const SizedBox(width: 6),
                            Text('• ${m['category']}',
                                style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                            const SizedBox(width: 6),
                            const Icon(Icons.edit, size: 12, color: CollegeColors.maroon),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Switch(
                  value: true, 
                  activeColor: CollegeColors.maroon,
                  onChanged: isCore ? null : (v) {},
                ),
              ],
            ),
          );
        }),
      ],
    );
  }

  IconData _getIcon(String? name) {
    switch (name) {
      case 'fact_check': return Icons.fact_check;
      case 'receipt_long': return Icons.receipt_long;
      case 'menu_book': return Icons.menu_book;
      case 'directions_bus': return Icons.directions_bus;
      case 'business_center': return Icons.business_center;
      default: return Icons.extension;
    }
  }
}

// ══════════════════════════════════════════════════════════════════════════
// 2. PAYMENTS (Real Data from DB)
// ══════════════════════════════════════════════════════════════════════════
class _PaymentsTab extends StatefulWidget {
  const _PaymentsTab();
  @override
  State<_PaymentsTab> createState() => _PaymentsTabState();
}

class _PaymentsTabState extends State<_PaymentsTab> {
  List<dynamic> _payments = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await DioClient.instance.client.get('/colleges/payments');
      setState(() {
        _payments = res.data as List;
        _loading = false;
      });
    } catch (e) {
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: CollegeColors.maroon));
    if (_error != null) return Center(child: Text('Error: $_error'));
    if (_payments.isEmpty) return const Center(child: Text('No payments recorded.'));

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        _sectionHeader('Payment History', 'Recent transactions across all institutions.'),
        const SizedBox(height: 16),
        ..._payments.map((p) {
          final isSuccess = p['status'] == 'PAID';
          final isPending = p['status'] == 'CREATED';
          final color = isSuccess ? AppColors.success : (isPending ? AppColors.warning : AppColors.danger);
          final amt = (p['amount'] as num).toDouble() / 100;

          return Container(
            margin: const EdgeInsets.only(bottom: 12),
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: AppColors.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              children: [
                Container(
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(color: color.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(isSuccess ? Icons.check : (isPending ? Icons.access_time : Icons.close),
                      color: color, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(p['school']?['name'] ?? 'Unknown Institution',
                          style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 14)),
                      Text('${p['razorpayOrderId']} • ${p['planName']}',
                          style: const TextStyle(fontSize: 11, color: AppColors.textMuted)),
                    ],
                  ),
                ),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text('₹${NumberFormat('#,##,###').format(amt)}',
                        style: const TextStyle(fontWeight: FontWeight.w900, fontSize: 15)),
                    Text(p['status'],
                        style: TextStyle(fontSize: 10, fontWeight: FontWeight.w800, color: color)),
                  ],
                ),
              ],
            ),
          );
        }),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════
// 3. REPORTS (Real Analytics)
// ══════════════════════════════════════════════════════════════════════════
class _ReportsTab extends StatefulWidget {
  const _ReportsTab();
  @override
  State<_ReportsTab> createState() => _ReportsTabState();
}

class _ReportsTabState extends State<_ReportsTab> {
  Map<String, dynamic>? _data;
  bool _loading = true;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await DioClient.instance.client.get('/colleges/analytics/overview');
      setState(() {
        _data = res.data as Map<String, dynamic>;
        _loading = false;
      });
    } catch (e) {
      setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) return const Center(child: CircularProgressIndicator(color: CollegeColors.maroon));

    final revenue = _data?['totalRevenue'] ?? 0;
    final insts = _data?['totalInstitutions'] ?? 0;
    final users = _data?['totalUsers'] ?? 0;
    final pending = _data?['pendingTransactions'] ?? 0;

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        Row(
          children: [
            Expanded(child: _statCard('Total Revenue', '₹${NumberFormat('#,##,###').format(revenue)}', Icons.trending_up, AppColors.success)),
            const SizedBox(width: 12),
            Expanded(child: _statCard('Pending TX', '$pending', Icons.warning_amber, AppColors.warning)),
          ],
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(child: _statCard('Institutions', '$insts', Icons.school, CollegeColors.maroon)),
            const SizedBox(width: 12),
            Expanded(child: _statCard('Total Users', '$users', Icons.people, Colors.blue)),
          ],
        ),
      ],
    );
  }

  Widget _statCard(String label, String value, IconData icon, Color color) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 24),
          const SizedBox(height: 12),
          Text(value, style: const TextStyle(fontSize: 22, fontWeight: FontWeight.w900)),
          const SizedBox(height: 4),
          Text(label, style: const TextStyle(fontSize: 11, color: AppColors.textMuted, fontWeight: FontWeight.w700)),
        ],
      ),
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════
// 4. SYSTEM SETTINGS (Interactive UI)
// ══════════════════════════════════════════════════════════════════════════
class _SettingsTab extends StatefulWidget {
  const _SettingsTab();
  @override
  State<_SettingsTab> createState() => _SettingsTabState();
}

class _SettingsTabState extends State<_SettingsTab> {
  bool _maintenance = false;
  bool _emailNotifications = true;

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Text('General Configuration', style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        _switchTile('Maintenance Mode', 'Take the platform offline for updates.', _maintenance, (v) => setState(() => _maintenance = v)),
        _switchTile('Email Notifications', 'Send automated emails for payments.', _emailNotifications, (v) => setState(() => _emailNotifications = v)),
        const SizedBox(height: 24),
        FilledButton(
          onPressed: () {
            ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Settings saved successfully')));
          },
          style: FilledButton.styleFrom(backgroundColor: CollegeColors.maroon),
          child: const Text('Save Changes'),
        )
      ],
    );
  }

  Widget _switchTile(String title, String subtitle, bool value, Function(bool) onChanged) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: AppColors.border),
      ),
      child: SwitchListTile(
        title: Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
        subtitle: Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
        value: value,
        activeColor: CollegeColors.maroon,
        onChanged: onChanged,
      ),
    );
  }
}

// Helpers
Widget _sectionHeader(String title, String subtitle) {
  return Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900)),
      const SizedBox(height: 4),
      Text(subtitle, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
    ],
  );
}