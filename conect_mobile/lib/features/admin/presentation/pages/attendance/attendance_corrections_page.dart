import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/attendance_provider.dart';

class AttendanceCorrectionsPage extends ConsumerWidget {
  const AttendanceCorrectionsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(attendanceCorrectionsProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) => Center(
          child: Text('$e', style: TextStyle(color: t.danger)),
        ),
        data: (logs) {
          if (logs.isEmpty) {
            return Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.history, size: 56, color: t.textMuted),
                  const SizedBox(height: 12),
                  Text('No corrections yet',
                      style: TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 16,
                          color: t.textPrimary)),
                  const SizedBox(height: 6),
                  Text('Correction history will appear here',
                      style: TextStyle(color: t.textMuted, fontSize: 13)),
                ],
              ),
            );
          }
          return ListView.builder(
            padding: const EdgeInsets.all(12),
            itemCount: logs.length,
            itemBuilder: (_, i) {
              final l = logs[i];
              return Container(
                margin: const EdgeInsets.only(bottom: 8),
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: t.surface,
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: t.border, width: 1.2),
                ),
                child: Row(
                  children: [
                    CircleAvatar(
                      radius: 18,
                      backgroundColor: t.primary.withOpacity(0.1),
                      child: Icon(Icons.bolt, size: 16, color: t.primary),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(l.action,
                              style: TextStyle(
                                  fontWeight: FontWeight.w700,
                                  color: t.textPrimary,
                                  fontSize: 13)),
                          if (l.metadata != null)
                            Text(
                              l.metadata.toString(),
                              style:
                                  TextStyle(fontSize: 10.5, color: t.textMuted),
                              maxLines: 2,
                              overflow: TextOverflow.ellipsis,
                            ),
                        ],
                      ),
                    ),
                    Text(
                      DateFormat.MMMd().add_Hm().format(l.createdAt),
                      style: TextStyle(fontSize: 10.5, color: t.textMuted),
                    ),
                  ],
                ),
              );
            },
          );
        },
      ),
    );
  }
}
