import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/admission_document_model.dart';
import '../providers/admission_document_provider.dart';
import 'admission_document_upload_screen.dart';

class AdmissionDocumentsScreen extends ConsumerWidget {
  final String applicationId;
  final bool canUpload;
  final bool canReview;

  const AdmissionDocumentsScreen({
    super.key,
    required this.applicationId,
    this.canUpload = false,
    this.canReview = false,
  });

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'VERIFIED':
        return Colors.green;
      case 'REJECTED':
        return Colors.red;
      case 'REUPLOAD_REQUIRED':
        return Colors.orange;
      default:
        return Colors.blue;
    }
  }

  Widget _statusBadge(String status) {
    final color = _statusColor(status);

    return Container(
      padding: const EdgeInsets.symmetric(
        horizontal: 9,
        vertical: 6,
      ),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        status.replaceAll('_', ' '),
        style: TextStyle(
          color: color,
          fontSize: 10,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Future<void> _review(
    BuildContext context,
    WidgetRef ref,
    AdmissionDocumentModel document,
  ) async {
    String selectedStatus = 'VERIFIED';
    final remarksController = TextEditingController();

    final result = await showDialog<bool>(
      context: context,
      builder: (dialogContext) {
        return StatefulBuilder(
          builder: (context, setDialogState) {
            return AlertDialog(
              title: const Text('Review Document'),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  DropdownButtonFormField<String>(
                    value: selectedStatus,
                    decoration: const InputDecoration(
                      labelText: 'Review decision',
                    ),
                    items: const [
                      DropdownMenuItem(
                        value: 'VERIFIED',
                        child: Text('Verified'),
                      ),
                      DropdownMenuItem(
                        value: 'REJECTED',
                        child: Text('Rejected'),
                      ),
                      DropdownMenuItem(
                        value: 'REUPLOAD_REQUIRED',
                        child: Text('Re-upload Required'),
                      ),
                    ],
                    onChanged: (value) {
                      if (value != null) {
                        setDialogState(() {
                          selectedStatus = value;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: remarksController,
                    maxLines: 3,
                    decoration: const InputDecoration(
                      labelText: 'Remarks',
                      border: OutlineInputBorder(),
                    ),
                  ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, false),
                  child: const Text('Cancel'),
                ),
                ElevatedButton(
                  onPressed: () =>
                      Navigator.pop(dialogContext, true),
                  child: const Text('Save Review'),
                ),
              ],
            );
          },
        );
      },
    );

    if (result != true) {
      remarksController.dispose();
      return;
    }

    try {
      final api = ref.read(admissionDocumentApiProvider);

      await api.reviewDocument(
        documentId: document.id,
        status: selectedStatus,
        remarks: remarksController.text.trim().isEmpty
            ? null
            : remarksController.text.trim(),
      );

      ref.invalidate(admissionDocumentsProvider(applicationId));

      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Document review saved'),
          ),
        );
      }
    } catch (error) {
      if (context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(error.toString())),
        );
      }
    } finally {
      remarksController.dispose();
    }
  }

  Widget _documentCard(
    BuildContext context,
    WidgetRef ref,
    AdmissionDocumentModel document,
  ) {
    return Card(
      margin: const EdgeInsets.only(bottom: 12),
      elevation: 0,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(13),
        side: const BorderSide(
          color: Color(0xFFE9ECF2),
        ),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                const Icon(
                  Icons.insert_drive_file_outlined,
                  color: Colors.blue,
                  size: 25,
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(
                    document.documentType.replaceAll('_', ' '),
                    style: const TextStyle(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                _statusBadge(document.status),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              document.fileName,
              style: const TextStyle(
                color: Colors.black54,
                fontSize: 12,
              ),
            ),
            if (document.uploadedAt != null) ...[
              const SizedBox(height: 6),
              Text(
                'Uploaded: ${document.uploadedAt!.toLocal().toString().split(' ').first}',
                style: const TextStyle(
                  color: Colors.black54,
                  fontSize: 11,
                ),
              ),
            ],
            if (document.remarks != null &&
                document.remarks!.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                'Remarks: ${document.remarks}',
                style: const TextStyle(
                  fontSize: 12,
                  color: Colors.red,
                ),
              ),
            ],
            if (canReview && document.status != 'VERIFIED') ...[
              const SizedBox(height: 10),
              Align(
                alignment: Alignment.centerRight,
                child: OutlinedButton.icon(
                  onPressed: () => _review(
                    context,
                    ref,
                    document,
                  ),
                  icon: const Icon(Icons.fact_check_outlined),
                  label: const Text('Review'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final documents =
        ref.watch(admissionDocumentsProvider(applicationId));

    return Scaffold(
      appBar: AppBar(
        title: const Text('Application Documents'),
        actions: [
          IconButton(
            onPressed: () {
              ref.invalidate(
                admissionDocumentsProvider(applicationId),
              );
            },
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: canUpload
          ? FloatingActionButton.extended(
              onPressed: () async {
                await Navigator.push(
                  context,
                  MaterialPageRoute(
                    builder: (_) =>
                        AdmissionDocumentUploadScreen(
                      applicationId: applicationId,
                    ),
                  ),
                );

                ref.invalidate(
                  admissionDocumentsProvider(applicationId),
                );
              },
              icon: const Icon(Icons.upload_file),
              label: const Text('Upload'),
            )
          : null,
      body: documents.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stackTrace) => Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(error.toString()),
              const SizedBox(height: 12),
              ElevatedButton(
                onPressed: () {
                  ref.invalidate(
                    admissionDocumentsProvider(applicationId),
                  );
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
        data: (items) {
          if (items.isEmpty) {
            return const Center(
              child: Text('No documents uploaded yet'),
            );
          }

          return RefreshIndicator(
            onRefresh: () async {
              ref.invalidate(
                admissionDocumentsProvider(applicationId),
              );
              await ref.read(
                admissionDocumentsProvider(applicationId).future,
              );
            },
            child: ListView.builder(
              padding: const EdgeInsets.all(16),
              itemCount: items.length,
              itemBuilder: (context, index) {
                return _documentCard(
                  context,
                  ref,
                  items[index],
                );
              },
            ),
          );
        },
      ),
    );
  }
}