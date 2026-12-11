import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_schedule_provider.dart';
import 'admission_exam_marks_screen.dart';

class TeacherAdmissionExamsScreen extends ConsumerWidget {
  const TeacherAdmissionExamsScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final examsAsync = ref.watch(teacherAdmissionExamsProvider);

    return Scaffold(
      appBar: AppBar(
        title: const Text('Assigned Entrance Exams'),
      ),
      body: RefreshIndicator(
        onRefresh: () async {
          ref.invalidate(teacherAdmissionExamsProvider);
          await ref.read(teacherAdmissionExamsProvider.future);
        },
        child: examsAsync.when(
          loading: () => const Center(
            child: CircularProgressIndicator(),
          ),
          error: (error, stack) => ListView(
            children: [
              Padding(
                padding: const EdgeInsets.all(20),
                child: Text('Unable to load examinations: $error'),
              ),
            ],
          ),
          data: (exams) {
            if (exams.isEmpty) {
              return const Center(
                child: Text('No examinations assigned to you'),
              );
            }

            return ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: exams.length,
              itemBuilder: (context, index) {
                final exam = exams[index];

                return Card(
                  margin: const EdgeInsets.only(bottom: 12),
                  child: ListTile(
                    leading: const CircleAvatar(
                      child: Icon(Icons.quiz_outlined),
                    ),
                    title: Text(exam.examName),
                    subtitle: Text(
                      'Application: ${exam.applicationId}\n'
                      'Date: ${exam.scheduledAt.toLocal()}\n'
                      'Status: ${exam.status ?? 'SCHEDULED'}',
                    ),
                    isThreeLine: true,
                    trailing: const Icon(Icons.chevron_right),
                    onTap: () {
                      Navigator.push(
                        context,
                        MaterialPageRoute(
                          builder: (_) => AdmissionExamMarksScreen(
                            exam: exam,
                          ),
                        ),
                      );
                    },
                  ),
                );
              },
            );
          },
        ),
      ),
    );
  }
}