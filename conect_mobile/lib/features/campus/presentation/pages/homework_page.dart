import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';
import 'package:file_picker/file_picker.dart';
import 'package:dio/dio.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../../shared/widgets/conect_card.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/campus_providers.dart';

class HomeworkPage extends ConsumerStatefulWidget {
  const HomeworkPage({super.key});

  @override
  ConsumerState<HomeworkPage> createState() => _HomeworkPageState();
}

class _HomeworkPageState extends ConsumerState<HomeworkPage> {
  String? _submittingId;
  double _uploadProgress = 0;

  static const int _maxFileSize = 10 * 1024 * 1024;

  static const List<String> _allowedExtensions = [
    'pdf',
    'doc',
    'docx',
    'jpg',
    'jpeg',
    'png',
  ];

  Future<void> _submitHomework(HomeworkModel homework) async {
    final controller = TextEditingController(
      text: homework.answer ?? '',
    );

    final selectedFiles = <PlatformFile>[];

    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      barrierDismissible: false,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (dialogContext, dialogSetState) {
            Future<void> pickAttachments() async {
              try {
                final result = await FilePicker.pickFiles(
                  type: FileType.custom,
                  allowedExtensions: _allowedExtensions,
                  allowMultiple: true,
                  withData: true,
                );

                if (result == null) return;

                for (final file in result.files) {
                  if (file.size > _maxFileSize) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          '${file.name} exceeds the 10 MB limit.',
                        ),
                      ),
                    );
                    continue;
                  }

                  if (file.bytes == null) {
                    ScaffoldMessenger.of(context).showSnackBar(
                      SnackBar(
                        content: Text(
                          'Unable to read ${file.name}. Please select it again.',
                        ),
                      ),
                    );
                    continue;
                  }

                  final alreadySelected = selectedFiles.any(
                    (existing) =>
                        existing.name == file.name &&
                        existing.size == file.size,
                  );

                  if (!alreadySelected) {
                    selectedFiles.add(file);
                  }
                }

