import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';

// ─── Provider ───
class CollegeModuleData {
  final String moduleKey;
  final String name;
  final String description;
  final String category;
  final String? icon;
  final int defaultPrice;
  final bool isCore;
  final bool enabled;
  final DateTime? activatedAt;
  final DateTime? expiresAt;
  final int? price;
  final String? remarks;
  final bool hasRecord;

  CollegeModuleData({
    required this.moduleKey,
    required this.name,
    required this.description,
    required this.category,
    this.icon,
    required this.defaultPrice,
    required this.isCore,
    required this.enabled,
    this.activatedAt,
    this.expiresAt,
    this.price,
    this.remarks,
    required this.hasRecord,
  });

  factory CollegeModuleData.fromJson(Map<String, dynamic> json) =>
      CollegeModuleData(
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
        expiresAt: json['expiresAt'] != null
            ? DateTime.tryParse(json['expiresAt'].toString())
            : null,
        price: (json['price'] as num?)?.toInt(),
        remarks: json['remarks']?.toString(),
        hasRecord: json['hasRecord'] == true,
      );
}

class CollegeModulesResponse {
  final String collegeId;
  final String collegeName;
  final String collegeCode;
  final String subscriptionPlan;
  final Map<String, List<CollegeModuleData>> categories;
  final int totalModules;
  final int enabledCount;

  CollegeModulesResponse({
    required this.collegeId,
    required this.collegeName,
    required this.collegeCode,
    required this.subscriptionPlan,
    required this.categories,
    required this.totalModules,
    required this.enabledCount,
  });

  factory CollegeModulesResponse.fromJson(Map<String, dynamic> json) {
    final college = json['college'] as Map<String, dynamic>;
    final cats = <String, List<CollegeModuleData>>{};
    final rawCats = json['categories'] as Map<String, dynamic>;
    for (final entry in rawCats.entries) {
      cats[entry.key] = (entry.value as List)
          .map((e) => CollegeModuleData.fromJson(e as Map<String, dynamic>))
          .toList();
    }
    return CollegeModulesResponse(
      collegeId: college['id']?.toString() ?? '',
      collegeName: college['name']?.toString() ?? '',
      collegeCode: college['code']?.toString() ?? '',
      subscriptionPlan: college['subscriptionPlan']?.toString() ?? '',
      categories: cats,
      totalModules: (json['totalModules'] as num?)?.toInt() ?? 0,
      enabledCount: (json['enabledCount'] as num?)?.toInt() ?? 0,
    );
  }
}

final collegeModulesProvider = FutureProvider.autoDispose
    .family<CollegeModulesResponse, String>((ref, collegeId) async {
  final res =
      await DioClient.instance.client.get('/colleges/$collegeId/modules');
  return CollegeModulesResponse.fromJson(res.data as Map<String, dynamic>);
});

// ─── Page ───
class ManageModulesPage extends ConsumerStatefulWidget {
  final String collegeId;
  const ManageModulesPage({super.key, required this.collegeId});

  @override
  ConsumerState<ManageModulesPage> createState() => _ManageModulesPageState();
}

class _ManageModulesPageState extends ConsumerState<ManageModulesPage> {
  final Set<String> _pendingChanges = {};

