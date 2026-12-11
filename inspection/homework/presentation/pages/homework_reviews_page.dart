import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../providers/homework_providers.dart';
import '../../data/models/homework_models.dart';
import '../../data/repositories/homework_repository.dart';

class HomeworkReviewsPage extends ConsumerWidget {
  const HomeworkReviewsPage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final assignmentsAsync = ref.watch(homeworkAssignmentsProvider);
    final tokens = ref.watch(themeTokensProvider);

    return ColoredBox(
      color: tokens.surface,
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
            child: Row(
              children: [
                Expanded(
                  child: Text(
                    'Review Submissions',
                    style: TextStyle(
                      color: tokens.textPrimary,
                      fontSize: 20,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Refresh',
                  onPressed: () => ref.invalidate(homeworkAssignmentsProvider),
                  icon: Icon(Icons.refresh, color: tokens.primary),
                ),
              ],
            ),
          ),
          Expanded(
            child: assignmentsAsync.when(
              loading: () => Center(
                child: CircularProgressIndicator(color: tokens.primary),
              ),
              error: (error, _) => Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Icon(
                        Icons.error_outline,
                        color: tokens.danger,
                        size: 42,
                      ),
                      const SizedBox(height: 12),
                      Text(
                        'Failed to load assignments: $error',
                        textAlign: TextAlign.center,
                        style: TextStyle(color: tokens.textPrimary),
                      ),
                      const SizedBox(height: 12),
                      FilledButton(
                        style: FilledButton.styleFrom(
                          backgroundColor: tokens.primary,
                          foregroundColor: tokens.surface,
                        ),
                        onPressed: () =>
                            ref.invalidate(homeworkAssignmentsProvider),
                        child: const Text('Retry'),
                      ),
                    ],
                  ),
                ),
              ),
              data: (assignments) {
                if (assignments.isEmpty) {
                  return Center(
                    child: Text(
                      'No homework assignments found.',
                      style: TextStyle(color: tokens.textMuted),
                    ),
                  );
                }

                return RefreshIndicator(
                  color: tokens.primary,
                  onRefresh: () async {
                    ref.invalidate(homeworkAssignmentsProvider);
                    await ref.read(homeworkAssignmentsProvider.future);
                  },
                  child: ListView(
                    padding: const EdgeInsets.all(16),
                    children: assignments.map((assignment) {
                      return Card(
                        color: tokens.surface,
                        margin: const EdgeInsets.only(bottom: 12),
                        elevation: 1,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12),
                          side: BorderSide(color: tokens.border),
                        ),
                        child: ExpansionTile(
                          iconColor: tokens.primary,
                          collapsedIconColor: tokens.textMuted,
                          leading: Icon(
                            Icons.assignment_outlined,
                            color: tokens.primary,
                          ),
                          title: Text(
                            assignment.title,
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: tokens.textPrimary,
                            ),
                          ),
                          subtitle: Padding(
                            padding: const EdgeInsets.only(top: 6),
                            child: Text(
                              '${assignment.className} - ${assignment.section}\n'
                              '${assignment.submittedCount}/${assignment.totalStudents} submitted',
                              style: TextStyle(color: tokens.textMuted),
                            ),
                          ),
                          children: [
                            Consumer(
                              builder: (context, ref, _) {
                                final submissionsAsync = ref.watch(
                                  homeworkSubmissionsProvider(assignment.id),
                                );

                                return submissionsAsync.when(
                                  loading: () => Padding(
                                    padding: const EdgeInsets.all(20),
                                    child: CircularProgressIndicator(
                                      color: tokens.primary,
                                    ),
                                  ),
                                  error: (error, _) => Padding(
                                    padding: const EdgeInsets.all(16),
                                    child: Text(
                                      'Failed to load submissions: $error',
                                      style: TextStyle(
                                        color: tokens.danger,
                                      ),
                                    ),
                                  ),
                                  data: (submissions) {
                                    if (submissions.isEmpty) {
                                      return Padding(
                                        padding: const EdgeInsets.all(16),
                                        child: Text(
                                          'No submissions yet.',
                                          style: TextStyle(
                                            color: tokens.textMuted,
                                          ),
                                        ),
                                      );
                                    }

                                    return Column(
                                      children: submissions.map((submission) {
                                        return ListTile(
                                          leading: CircleAvatar(
                                            backgroundColor:
                                                tokens.primary.withOpacity(0.1),
                                            child: Icon(
                                              Icons.person_outline,
                                              color: tokens.primary,
                                            ),
                                          ),
                                          title: Text(
                                            submission.studentName,
                                            style: TextStyle(
                                              color: tokens.textPrimary,
                                              fontWeight: FontWeight.w600,
                                            ),
                                          ),
                                          subtitle: Text(
                                            'Status: ${submission.status}'
                                            '${submission.marks == null ? '' : '\nMarks: ${submission.marks}'}'
                                            '${submission.feedback == null || submission.feedback!.isEmpty ? '' : '\nFeedback: ${submission.feedback}'}',
                                            style: TextStyle(
                                              color: tokens.textMuted,
                                            ),
                                          ),
                                          isThreeLine: true,
                                          trailing: IconButton(
                                            icon: Icon(
                                              Icons.rate_review_outlined,
                                              color: tokens.primary,
                                            ),
                                            tooltip: 'Review submission',
                                            onPressed: () => _showReviewDialog(
                                              context,
                                              ref,
                                              assignment.id,
                                              submission,
                                              tokens,
                                            ),
                                          ),
                                        );
                                      }).toList(),
                                    );
                                  },
                                );
                              },
                            ),
                          ],
                        ),
                      );
                    }).toList(),
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }

  Future<void> _showReviewDialog(
    BuildContext context,
    WidgetRef ref,
    String assignmentId,
    HomeworkSubmission submission,
    ThemeTokens tokens,
  ) async {
    final marksController = TextEditingController(
      text: submission.marks?.toString() ?? '',
    );
    final feedbackController = TextEditingController(
      text: submission.feedback ?? '',
    );

    bool saving = false;

    await showDialog(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              backgroundColor: tokens.surface,
              title: Text(
                'Review ${submission.studentName}',
                style: TextStyle(
                  color: tokens.textPrimary,
                  fontWeight: FontWeight.bold,
                ),
              ),
              content: SingleChildScrollView(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    if (submission.answer?.isNotEmpty == true)
                      Text(
                        'Answer: ${submission.answer}',
                        style: TextStyle(color: tokens.textPrimary),
                      ),
                    if (submission.attachmentUrl?.isNotEmpty == true) ...[
                      const SizedBox(height: 8),
                      Text(
                        'Attachment: ${submission.attachmentName ?? 'View attachment'}',
                        style: TextStyle(color: tokens.textPrimary),
                      ),
                    ],
                    const SizedBox(height: 16),
                    TextField(
                      controller: marksController,
                      enabled: !saving,
                      keyboardType: const TextInputType.numberWithOptions(
                        decimal: true,
                      ),
                      decoration: const InputDecoration(
                        labelText: 'Marks',
                        border: OutlineInputBorder(),
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: feedbackController,
                      enabled: !saving,
                      maxLines: 3,
                      decoration: const InputDecoration(
                        labelText: 'Feedback',
                        border: OutlineInputBorder(),
                      ),
                    ),
                  ],
                ),
              ),
              actions: [
                TextButton(
                  onPressed: saving ? null : () => Navigator.pop(dialogContext),
                  child: const Text('Cancel'),
                ),
                FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: tokens.primary,
                    foregroundColor: tokens.surface,
                  ),
                  onPressed: saving
                      ? null
                      : () async {
                          final marks =
                              double.tryParse(marksController.text.trim());

                          if (marks == null || marks < 0) {
                            ScaffoldMessenger.of(context).showSnackBar(
                              const SnackBar(
                                content: Text('Enter valid marks.'),
                              ),
                            );
                            return;
                          }

                          setDialogState(() {
                            saving = true;
                          });

                          try {
                            await ref
                                .read(homeworkRepositoryProvider)
                                .reviewSubmission(
                                  submission.id,
                                  marks: marks,
                                  feedback: feedbackController.text.trim(),
                                );

                            ref.invalidate(
                              homeworkSubmissionsProvider(assignmentId),
                            );
                            ref.invalidate(homeworkAssignmentsProvider);

                            if (dialogContext.mounted) {
                              Navigator.pop(dialogContext);
                            }

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                const SnackBar(
                                  content: Text(
                                    'Submission reviewed successfully.',
                                  ),
                                ),
                              );
                            }
                          } catch (error) {
                            setDialogState(() {
                              saving = false;
                            });

                            if (context.mounted) {
                              ScaffoldMessenger.of(context).showSnackBar(
                                SnackBar(
                                  content: Text('Review failed: $error'),
                                ),
                              );
                            }
                          }
                        },
                  child: saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Text('Save Review'),
                ),
              ],
            );
          },
        );
      },
    );

    marksController.dispose();
    feedbackController.dispose();
  }
}
