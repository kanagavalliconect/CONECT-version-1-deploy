import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/conect_card.dart';
import '../providers/campus_providers.dart';

class HomeworkPage extends ConsumerWidget {
  const HomeworkPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final homeworkAsync = ref.watch(homeworkProvider);

    return Scaffold(
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,title: const Text('Homework'),),
      body: homeworkAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (err, _) => Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              const Text('Failed to load homework', style: TextStyle(color: Colors.red)),
              const SizedBox(height: 8),
              ElevatedButton(onPressed: () => ref.invalidate(homeworkProvider), child: const Text('Retry')),
            ],
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(child: Text('No homework assigned.'));
          }

          return RefreshIndicator(
            onRefresh: () async => ref.invalidate(homeworkProvider),
            child: ListView.separated(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              separatorBuilder: (_, __) => const SizedBox(height: 10),
              itemBuilder: (_, i) {
                final hw = items[i];
                final isOverdue = hw.dueDate.isBefore(DateTime.now()) && !hw.submitted;
                final color = hw.submitted ? AppColors.success : (isOverdue ? AppColors.danger : AppColors.primary);

                return ConectCard(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                            decoration: BoxDecoration(color: color.withOpacity(0.1), borderRadius: BorderRadius.circular(20)),
                            child: Text(hw.subject, style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color)),
                          ),
                          const Spacer(),
                          Text(
                            hw.submitted ? 'Submitted' : (isOverdue ? 'Overdue' : 'Due ${DateFormat('dd MMM').format(hw.dueDate)}'),
                            style: TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: color),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      Text(hw.title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w600)),
                      const SizedBox(height: 4),
                      Text(hw.description, style: const TextStyle(fontSize: 12, color: AppColors.textMuted)),
                      if (!hw.submitted) ...[
                        const SizedBox(height: 12),
                        Row(
                          children: [
                            Expanded(
                              child: OutlinedButton.icon(
                                onPressed: () {},
                                icon: const Icon(Icons.camera_alt_outlined, size: 16),
                                label: const Text('AI Scan', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: ElevatedButton.icon(
                                onPressed: () {},
                                icon: const Icon(Icons.upload_file, size: 16),
                                label: const Text('Submit', style: TextStyle(fontSize: 12)),
                              ),
                            ),
                          ],
                        ),
                      ],
                    ],
                  ),
                );
              },
            ),
          );
        },
      ),
    );
  }
}