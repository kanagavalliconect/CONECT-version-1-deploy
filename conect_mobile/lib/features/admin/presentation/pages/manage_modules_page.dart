import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/super_admin_theme.dart';

// ─── Models ───
class SchoolModuleData {
  final String moduleKey;
  final String name;
  final String description;
  final String category;
  final String? icon;
  final int defaultPrice;
  final bool isCore;
  final bool enabled;
  final DateTime? activatedAt;
  final int? price;
  final bool hasRecord;

  SchoolModuleData({
    required this.moduleKey,
    required this.name,
    required this.description,
    required this.category,
    this.icon,
    required this.defaultPrice,
    required this.isCore,
    required this.enabled,
    this.activatedAt,
    this.price,
    required this.hasRecord,
  });

  factory SchoolModuleData.fromJson(Map<String, dynamic> json) =>
      SchoolModuleData(
        moduleKey: json['moduleKey']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        description: json['description']?.toString() ?? '',
        category: json['category']?.toString() ?? 'General',
        icon: json['icon']?.toString(),
        defaultPrice: (json['defaultPrice'] as num?)?.toInt() ?? 0,
        isCore: json['isCore'] == true,
        enabled: json['enabled'] == true,
        activatedAt: json['activatedAt'] != null
            ? DateTime.tryParse(json['activatedAt'].toString())
            : null,
        price: (json['price'] as num?)?.toInt(),
        hasRecord: json['hasRecord'] == true,
      );
}

class SchoolModulesResponse {
  final String schoolId;
  final String schoolName;
  final String schoolCode;
  final String subscriptionPlan;
  final Map<String, List<SchoolModuleData>> categories;
  final int totalModules;
  final int enabledCount;

  SchoolModulesResponse({
    required this.schoolId,
    required this.schoolName,
    required this.schoolCode,
    required this.subscriptionPlan,
    required this.categories,
    required this.totalModules,
    required this.enabledCount,
  });

