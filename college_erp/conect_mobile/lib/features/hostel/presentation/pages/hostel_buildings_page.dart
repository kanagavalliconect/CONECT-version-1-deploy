import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

class HostelBuildingsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const HostelBuildingsPage({super.key, this.collegeId});

  @override
  ConsumerState<HostelBuildingsPage> createState() => _HostelBuildingsPageState();
}

class _HostelBuildingsPageState extends ConsumerState<HostelBuildingsPage> {
  final _nameCtrl = TextEditingController();
  final _addressCtrl = TextEditingController();
  final _wardenCtrl = TextEditingController();
  final _contactCtrl = TextEditingController();
  String _selectedType = 'BOYS';
  bool _creating = false;

  @override
  void dispose() {
    _nameCtrl.dispose();
    _addressCtrl.dispose();
    _wardenCtrl.dispose();
    _contactCtrl.dispose();
    super.dispose();
  }

  Future<void> _create() async {
    if (_nameCtrl.text.isEmpty || _addressCtrl.text.isEmpty) {
      _snack('Name and address are required');
      return;
    }
    setState(() => _creating = true);
    try {
      await ref.read(hostelsProvider.notifier).create(
        name: _nameCtrl.text.trim(),
        type: _selectedType,
        address: _addressCtrl.text.trim(),
        wardenName: _wardenCtrl.text.trim().isEmpty ? null : _wardenCtrl.text.trim(),
        contactNo: _contactCtrl.text.trim().isEmpty ? null : _contactCtrl.text.trim(),
        overrideCollegeId: widget.collegeId,
      );
      if (mounted) {
        _nameCtrl.clear();
        _addressCtrl.clear();
        _wardenCtrl.clear();
        _contactCtrl.clear();
        setState(() => _selectedType = 'BOYS');
        _snack('Hostel created');
      }
    } catch (e) {
      _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _creating = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final hostelsAsync = ref.watch(hostelsProvider);

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
            pinned: true,
            elevation: 0,
            scrolledUnderElevation: 0,
            automaticallyImplyLeading: false,
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                gradient: AppColors.primaryGradient,
              ),
            ),
            leading: IconButton(
              icon: const Icon(Icons.arrow_back_ios_new_rounded,
                  color: Colors.white, size: 18),
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            title: const Text('Hostel Buildings',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 19,
                    letterSpacing: 0.2)),
          ),
          SliverToBoxAdapter(child: _addForm()),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            sliver: hostelsAsync.when(
              data: (hostels) => hostels.isEmpty
                  ? SliverFillRemaining(
                      hasScrollBody: false,
                      child: HEmptyState(
                        icon: Icons.apartment_rounded,
                        title: 'No hostels yet',
                        message: 'Create your first hostel building',
                        action: HPrimaryButton(
                          text: 'Create Hostel',
                          onPressed: () {},
                          icon: Icons.add_rounded,
                        ),
                      ),
                    )
                  : SliverPadding(
                      padding: const EdgeInsets.only(bottom: 100),
                      sliver: SliverList(
                        delegate: SliverChildBuilderDelegate(
                          (ctx, i) => _hostelCard(hostels[i]),
                          childCount: hostels.length,
                        ),
                      ),
                    ),
              loading: () => const SliverFillRemaining(
                hasScrollBody: false,
                child: Center(
                  child: CircularProgressIndicator(color: AppColors.primary),
                ),
              ),
              error: (e, _) => SliverFillRemaining(
                hasScrollBody: false,
                child: HErrorState(
                  message: e.toString().replaceAll('Exception: ', ''),
                  onRetry: () => ref.read(hostelsProvider.notifier).load(
                    overrideCollegeId: widget.collegeId,
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _addForm() {
    return HPremiumCard(
      margin: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const HSectionHeader(
            title: 'Add Hostel Building',
            subtitle: 'Register a new hostel for your college',
          ),
          const SizedBox(height: 16),
          HTextField(
            controller: _nameCtrl,
            label: 'Hostel Name',
            hint: 'e.g. Boys Hostel A',
          ),
          const SizedBox(height: 12),
          HTextField(
            controller: _addressCtrl,
            label: 'Address',
            hint: 'e.g. North Campus',
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: HTextField(
                  controller: _wardenCtrl,
                  label: 'Warden Name',
                  hint: 'Optional',
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: HTextField(
                  controller: _contactCtrl,
                  label: 'Contact No',
                  hint: 'Optional',
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _selectedType,
            decoration: InputDecoration(
              labelText: 'Hostel Type',
              border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
              filled: true,
              fillColor: AppColors.surfaceAlt,
              contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            ),
            items: const [
              DropdownMenuItem(value: 'BOYS', child: Text('Boys')),
              DropdownMenuItem(value: 'GIRLS', child: Text('Girls')),
            ],
            onChanged: (v) => setState(() => _selectedType = v!),
          ),
          const SizedBox(height: 16),
          HPrimaryButton(
            text: 'Create Hostel',
            loading: _creating,
            onPressed: _create,
            icon: Icons.add_rounded,
          ),
          const SizedBox(height: 12),
        ],
      ),
    );
  }

  Widget _hostelCard(Hostel h) {
    final typeColor = h.isBoys ? AppColors.accent : AppColors.purple;
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: HPremiumCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 48,
              height: 48,
              decoration: BoxDecoration(
                color: typeColor.withOpacity(0.12),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Icon(h.isBoys ? Icons.male_rounded : Icons.female_rounded,
                  color: typeColor, size: 24),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(h.name,
                      style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: AppColors.textPrimary)),
                  const SizedBox(height: 4),
                  Text(h.address, maxLines: 1, overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                          fontSize: 12, color: AppColors.textMuted)),
                  const SizedBox(height: 6),
                  Row(
                    children: [
                      HChip(
                        label: h.isBoys ? 'Boys Hostel' : 'Girls Hostel',
                        color: typeColor,
                      ),
                      const SizedBox(width: 10),
                      if (h.wardenName != null) ...[
                        const Icon(Icons.person_rounded, size: 12, color: AppColors.textMuted),
                        const SizedBox(width: 4),
                        Text(h.wardenName!,
                            style: const TextStyle(
                                fontSize: 12, color: AppColors.textMuted)),
                      ],
                    ],
                  ),
                ],
              ),
            ),
            IconButton(
              icon: const Icon(Icons.chevron_right_rounded, color: AppColors.textMuted),
              onPressed: () {
                context.push('/college/${widget.collegeId ?? ''}/hostel/${h.id}/rooms');
              },
            ),
          ],
        ),
      ),
    );
  }
}
