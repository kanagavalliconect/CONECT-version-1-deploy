import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'admission_evaluation_form_screen.dart';
import '../providers/admission_evaluation_provider.dart';

class AdmissionEvaluationHistoryScreen extends ConsumerWidget {
  final String applicationId;
  final bool canEvaluate;

  const AdmissionEvaluationHistoryScreen({
    super.key,
    required this.applicationId,
    this.canEvaluate = false,
  });

  String _formatDate(DateTime? date) {
    if (date == null) return 'Date unavailable';

    final local = date.toLocal();

    return '${local.day.toString().padLeft(2, '0')}/'
        '${local.month.toString().padLeft(2, '0')}/'
        '${local.year}';
  }

  Color _decisionColor(String decision) {
    switch (decision) {
      case 'RECOMMENDED':
        return Colors.green;
      case 'NOT_RECOMMENDED':
        return Colors.red;
      case 'SELECTED':
        return Colors.blue;
      case 'REJECTED':
        return Colors.red;
      default:
        return Colors.orange;
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final evaluations = ref.watch(
      applicationEvaluationsProvider(applicationId),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Evaluation History'),
        actions: [
          if (canEvaluate)
            IconButton(
              tooltip: 'Add Evaluation',
              icon: const Icon(Icons.add),
              onPressed: () async {
                final result = await Navigator.push<bool>(
                  context,
                  MaterialPageRoute(
                    builder: (_) => AdmissionEvaluationFormScreen(
                      applicationId: applicationId,
                    ),
                  ),
                );

                if (result == true) {
                  ref.invalidate(
                    applicationEvaluationsProvider(applicationId),
                  );
                }
              },
            ),
        ],
      ),
      body: evaluations.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Text('Unable to load evaluations: $error'),
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Text('No evaluations have been submitted yet.'),
            );
          }

          return ListView.builder(
            padding: const EdgeInsets.all(16),
            itemCount: items.length,
            itemBuilder: (context, index) {
              final item = items[index];
              final color = _decisionColor(item.decision);

              return Card(
                margin: const EdgeInsets.only(bottom: 12),
                child: Padding(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: Text(
                              item.evaluationType.replaceAll('_', ' '),
                              style: Theme.of(context)
                                  .textTheme
                                  .titleMedium,
                            ),
                          ),
                          Chip(
                            label: Text(
                              item.decision.replaceAll('_', ' '),
                              style: TextStyle(color: color),
                            ),
                            backgroundColor: color.withOpacity(0.10),
                          ),
                        ],
                      ),

                      const SizedBox(height: 8),

                      Text(
                        'Evaluator: ${item.evaluatorName ?? item.evaluatorId}',
                      ),

                      const SizedBox(height: 6),

                      if (item.marks != null)
                        Text(
                          'Marks: ${item.marks}'
                          '${item.maxMarks != null ? ' / ${item.maxMarks}' : ''}',
                        ),

                      const SizedBox(height: 6),

                      Text(
                        'Evaluated: ${_formatDate(item.evaluatedAt ?? item.createdAt)}',
                      ),

                      if (item.remarks?.isNotEmpty == true) ...[
                        const Divider(height: 24),
                        const Text(
                          'Remarks',
                          style: TextStyle(fontWeight: FontWeight.bold),
                        ),
                        const SizedBox(height: 6),
                        Text(item.remarks!),
                      ],
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
    );
  }
}