  factory SchoolModulesResponse.fromJson(Map<String, dynamic> json) {
    final school = json['school'] as Map<String, dynamic>;
    final cats = <String, List<SchoolModuleData>>{};
    final rawCats = json['categories'] as Map<String, dynamic>;
    for (final entry in rawCats.entries) {
      cats[entry.key] = (entry.value as List)
          .map((e) => SchoolModuleData.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return SchoolModulesResponse(
      schoolId: school['id']?.toString() ?? '',
      schoolName: school['name']?.toString() ?? '',
      schoolCode: school['code']?.toString() ?? '',
      subscriptionPlan: school['subscriptionPlan']?.toString() ?? '',
      categories: cats,
      totalModules: (json['totalModules'] as num?)?.toInt() ?? 0,
      enabledCount: (json['enabledCount'] as num?)?.toInt() ?? 0,
    );
  }
}

// ─── Provider ───
final schoolModulesProvider = FutureProvider.autoDispose
    .family<SchoolModulesResponse, String>((ref, schoolId) async {
  final res = await DioClient.instance.client.get('/schools/$schoolId/modules');
  return SchoolModulesResponse.fromJson(res.data as Map<String, dynamic>);
});

// ─── Page ───
class ManageModulesPage extends ConsumerStatefulWidget {
  final String schoolId;
  const ManageModulesPage({super.key, required this.schoolId});

  @override
  ConsumerState<ManageModulesPage> createState() => _ManageModulesPageState();
}

class _ManageModulesPageState extends ConsumerState<ManageModulesPage> {
  Future<void> _toggleModule(SchoolModuleData mod, bool newValue) async {
    if (mod.isCore) {
      _showError('Core modules cannot be disabled');
      return;
    }

    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => _ToggleConfirmationDialog(
        module: mod,
        newValue: newValue,
      ),
    );

    if (confirmed != true) return;

    HapticFeedback.mediumImpact();
    try {
      await DioClient.instance.client.post(
        '/schools/${widget.schoolId}/modules/${mod.moduleKey}/toggle',
        data: {'enabled': newValue},
      );
      ref.invalidate(schoolModulesProvider(widget.schoolId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content:
                Text(newValue ? '${mod.name} enabled' : '${mod.name} disabled'),
            backgroundColor: SuperAdminTheme.success,
          ),
        );
      }
    } catch (e) {
      _showError('Failed to update: $e');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: SuperAdminTheme.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(schoolModulesProvider(widget.schoolId));

    return dataAsync.when(
      loading: () => const Center(
          child:
              CircularProgressIndicator(color: SuperAdminTheme.maroonPrimary)),
      error: (e, _) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Icon(Icons.error_outline,
                  color: SuperAdminTheme.danger, size: 42),
              const SizedBox(height: 12),
              Text('$e', style: const TextStyle(color: SuperAdminTheme.danger)),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () =>
                    ref.invalidate(schoolModulesProvider(widget.schoolId)),
                style: FilledButton.styleFrom(
                    backgroundColor: SuperAdminTheme.maroonPrimary),
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      ),
      data: (data) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          _buildHeader(data),
          const SizedBox(height: 24),
          if (data.categories.isEmpty)
            const Center(
              child: Padding(
                padding: EdgeInsets.all(32),
                child: Text('No modules found in catalog.',
                    style: TextStyle(color: SuperAdminTheme.textMuted)),
              ),
            ),
          ...data.categories.entries.map((entry) {
            return Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(4, 16, 4, 8),
                  child: Row(
                    children: [
                      Text(
                        entry.key.toUpperCase(),
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w800,
                          color: SuperAdminTheme.textMuted,
                          letterSpacing: 1,
                        ),
                      ),
                      const SizedBox(width: 8),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 6, vertical: 2),
                        decoration: BoxDecoration(
                          color: SuperAdminTheme.maroonPrimary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: Text(
                          '${entry.value.where((m) => m.enabled).length}/${entry.value.length}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: SuperAdminTheme.maroonPrimary,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                ...entry.value.map((mod) => _buildModuleTile(mod)),
                const SizedBox(height: 12),
              ],
            );
          }),
          const SizedBox(height: 60),
        ],
      ),
    );
  }

  Widget _buildHeader(SchoolModulesResponse data) {
    return Container(
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [SuperAdminTheme.maroonDark, SuperAdminTheme.maroonPrimary],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data.schoolName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 20,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${data.schoolCode} · ${data.subscriptionPlan} Plan',
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontSize: 13,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.tune, color: Colors.white, size: 16),
                const SizedBox(width: 8),
                Text(
                  '${data.enabledCount} of ${data.totalModules} modules enabled',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildModuleTile(SchoolModuleData mod) {
    // ✅ Wrapped in Material to fix the ListTile ink splash warning
    return Material(
      color: Colors.transparent,
      child: Container(
        margin: const EdgeInsets.only(bottom: 10),
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
            color: mod.enabled
                ? SuperAdminTheme.maroonPrimary.withOpacity(0.3)
                : SuperAdminTheme.border,
            width: mod.enabled ? 1.5 : 1,
          ),
        ),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: mod.enabled
                    ? SuperAdminTheme.maroonPrimary.withOpacity(0.1)
                    : SuperAdminTheme.background,
                borderRadius: BorderRadius.circular(12),
              ),
              child: Icon(
                _iconForModule(mod.icon),
                color: mod.enabled
                    ? SuperAdminTheme.maroonPrimary
                    : SuperAdminTheme.textMuted,
                size: 24,
              ),
            ),
            const SizedBox(width: 16),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Flexible(
                        child: Text(
                          mod.name,
                          style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w800,
                            color: mod.enabled
                                ? SuperAdminTheme.textPrimary
                                : SuperAdminTheme.textMuted,
                          ),
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      if (mod.isCore) ...[
                        const SizedBox(width: 8),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 6, vertical: 2),
                          decoration: BoxDecoration(
                            color: SuperAdminTheme.success.withOpacity(0.15),
                            borderRadius: BorderRadius.circular(4),
                          ),
                          child: const Text(
                            'CORE',
                            style: TextStyle(
                              fontSize: 9,
                              fontWeight: FontWeight.w900,
                              color: SuperAdminTheme.success,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    mod.description,
                    style: const TextStyle(
                      fontSize: 12,
                      color: SuperAdminTheme.textMuted,
                      height: 1.3,
                    ),
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                  ),
                  if (mod.hasRecord && mod.enabled) ...[
                    const SizedBox(height: 6),
                    Row(
                      children: [
                        const Icon(Icons.check_circle,
                            size: 12, color: SuperAdminTheme.success),
                        const SizedBox(width: 4),
                        Text(
                          mod.activatedAt != null
                              ? 'Active since ${DateFormat('MMM dd, yyyy').format(mod.activatedAt!)}'
                              : 'Active',
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w600,
                            color: SuperAdminTheme.success,
                          ),
                        ),
                        if (mod.price != null && mod.price! > 0) ...[
                          const SizedBox(width: 12),
                          Text(
                            '₹${mod.price}',
                            style: const TextStyle(
                              fontSize: 11,
                              fontWeight: FontWeight.w800,
                              color: SuperAdminTheme.maroonPrimary,
                            ),
                          ),
                        ],
                      ],
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(width: 8),
            Switch(
              value: mod.enabled,
              onChanged: mod.isCore ? null : (v) => _toggleModule(mod, v),
              activeColor: SuperAdminTheme.maroonPrimary,
            ),
          ],
        ),
      ),
    );
  }

  IconData _iconForModule(String? icon) {
    switch (icon) {
      case 'dashboard':
        return Icons.dashboard_rounded;
      case 'school':
        return Icons.school_rounded;
      case 'fact_check':
        return Icons.fact_check_rounded;
      case 'receipt_long':
        return Icons.receipt_long_rounded;
      case 'menu_book':
        return Icons.menu_book_rounded;
      case 'assessment':
        return Icons.assessment_rounded;
      case 'schedule':
        return Icons.schedule_rounded;
      case 'directions_bus':
        return Icons.directions_bus_rounded;
      case 'local_library':
        return Icons.local_library_rounded;
      case 'bed':
        return Icons.bed_rounded;
      case 'videocam':
        return Icons.videocam_rounded;
      case 'balance':
        return Icons.balance_rounded;
      case 'dynamic_feed':
        return Icons.dynamic_feed_rounded;
      case 'work':
        return Icons.work_rounded;
      case 'event':
        return Icons.event_rounded;
      case 'chat_bubble':
        return Icons.chat_bubble_rounded;
      case 'sports_esports':
        return Icons.sports_esports_rounded;
      case 'bookmark':
        return Icons.bookmark_rounded;
      case 'people':
        return Icons.people_rounded;
      case 'person':
        return Icons.person_rounded;
      case 'payments':
        return Icons.payments_rounded;
      case 'person_add':
        return Icons.person_add_rounded;
      case 'campaign':
        return Icons.campaign_rounded;
      case 'business_center':
        return Icons.business_center_rounded;
      case 'insights':
        return Icons.insights_rounded;
      default:
        return Icons.extension_rounded;
    }
  }
}

