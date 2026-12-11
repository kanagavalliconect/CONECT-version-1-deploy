import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/theme/theme_tokens.dart';

class StudentStatusChip extends ConsumerWidget {
  final String status;
  const StudentStatusChip({super.key, required this.status});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final (Color color, String label) = switch (status.toUpperCase()) {
      'ACTIVE' => (t.success, 'Active'),
      'INACTIVE' => (t.textMuted, 'Inactive'),
      'GRADUATED' => (t.accent, 'Graduated'),
      'TRANSFERRED' => (t.warning, 'Transferred'),
      _ => (t.textMuted, status),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.12),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 10.5,
          fontWeight: FontWeight.w800,
        ),
      ),
    );
  }
}
