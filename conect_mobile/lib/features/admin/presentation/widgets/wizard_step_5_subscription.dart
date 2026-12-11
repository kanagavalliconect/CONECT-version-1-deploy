import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/add_institution_provider.dart';
import 'wizard_shared_widgets.dart';

class WizardStep5Subscription extends ConsumerStatefulWidget {
  const WizardStep5Subscription({super.key});
  @override
  ConsumerState<WizardStep5Subscription> createState() =>
      _WizardStep5SubscriptionState();
}

class _WizardStep5SubscriptionState
    extends ConsumerState<WizardStep5Subscription> {
  // 1. Make plans mutable so we can update prices from the DB
  List<_Plan> _plans = [];
  bool _loadingPlans = true;

  static const _statuses = ['PENDING', 'ACTIVE', 'SUSPENDED'];

  @override
  void initState() {
    super.initState();
    _fetchPlans(); // Fetch real prices on load

    // Default subscription dates if not set
    Future.microtask(() {
      final s = ref.read(addInstitutionProvider);
      if (s.subscriptionStart == null) {
        ref.read(addInstitutionProvider.notifier).update(
              (s) => s.copyWith(subscriptionStart: DateTime.now()),
            );
      }
      if (s.subscriptionEnd == null) {
        ref.read(addInstitutionProvider.notifier).update(
              (s) => s.copyWith(
                subscriptionEnd: DateTime.now().add(const Duration(days: 365)),
              ),
            );
      }
    });
  }

  // 2. Fetch prices from DB
  Future<void> _fetchPlans() async {
    try {
      final res =
          await DioClient.instance.client.get('/schools/subscriptions/plans');
      final dbPlans = res.data as List;

      setState(() {
        _plans = [
          _Plan(
            name: 'Basic',
            price: _findPrice(dbPlans, 'Basic', 9999),
            features: const [
              'Digital Diary',
              'Attendance',
              'Up to 300 students'
            ],
            color: AppColors.accent,
          ),
          _Plan(
            name: 'Standard',
            price: _findPrice(dbPlans, 'Standard', 24999),
            features: const [
              'Everything in Basic',
              'Fee Management',
              'Transport & Library',
              'Up to 800 students'
            ],
            color: AppColors.primary,
          ),
          _Plan(
            name: 'Premium',
            price: _findPrice(dbPlans, 'Premium', 49999),
            features: const [
              'Everything in Standard',
              'Live GPS + Camera',
              'Admission CRM',
              'Unlimited students'
            ],
            color: AppColors.warning,
          ),
          const _Plan(
            name: 'Custom',
            price: -1, // -1 means "Contact Sales"
            features: [
              'Fully configurable',
              'White-glove onboarding',
              'SLA guarantees',
              'Dedicated support'
            ],
            color: AppColors.purple,
          ),
        ];
        _loadingPlans = false;
      });
    } catch (_) {
      // Fallback to default if API fails
      setState(() {
        _plans = [
          _Plan(
              name: 'Basic',
              price: 9999,
              features: const ['Digital Diary', 'Attendance'],
              color: AppColors.accent),
          _Plan(
              name: 'Standard',
              price: 24999,
              features: const ['Fee Management'],
              color: AppColors.primary),
          _Plan(
              name: 'Premium',
              price: 49999,
              features: const ['Admission CRM'],
              color: AppColors.warning),
          const _Plan(
              name: 'Custom',
              price: -1,
              features: ['Contact sales'],
              color: AppColors.purple),
        ];
        _loadingPlans = false;
      });
    }
  }

  int _findPrice(List dbPlans, String name, int fallback) {
    for (final p in dbPlans) {
      if (p['name'] == name) return (p['price'] as num).toInt();
    }
    return fallback;
  }

  // 3. The Edit Dialog
  void _editPrice(_Plan plan) async {
    final ctrl = TextEditingController(text: plan.price.toString());
    final newPrice = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('Edit ${plan.name} Price'),
        content: TextField(
          controller: ctrl,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(
            labelText: 'Annual Price (₹)',
            prefixIcon: Icon(Icons.currency_rupee),
          ),
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AppColors.primary),
            onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text)),
            child: const Text('Save'),
          ),
        ],
      ),
    );

    if (newPrice != null && newPrice != plan.price && mounted) {
      try {
        await DioClient.instance.client.post(
          '/schools/subscriptions/plans/${plan.name}/price',
          data: {'price': newPrice},
        );
        setState(() {
          // Find the plan and update its price
          final index = _plans.indexWhere((p) => p.name == plan.name);
          if (index != -1) {
            _plans[index] = _Plan(
              name: plan.name,
              price: newPrice,
              features: plan.features,
              color: plan.color,
            );
          }
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('${plan.name} price updated'),
              backgroundColor: AppColors.success),
        );
      } catch (e) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Failed: $e'), backgroundColor: AppColors.danger),
        );
      }
    }
  }

  Future<void> _pickDate(bool isStart) async {
    final initial = isStart
        ? (ref.read(addInstitutionProvider).subscriptionStart ?? DateTime.now())
        : (ref.read(addInstitutionProvider).subscriptionEnd ??
            DateTime.now().add(const Duration(days: 365)));

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: ColorScheme.light(primary: AppColors.primary),
        ),
        child: child!,
      ),
    );

    if (picked != null) {
      ref.read(addInstitutionProvider.notifier).update(
            (s) => isStart
                ? s.copyWith(subscriptionStart: picked)
                : s.copyWith(subscriptionEnd: picked),
          );
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(addInstitutionProvider);

    if (_loadingPlans) {
      return const Center(child: CircularProgressIndicator());
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WizardSectionTitle(
          title: 'Subscription Plan',
          subtitle: 'Choose a plan and configure billing dates',
        ),

        // Plan cards
        ..._plans.map((plan) => _PlanCard(
              plan: plan,
              selected: s.subscriptionPlan == plan.name,
              onTap: () {
                ref.read(addInstitutionProvider.notifier).update(
                      (s) => s.copyWith(subscriptionPlan: plan.name),
                    );
              },
              onEditPrice: () => _editPrice(plan), // Pass the edit callback
            )),

        const SizedBox(height: 20),

        // Subscription dates
        Row(
          children: [
            Expanded(
              child: _DatePickerField(
                label: 'Start Date',
                date: s.subscriptionStart,
                onTap: () => _pickDate(true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _DatePickerField(
                label: 'Expiry Date',
                date: s.subscriptionEnd,
                onTap: () => _pickDate(false),
              ),
            ),
          ],
        ),

        // Duration display
        if (s.subscriptionStart != null && s.subscriptionEnd != null) ...[
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.06),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: AppColors.primary.withOpacity(0.2)),
            ),
            child: Row(
              children: [
                Icon(Icons.workspace_premium,
                    color: AppColors.primary, size: 20),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    'Duration: ${_durationLabel(s.subscriptionStart!, s.subscriptionEnd!)}',
                    style: TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w700,
                        color: AppColors.primary),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 16),
        ],

        // Status
        WizardDropdown(
          label: 'Institution Status',
          value: s.status,
          items: _statuses,
          icon: Icons.verified_outlined,
          onChanged: (v) => ref
              .read(addInstitutionProvider.notifier)
              .update((s) => s.copyWith(status: v!)),
        ),
      ],
    );
  }

  String _durationLabel(DateTime start, DateTime end) {
    final days = end.difference(start).inDays;
    if (days < 0) return 'Invalid range';
    if (days < 31) return '$days days';
    final months = (days / 30).round();
    if (months < 12) return '$months months';
    final years = (days / 365).round();
    return '$years year${years > 1 ? 's' : ''}';
  }
}