  Future<void> _toggleModule(
    CollegeModuleData mod,
    bool newValue,
  ) async {
    if (mod.isCore) {
      _showError('Core modules cannot be disabled');
      return;
    }

    // Show confirmation dialog with optional payment fields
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
        '/colleges/${widget.collegeId}/modules/${mod.moduleKey}/toggle',
        data: {'enabled': newValue},
      );
      ref.invalidate(collegeModulesProvider(widget.collegeId));
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(newValue
                ? '${mod.name} enabled'
                : '${mod.name} disabled'),
            backgroundColor: AppColors.success,
          ),
        );
      }
    } catch (e) {
      _showError('Failed to update: $e');
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: AppColors.danger),
    );
  }

  @override
  Widget build(BuildContext context) {
    final dataAsync = ref.watch(collegeModulesProvider(widget.collegeId));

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
          'Manage Modules',
          style: TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w800,
            fontSize: 18,
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.history, color: Colors.white),
            tooltip: 'Module history',
            onPressed: () {
              // TODO: navigate to history page
            },
          ),
        ],
      ),
      body: dataAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(
          child: Padding(
            padding: const EdgeInsets.all(32),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(Icons.error_outline,
                    color: AppColors.danger, size: 42),
                const SizedBox(height: 12),
                Text('$e'),
                const SizedBox(height: 16),
                FilledButton(
                  onPressed: () =>
                      ref.invalidate(collegeModulesProvider(widget.collegeId)),
                  child: const Text('Retry'),
                ),
              ],
            ),
          ),
        ),
        data: (data) => ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _buildHeader(data),
            const SizedBox(height: 20),
            ...data.categories.entries.map((entry) {
              return Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Padding(
                    padding: const EdgeInsets.fromLTRB(4, 12, 4, 8),
                    child: Row(
                      children: [
                        Text(
                          entry.key.toUpperCase(),
                          style: const TextStyle(
                            fontSize: 11,
                            fontWeight: FontWeight.w800,
                            color: AppColors.textMuted,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(width: 8),
                        Text(
                          '${entry.value.where((m) => m.enabled).length}/${entry.value.length}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w700,
                            color: AppColors.primary,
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
            const SizedBox(height: 100),
          ],
        ),
      ),
    );
  }

  Widget _buildHeader(CollegeModulesResponse data) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        gradient: AppColors.primaryGradient,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            data.collegeName,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 18,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            '${data.collegeCode} · ${data.subscriptionPlan} Plan',
            style: TextStyle(
              color: Colors.white.withOpacity(0.85),
              fontSize: 12,
              fontWeight: FontWeight.w600,
            ),
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(Icons.tune,
                        color: Colors.white, size: 14),
                    const SizedBox(width: 6),
                    Text(
                      '${data.enabledCount} of ${data.totalModules} enabled',
                      style: const TextStyle(
                        color: Colors.white,
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildModuleTile(CollegeModuleData mod) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: mod.enabled
              ? AppColors.primary.withOpacity(0.3)
              : AppColors.border,
          width: mod.enabled ? 1.5 : 1,
        ),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: mod.enabled
                  ? AppColors.primary.withOpacity(0.12)
                  : AppColors.surfaceAlt,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(
              _iconForModule(mod.icon),
              color: mod.enabled ? AppColors.primary : AppColors.textMuted,
              size: 22,
            ),
          ),
          const SizedBox(width: 12),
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
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: mod.enabled
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                    ),
                    if (mod.isCore) ...[
                      const SizedBox(width: 6),
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 5, vertical: 1),
                        decoration: BoxDecoration(
                          color: AppColors.success.withOpacity(0.15),
                          borderRadius: BorderRadius.circular(4),
                        ),
                        child: const Text(
                          'CORE',
                          style: TextStyle(
                            fontSize: 8,
                            fontWeight: FontWeight.w900,
                            color: AppColors.success,
                            letterSpacing: 0.3,
                          ),
                        ),
                      ),
                    ],
                  ],
                ),
                const SizedBox(height: 2),
                Text(
                  mod.description,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                    height: 1.3,
                  ),
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
                if (mod.hasRecord && mod.enabled) ...[
                  const SizedBox(height: 4),
                  Row(
                    children: [
                      const Icon(Icons.check_circle,
                          size: 11, color: AppColors.success),
                      const SizedBox(width: 4),
                      Text(
                        mod.activatedAt != null
                            ? 'Active since ${DateFormat('MMM dd, yyyy').format(mod.activatedAt!)}'
                            : 'Active',
                        style: const TextStyle(
                          fontSize: 10,
                          fontWeight: FontWeight.w600,
                          color: AppColors.success,
                        ),
                      ),
                      if (mod.price != null && mod.price! > 0) ...[
                        const SizedBox(width: 8),
                        Text(
                          '₹${mod.price}',
                          style: const TextStyle(
                            fontSize: 10,
                            fontWeight: FontWeight.w800,
                            color: AppColors.primary,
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
            activeColor: AppColors.primary,
          ),
        ],
      ),
    );
  }

  IconData _iconForModule(String? icon) {
    switch (icon) {
      case 'dashboard': return Icons.dashboard_rounded;
      case 'college': return Icons.account_balance_rounded;
      case 'fact_check': return Icons.fact_check_rounded;
      case 'receipt_long': return Icons.receipt_long_rounded;
      case 'menu_book': return Icons.menu_book_rounded;
      case 'assessment': return Icons.assessment_rounded;
      case 'schedule': return Icons.schedule_rounded;
      case 'directions_bus': return Icons.directions_bus_rounded;
      case 'local_library': return Icons.local_library_rounded;
      case 'bed': return Icons.bed_rounded;
      case 'videocam': return Icons.videocam_rounded;
      case 'balance': return Icons.balance_rounded;
      case 'campaign': return Icons.campaign_rounded;
      case 'business_center': return Icons.business_center_rounded;
      case 'insights': return Icons.insights_rounded;
      case 'staff': return Icons.people_rounded;
      case 'student_mgmt': return Icons.school_rounded;
      default: return Icons.extension_rounded;
    }
  }
}

// ─── Confirmation Dialog ───
class _ToggleConfirmationDialog extends StatefulWidget {
  final CollegeModuleData module;
  final bool newValue;
  const _ToggleConfirmationDialog({
    required this.module,
    required this.newValue,
  });

  @override
  State<_ToggleConfirmationDialog> createState() =>
      _ToggleConfirmationDialogState();
}

class _ToggleConfirmationDialogState
    extends State<_ToggleConfirmationDialog> {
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
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      title: Row(
        children: [
          Icon(
            isEnabling ? Icons.add_circle : Icons.remove_circle,
            color: isEnabling ? AppColors.success : AppColors.danger,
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
            Text(
              widget.module.name,
              style: const TextStyle(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 4),
            Text(
              isEnabling
                  ? 'This will make the module available to all users of this institution.'
                  : 'This will hide the module from all users. Existing data is not deleted.',
              style: const TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
              ),
            ),
            if (isEnabling) ...[
              const SizedBox(height: 16),
              TextField(
                controller: _priceCtrl,
                keyboardType: TextInputType.number,
                decoration: const InputDecoration(
                  labelText: 'Amount (₹)',
                  prefixIcon: Icon(Icons.currency_rupee),
                ),
              ),
              const SizedBox(height: 10),
              DropdownButtonFormField<String>(
                value: _paymentStatus,
                decoration: const InputDecoration(
                  labelText: 'Payment Status',
                  prefixIcon: Icon(Icons.payments_outlined),
                ),
                items: const [
                  DropdownMenuItem(value: 'PAID', child: Text('Paid')),
                  DropdownMenuItem(value: 'PENDING', child: Text('Pending')),
                  DropdownMenuItem(value: 'FREE', child: Text('Free / Trial')),
                ],
                onChanged: (v) => setState(() => _paymentStatus = v!),
              ),
              const SizedBox(height: 10),
              TextField(
                controller: _remarksCtrl,
                decoration: const InputDecoration(
                  labelText: 'Remarks (optional)',
                  prefixIcon: Icon(Icons.notes),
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
            backgroundColor: isEnabling
                ? AppColors.success
                : AppColors.danger,
          ),
          child: Text(isEnabling ? 'Enable' : 'Disable'),
        ),
      ],
    );
  }
}
