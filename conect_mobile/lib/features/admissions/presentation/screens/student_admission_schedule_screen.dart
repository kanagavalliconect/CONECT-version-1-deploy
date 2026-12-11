import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_schedule_provider.dart';

class StudentAdmissionScheduleScreen extends ConsumerWidget {
  const StudentAdmissionScheduleScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final examsAsync = ref.watch(studentAdmissionExamsProvider);
    final interviewsAsync = ref.watch(studentAdmissionInterviewsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Admission Schedule'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(studentAdmissionExamsProvider);
          ref.invalidate(studentAdmissionInterviewsProvider);

          await Future.wait([
            ref.read(studentAdmissionExamsProvider.future),
            ref.read(studentAdmissionInterviewsProvider.future),
          ]);
        },
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Entrance Examinations',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            examsAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (error, stack) => Text(
                'Unable to load examinations: $error',
              ),
              data: (exams) {
                if (exams.isEmpty) {
                  return const Text('No entrance exams scheduled.');
                }

                return Column(
                  children: exams.map((exam) {
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.quiz_outlined),
                        title: Text(exam.examName),
                        subtitle: Text(
                          'Date: ${exam.scheduledAt.toLocal()}\n'
                          'Venue: ${exam.venue ?? 'Not specified'}\n'
                          'Status: ${exam.status ?? 'SCHEDULED'}',
                        ),
                        isThreeLine: true,
                      ),
                    );
                  }).toList(),
                );
              },
            ),
            const SizedBox(height: 24),
            Text(
              'Interviews',
              style: Theme.of(context).textTheme.titleLarge,
            ),
            const SizedBox(height: 12),
            interviewsAsync.when(
              loading: () => const LinearProgressIndicator(),
              error: (error, stack) => Text(
                'Unable to load interviews: $error',
              ),
              data: (interviews) {
                if (interviews.isEmpty) {
                  return const Text('No interviews scheduled.');
                }

                return Column(
                  children: interviews.map((interview) {
                    return Card(
                      child: ListTile(
                        leading: const Icon(Icons.people_outline),
                        title: const Text('Admission Interview'),
                        subtitle: Text(
                          'Date: ${interview.scheduledAt.toLocal()}\n'
                          'Venue: ${interview.venue ?? 'Not specified'}\n'
                          'Status: ${interview.status ?? 'SCHEDULED'}',
                        ),
                        isThreeLine: true,
                      ),
                    );
                  }).toList(),
                );
              },
            ),
          ],
        ),
      ),
    );
  }
}