class _Plan {
  final String name;
  final int price; // Changed to int for DB
  final List<String> features;
  final Color color;
  const _Plan({
    required this.name,
    required this.price,
    required this.features,
    required this.color,
  });
}

class _PlanCard extends StatelessWidget {
  final _Plan plan;
  final bool selected;
  final VoidCallback onTap;
  final VoidCallback onEditPrice;

  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.onTap,
    required this.onEditPrice,
  });

  @override
  Widget build(BuildContext context) {
    final isCustom = plan.price == -1;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: selected ? plan.color.withOpacity(0.05) : Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(
              color: selected ? plan.color : AppColors.border,
              width: selected ? 2 : 1.2,
            ),
          ),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding: const EdgeInsets.all(10),
                decoration: BoxDecoration(
                  color: plan.color.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(
                  plan.name == 'Basic'
                      ? Icons.star_border
                      : plan.name == 'Standard'
                          ? Icons.star_half
                          : plan.name == 'Premium'
                              ? Icons.star
                              : Icons.tune,
                  color: plan.color,
                  size: 22,
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Text(
                          plan.name,
                          style: const TextStyle(
                              fontSize: 15, fontWeight: FontWeight.w800),
                        ),
                        const SizedBox(width: 8),
                        // 👇 The interactive price pill
                        GestureDetector(
                          onTap: isCustom ? null : onEditPrice,
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: plan.color.withOpacity(0.15),
                              borderRadius: BorderRadius.circular(4),
                            ),
                            child: Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Text(
                                  isCustom
                                      ? 'Contact Sales'
                                      : '₹${plan.price}/year',
                                  style: TextStyle(
                                      fontSize: 10,
                                      fontWeight: FontWeight.w800,
                                      color: plan.color),
                                ),
                                if (!isCustom) ...[
                                  const SizedBox(width: 4),
                                  Icon(Icons.edit, size: 10, color: plan.color),
                                ],
                              ],
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    ...plan.features.map(
                      (f) => Padding(
                        padding: const EdgeInsets.only(bottom: 4),
                        child: Row(
                          children: [
                            Icon(Icons.check, size: 12, color: plan.color),
                            const SizedBox(width: 6),
                            Expanded(
                              child: Text(
                                f,
                                style: TextStyle(
                                    fontSize: 12, color: AppColors.textMuted),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
              if (selected)
                Icon(Icons.check_circle, color: plan.color, size: 22),
            ],
          ),
        ),
      ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  final String label;
  final DateTime? date;
  final VoidCallback onTap;

  const _DatePickerField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WizardFieldLabel(label),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  Icon(Icons.calendar_today_outlined,
                      size: 18, color: AppColors.textMuted),
                  const SizedBox(width: 10),
                  Text(
                    date == null
                        ? 'Select'
                        : '${date!.day}/${date!.month}/${date!.year}',
                    style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w600,
                      color: date == null
                          ? AppColors.textMuted
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}