                dialogSetState(() {});
              } catch (e) {
                if (!mounted) return;

                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text('File selection failed: $e'),
                  ),
                );
              }
            }

            return AlertDialog(
              title: const Text('Submit Homework'),
              content: SizedBox(
                width: 450,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        homework.title,
                        style: const TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 15,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Text(
                        homework.subject,
                        style: TextStyle(
                          color: AppColors.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 18),
                      const Text(
                        'Your Answer',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 8),
                      TextField(
                        controller: controller,
                        maxLines: 6,
                        minLines: 4,
                        decoration: InputDecoration(
                          hintText:
                              'Write your homework answer here (optional)...',
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                          ),
                          alignLabelWithHint: true,
                        ),
                      ),
                      const SizedBox(height: 20),
                      const Text(
                        'Attachments',
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 13,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        'PDF, DOC, DOCX, JPG, JPEG and PNG',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                      Text(
                        'Maximum file size: 10 MB per file',
                        style: TextStyle(
                          fontSize: 11,
                          color: AppColors.textMuted,
                        ),
                      ),
                      const SizedBox(height: 10),
                      SizedBox(
                        width: double.infinity,
                        child: OutlinedButton.icon(
                          onPressed: pickAttachments,
                          icon: const Icon(Icons.attach_file),
                          label: const Text('Choose Files'),
                        ),
                      ),
                      if (selectedFiles.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        Text(
                          '${selectedFiles.length} file(s) selected',
                          style: const TextStyle(
                            fontWeight: FontWeight.w600,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 8),
                        ...selectedFiles.asMap().entries.map((entry) {
                          final index = entry.key;
                          final file = entry.value;

                          return Container(
                            margin: const EdgeInsets.only(bottom: 8),
                            padding: const EdgeInsets.symmetric(
                              horizontal: 10,
                              vertical: 8,
                            ),
                            decoration: BoxDecoration(
                              color: AppColors.primary.withOpacity(0.05),
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: Row(
                              children: [
                                Icon(
                                  Icons.insert_drive_file_outlined,
                                  color: AppColors.primary,
                                ),
                                const SizedBox(width: 10),
                                Expanded(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    children: [
                                      Text(
                                        file.name,
                                        maxLines: 1,
                                        overflow: TextOverflow.ellipsis,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w600,
                                          fontSize: 12,
                                        ),
                                      ),
                                      Text(
                                        '${(file.size / (1024 * 1024)).toStringAsFixed(2)} MB',
                                        style: TextStyle(
                                          fontSize: 10,
                                          color: AppColors.textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                                IconButton(
                                  tooltip: 'Remove file',
                                  visualDensity: VisualDensity.compact,
                                  onPressed: () {
                                    selectedFiles.removeAt(index);
                                    dialogSetState(() {});
                                  },
                                  icon: const Icon(
                                    Icons.close,
                                    color: AppColors.danger,
                                  ),
                                ),
                              ],
                            ),
                          );
                        }),
                      ],
                    ],
                  ),
                ),
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    Navigator.pop(dialogContext);
                  },
                  child: const Text('Cancel'),
                ),
                ElevatedButton.icon(
                  onPressed: () {
                    final answer = controller.text.trim();

                    if (answer.isEmpty && selectedFiles.isEmpty) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        const SnackBar(
                          content: Text(
                            'Enter an answer or attach at least one file.',
                          ),
                        ),
                      );
                      return;
                    }

                    Navigator.pop(dialogContext, {
                      'answer': answer,
                      'files': List<PlatformFile>.from(selectedFiles),
                    });
                  },
                  icon: const Icon(Icons.send, size: 16),
                  label: const Text('Continue'),
                ),
              ],
            );
          },
        );
      },
    );

    controller.dispose();

    if (result == null || !mounted) return;

    final answer = result['answer'] as String;
    final files = result['files'] as List<PlatformFile>;

    setState(() {
      _submittingId = homework.id;
      _uploadProgress = 0;
    });

    try {
      final uploadedAttachments = <Map<String, dynamic>>[];

      for (int i = 0; i < files.length; i++) {
        final file = files[i];

        if (file.size > _maxFileSize) {
          throw Exception('${file.name} exceeds the 10 MB limit.');
        }

        final bytes = file.bytes;

        if (bytes == null) {
          throw Exception('Unable to read ${file.name}.');
        }

        final formData = FormData.fromMap({
          'file': MultipartFile.fromBytes(
            bytes,
            filename: file.name,
          ),
        });

        final response = await DioClient.instance.client.post(
          '/campus/homework/${homework.id}/upload',
          data: formData,
          onSendProgress: (sent, total) {
            if (total > 0 && mounted) {
              setState(() {
                _uploadProgress = (i + (sent / total)) / files.length;
              });
            }
          },
        );

        if (response.data is! Map) {
          throw Exception('Invalid upload response for ${file.name}.');
        }

        final uploadedFile = Map<String, dynamic>.from(
          response.data as Map,
        );

        if (uploadedFile['fileUrl'] == null ||
            uploadedFile['fileName'] == null) {
          throw Exception('Upload response is missing file details.');
        }

        uploadedAttachments.add(uploadedFile);
      }

      await submitStudentHomework(
        assignmentId: homework.id,
        answer: answer,
        attachments: uploadedAttachments,
      );

      if (!mounted) return;

      ref.invalidate(homeworkProvider);

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Homework submitted successfully!'),
          backgroundColor: AppColors.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Submission failed: $e'),
          backgroundColor: AppColors.danger,
        ),
      );
    } finally {
      if (mounted) {
        setState(() {
          _submittingId = null;
          _uploadProgress = 0;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final homeworkAsync = ref.watch(homeworkProvider);
    final isParent =
        ref.watch(authProvider).user?.role.toUpperCase() == 'PARENT';

    return Scaffold(
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        leading: Builder(
          builder: (drawerContext) => IconButton(
            tooltip: 'Open navigation menu',
            icon: const Icon(Icons.menu_rounded, color: Colors.white),
            onPressed: () => Scaffold.of(drawerContext).openDrawer(),
          ),
        ),
        title: Text(
          isParent ? 'Child Homework' : 'My Homework',
          style: const TextStyle(
            color: Colors.white,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: () => ref.invalidate(homeworkProvider),
          ),
        ],
      ),
      body: homeworkAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 48,
                  color: AppColors.danger,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Unable to load homework',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontSize: 12,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 16),
                ElevatedButton.icon(
                  onPressed: () => ref.invalidate(homeworkProvider),
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                ),
              ],
            ),
          ),
        ),
        data: (items) {
          final submittedCount = items.where((item) => item.submitted).length;
          final pendingCount = items.length - submittedCount;

          if (items.isEmpty) {
            return RefreshIndicator(
              onRefresh: () async {
                ref.invalidate(homeworkProvider);
                await ref.read(homeworkProvider.future);
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  SizedBox(height: 150),
                  Icon(
                    Icons.menu_book_outlined,
                    size: 64,
                    color: AppColors.textMuted,
                  ),
                  SizedBox(height: 16),
                  Center(
                    child: Text(
                      'No homework assigned yet',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                  ),
                  SizedBox(height: 8),
                  Center(
                    child: Text(
                      'Your teacher’s assignments will appear here.',
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 13,
                      ),
                    ),
                  ),
                ],
              ),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(homeworkProvider);
              await ref.read(homeworkProvider.future);
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: 4 + items.length,
              itemBuilder: (context, index) {
                if (index == 0) {
                  return _buildSummary(
                      items.length, submittedCount, pendingCount);
                }
                if (index == 1) return const SizedBox(height: 20);
                if (index == 2) {
                  return const Text(
                    'Assigned Homework',
                    style: TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                  );
                }
                if (index == 3) return const SizedBox(height: 12);
                return _buildHomeworkCard(items[index - 4]);
              },
            ),
          );
        },
      ),
    );
  }

  Widget _buildSummary(
    int total,
    int submitted,
    int pending,
  ) {
    return Row(
      children: [
        Expanded(
          child: _summaryCard(
            'Total',
            total.toString(),
            Icons.assignment_outlined,
            AppColors.primary,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _summaryCard(
            'Submitted',
            submitted.toString(),
            Icons.check_circle_outline,
            AppColors.success,
          ),
        ),
        const SizedBox(width: 10),
        Expanded(
          child: _summaryCard(
            'Pending',
            pending.toString(),
            Icons.pending_actions,
            AppColors.danger,
          ),
        ),
      ],
    );
  }

  Widget _summaryCard(
    String title,
    String value,
    IconData icon,
    Color color,
  ) {
    return ConectCard(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 21),
          const SizedBox(height: 10),
          Text(
            value,
            style: const TextStyle(
              fontSize: 21,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            title,
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textMuted,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildHomeworkCard(HomeworkModel homework) {
    final isReviewed = homework.submissionStatus == 'REVIEWED';

    final isOverdue =
        homework.dueDate.isBefore(DateTime.now()) && !homework.submitted;

    final statusColor = isReviewed
        ? AppColors.success
        : homework.submitted
            ? AppColors.primary
            : isOverdue
                ? AppColors.danger
                : AppColors.primary;

    final status = isReviewed
        ? 'Reviewed'
        : homework.submitted
            ? 'Submitted'
            : isOverdue
                ? 'Overdue'
                : 'Pending';

    final isSubmitting = _submittingId == homework.id;

    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: ConectCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(
                  child: Text(
                    homework.subject,
                    style: TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w700,
                      color: AppColors.primary,
                    ),
                  ),
                ),
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    color: statusColor.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Text(
                    status,
                    style: TextStyle(
                      color: statusColor,
                      fontSize: 10,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            Text(
              homework.title,
              style: const TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
              ),
            ),
            if (homework.description.isNotEmpty) ...[
              const SizedBox(height: 7),
              Text(
                homework.description,
                style: TextStyle(
                  fontSize: 13,
                  height: 1.5,
                  color: AppColors.textMuted,
                ),
              ),
            ],
            const SizedBox(height: 14),
            _infoRow(
              Icons.calendar_today_outlined,
              'Due date',
              DateFormat('dd MMM yyyy').format(homework.dueDate),
            ),
            if (homework.teacherName != null &&
                homework.teacherName!.isNotEmpty)
              _infoRow(
                Icons.person_outline,
                'Teacher',
                homework.teacherName!,
              ),
            if (homework.className != null && homework.className!.isNotEmpty)
              _infoRow(
                Icons.school_outlined,
                'Class',
                '${homework.className!}${homework.section != null && homework.section!.isNotEmpty ? ' - ${homework.section}' : ''}',
              ),
            if (homework.submittedAt != null)
              _infoRow(
                Icons.check_circle_outline,
                'Submitted on',
                DateFormat('dd MMM yyyy').format(homework.submittedAt!),
              ),
            if (homework.marks != null) ...[
              const Divider(height: 22),
              _infoRow(
                Icons.grade_outlined,
                'Marks',
                homework.marks!.toString(),
              ),
            ],
            if (homework.feedback != null && homework.feedback!.isNotEmpty) ...[
              const SizedBox(height: 10),
              Container(
                width: double.infinity,
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.06),
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Teacher Feedback',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 12,
                      ),
                    ),
                    const SizedBox(height: 5),
                    Text(
                      homework.feedback!,
                      style: const TextStyle(
                        fontSize: 12,
                        height: 1.4,
                      ),
                    ),
                  ],
                ),
              ),
            ],
            if (homework.submitted &&
                homework.answer != null &&
                homework.answer!.isNotEmpty) ...[
              const SizedBox(height: 10),
              ExpansionTile(
                tilePadding: EdgeInsets.zero,
                title: const Text(
                  'View submitted answer',
                  style: TextStyle(fontSize: 12),
                ),
                children: [
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Padding(
                      padding: const EdgeInsets.only(bottom: 10),
                      child: Text(
                        homework.answer!,
                        style: const TextStyle(
                          fontSize: 13,
                          height: 1.5,
                        ),
                      ),
                    ),
                  ),
                ],
              ),
            ],
            if (homework.attachments.isNotEmpty) ...[
              const SizedBox(height: 10),
              const Text(
                'Submitted Attachments',
                style: TextStyle(
                  fontWeight: FontWeight.w700,
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 6),
              ...homework.attachments.map(
                (attachment) => ListTile(
                  contentPadding: EdgeInsets.zero,
                  leading: Icon(
                    Icons.insert_drive_file_outlined,
                    color: AppColors.primary,
                  ),
                  title: Text(
                    attachment.fileName,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                  ),
                  subtitle: Text(
                    attachment.fileSize != null
                        ? '${(attachment.fileSize! / (1024 * 1024)).toStringAsFixed(2)} MB'
                        : 'Attachment',
                  ),
                ),
              ),
            ],
            if (!isReviewed) ...[
              const SizedBox(height: 16),
              if (isSubmitting && homework.attachments.isNotEmpty) ...[
                LinearProgressIndicator(
                  value: _uploadProgress > 0 ? _uploadProgress : null,
                ),
                const SizedBox(height: 8),
                Text(
                  'Uploading ${(_uploadProgress * 100).toStringAsFixed(0)}%',
                  style: TextStyle(
                    fontSize: 11,
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(height: 8),
              ],
              SizedBox(
                width: double.infinity,
                child: ElevatedButton.icon(
                  onPressed:
                      isSubmitting ? null : () => _submitHomework(homework),
                  icon: isSubmitting
                      ? const SizedBox(
                          height: 16,
                          width: 16,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                          ),
                        )
                      : const Icon(Icons.send_outlined, size: 17),
                  label: Text(
                    isSubmitting
                        ? 'Submitting...'
                        : homework.submitted
                            ? 'Resubmit Homework'
                            : 'Submit Homework',
                  ),
                  style: ElevatedButton.styleFrom(
                    padding: const EdgeInsets.symmetric(vertical: 13),
                  ),
                ),
              ),
            ],
            if (isReviewed) ...[
              const SizedBox(height: 12),
              Row(
                children: [
                  Icon(
                    Icons.lock_outline,
                    size: 15,
                    color: AppColors.textMuted,
                  ),
                  SizedBox(width: 6),
                  Expanded(
                    child: Text(
                      'This homework has been reviewed. Resubmission is closed.',
                      style: TextStyle(
                        fontSize: 11,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ],
          ],
        ),
      ),
    );
  }

  Widget _infoRow(
    IconData icon,
    String label,
    String value,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 9),
      child: Row(
        children: [
          Icon(
            icon,
            size: 16,
            color: AppColors.textMuted,
          ),
          const SizedBox(width: 8),
          Text(
            '$label: ',
            style: TextStyle(
              fontSize: 11,
              color: AppColors.textMuted,
            ),
          ),
          Expanded(
            child: Text(
              value,
              style: const TextStyle(
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ),
        ],
      ),
    );
  }
}
