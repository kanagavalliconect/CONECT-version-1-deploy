import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

class HostelRoomBedsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  final String hostelId;
  final String roomId;
  final String roomNumber;
  const HostelRoomBedsPage({
    super.key,
    this.collegeId,
    required this.hostelId,
    required this.roomId,
    required this.roomNumber,
  });

  @override
  ConsumerState<HostelRoomBedsPage> createState() => _HostelRoomBedsPageState();
}

class _HostelRoomBedsPageState extends ConsumerState<HostelRoomBedsPage> {
  Future<void> _createBed() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 44,
                height: 44,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.12),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.add_rounded, color: AppColors.primary, size: 24),
              ),
              const SizedBox(height: 16),
              const Text('Add Bed',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
              const SizedBox(height: 16),
              HTextField(
                controller: controller,
                label: 'Bed Number',
                hint: 'e.g. 101A',
              ),
              const SizedBox(height: 20),
              Row(
                children: [
                  Expanded(
                    child: HPrimaryButton(
                      text: 'Cancel',
                      onPressed: () => Navigator.pop(context),
                      color: AppColors.textMuted,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: HPrimaryButton(
                      text: 'Add',
                      onPressed: () => Navigator.pop(context, controller.text.trim()),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 8),
            ],
          ),
        ),
      ),
    );
    if (result == null || result.isEmpty) return;
    try {
      await ref.read(hostelBedsProvider(widget.roomId).notifier).create(
        bedNumber: result,
        overrideCollegeId: widget.collegeId,
      );
      if (mounted) _snack('Bed added');
    } catch (e) {
      if (mounted) _snack('Error: $e');
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  @override
  Widget build(BuildContext context) {
    final bedsAsync = ref.watch(hostelBedsProvider(widget.roomId));

    return Scaffold(
      backgroundColor: AppColors.surfaceAlt,
      appBar: AppBar(
        title: Text('Room ${widget.roomNumber} - Beds',
            style: const TextStyle(fontWeight: FontWeight.w800)),
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_new_rounded),
          onPressed: () => Navigator.of(context).maybePop(),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.add_rounded, color: AppColors.textOnPrimary),
            onPressed: _createBed,
          ),
        ],
      ),
      body: bedsAsync.when(
        data: (beds) => beds.isEmpty
            ? Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AppColors.textMuted.withOpacity(0.12),
                        borderRadius: BorderRadius.circular(24),
                      ),
                      child: const Icon(Icons.bed_rounded, size: 40, color: AppColors.textMuted),
                    ),
                    const SizedBox(height: 16),
                    const Text('No beds yet',
                        style: TextStyle(fontSize: 16, fontWeight: FontWeight.w800, color: AppColors.textPrimary)),
                    const SizedBox(height: 8),
                    Text('Add your first bed to this room',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                  ],
                ),
              )
            : Column(
                children: [
                  Expanded(
                    child: ListView.builder(
                      padding: const EdgeInsets.all(16),
                      itemCount: beds.length,
                      itemBuilder: (ctx, i) => _bedCard(beds[i]),
                    ),
                  ),
                ],
              ),
        loading: () => const Center(child: CircularProgressIndicator(color: AppColors.primary)),
        error: (e, _) => Center(
          child: HErrorState(
            message: e.toString().replaceAll('Exception: ', ''),
            onRetry: () => ref.read(hostelBedsProvider(widget.roomId).notifier).load(
              overrideCollegeId: widget.collegeId,
            ),
          ),
        ),
      ),
    );
  }

  Widget _bedCard(HostelBed b) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: HPremiumCard(
        margin: EdgeInsets.zero,
        padding: const EdgeInsets.all(16),
        child: Row(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                color: b.isOccupied ? AppColors.danger.withOpacity(0.12) : AppColors.success.withOpacity(0.12),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(b.bedNumber,
                    style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: b.isOccupied ? AppColors.danger : AppColors.success,
                        fontSize: 16)),
              ),
            ),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(b.isOccupied ? 'Occupied' : 'Available',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: b.isOccupied ? AppColors.danger : AppColors.success)),
                  const SizedBox(height: 4),
                  if (b.studentName != null)
                    Text('Student: ${b.studentName}',
                        style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                ],
              ),
            ),
            Icon(b.isOccupied ? Icons.person_rounded : Icons.check_circle_rounded,
                color: b.isOccupied ? AppColors.danger : AppColors.success),
          ],
        ),
      ),
    );
  }
}