class _ToggleConfirmationDialog extends StatefulWidget {
  final SchoolModuleData module;
  final bool newValue;
  const _ToggleConfirmationDialog(
      {required this.module, required this.newValue});

  @override
  State<_ToggleConfirmationDialog> createState() =>
      _ToggleConfirmationDialogState();
}

class _ToggleConfirmationDialogState extends State<_ToggleConfirmationDialog> {
  final _priceCtrl = TextEditingController();
  final _remarksCtrl = TextEditingController();
  String _paymentStatus = 'FREE';

  @override
  void initState() {
    super.initState();
    if (widget.module.defaultPrice > 0 && widget.newValue) {
      _priceCtrl.text = widget.module.defaultPrice.toString();
      _paymentStatus = 'PENDING';
    }
  }

  @override
  void dispose() {
    _priceCtrl.dispose();
    _remarksCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final isEnabling = widget.newValue;
    return AlertDialog(
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: Row(
        children: [
          Icon(
            isEnabling ? Icons.add_circle : Icons.remove_circle,
            color:
                isEnabling ? SuperAdminTheme.success : SuperAdminTheme.danger,
          ),
          const SizedBox(width: 10),
          Text(isEnabling ? 'Enable Module' : 'Disable Module'),
        ],
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(widget.module.name,
                style: const TextStyle(fontWeight: FontWeight.w800)),
            const SizedBox(height: 4),
            Text(
              isEnabling
                  ? 'This will make the module available to all users of this institution.'
                  : 'This will hide the module from all users. Existing data is not deleted.',
              style: const TextStyle(
                  fontSize: 12, color: SuperAdminTheme.textMuted),
            ),
            if (isEnabling) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Amount (₹)',
                  prefixIcon: Icon(Icons.currency_rupee),
                  border: OutlineInputBorder(),
                ),
              ),
              const SizedBox(height: 12),
              DropdownButtonFormField<String>(
                value: _paymentStatus,
                decoration: const InputDecoration(
                  labelText: 'Payment Status',
                  prefixIcon: Icon(Icons.payments_outlined),
                  border: OutlineInputBorder(),
                ),
                items: const [
                  DropdownMenuItem(value: 'PAID', child: Text('Paid')),
                  DropdownMenuItem(value: 'PENDING', child: Text('Pending')),
                  DropdownMenuItem(value: 'FREE', child: Text('Free / Trial')),
                ],
                onChanged: (v) => setState(() => _paymentStatus = v!),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: _remarksCtrl,
                decoration: const InputDecoration(
                  labelText: 'Remarks (optional)',
                  prefixIcon: Icon(Icons.notes),
                  border: OutlineInputBorder(),
                ),
              ),
            ],
          ],
        ),
      ),
      actions: [
        TextButton(
          onPressed: () => Navigator.pop(context, false),
          child: const Text('Cancel'),
        ),
        FilledButton(
          onPressed: () => Navigator.pop(context, true),
          style: FilledButton.styleFrom(
            backgroundColor:
                isEnabling ? SuperAdminTheme.success : SuperAdminTheme.danger,
          ),
          child: Text(isEnabling ? 'Enable' : 'Disable'),
        ),
      ],
    );
  }
}
