import 'dart:io';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_document_provider.dart';

class AdmissionDocumentUploadScreen extends ConsumerStatefulWidget {
  final String applicationId;

  const AdmissionDocumentUploadScreen({
    super.key,
    required this.applicationId,
  });

  @override
  ConsumerState<AdmissionDocumentUploadScreen> createState() =>
      _AdmissionDocumentUploadScreenState();
}

class _AdmissionDocumentUploadScreenState
    extends ConsumerState<AdmissionDocumentUploadScreen> {
  static const documentTypes = [
    'BIRTH_CERTIFICATE',
    'TRANSFER_CERTIFICATE',
    'MARKSHEET',
    'PHOTO',
    'IDENTITY_PROOF',
    'ADDRESS_PROOF',
    'COMMUNITY_CERTIFICATE',
    'INCOME_CERTIFICATE',
    'OTHER',
  ];

  String _documentType = documentTypes.first;
  PlatformFile? _selectedFile;
  bool _uploading = false;

  Future<void> _pickFile() async {
    final result = await FilePicker.pickFiles(
      type: FileType.custom,
      allowedExtensions: [
        'pdf',
        'jpg',
        'jpeg',
        'png',
      ],
      withData: false,
    );

    if (result == null || result.files.isEmpty) return;

    final file = result.files.single;

    if (file.path == null) {
      _showMessage('Unable to access the selected file');
      return;
    }

    if (file.size > 10 * 1024 * 1024) {
      _showMessage('File size must not exceed 10 MB');
      return;
    }

    setState(() => _selectedFile = file);
  }

  Future<void> _upload() async {
    if (_selectedFile?.path == null) {
      _showMessage('Please select a document');
      return;
    }

    setState(() => _uploading = true);

    try {
      final api = ref.read(admissionDocumentApiProvider);

      await api.uploadDocument(
        applicationId: widget.applicationId,
        documentType: _documentType,
        file: File(_selectedFile!.path!),
      );

      ref.invalidate(
        admissionDocumentsProvider(widget.applicationId),
      );

      if (!mounted) return;

      _showMessage('Document uploaded successfully');

      Navigator.pop(context, true);
    } catch (error) {
      _showMessage(error.toString());
    } finally {
      if (mounted) {
        setState(() => _uploading = false);
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Upload Document'),
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          const Text(
            'Select document type',
            style: TextStyle(fontWeight: FontWeight.bold),
          ),
          const SizedBox(height: 10),
          DropdownButtonFormField<String>(
            value: _documentType,
            decoration: const InputDecoration(
              border: OutlineInputBorder(),
            ),
            items: documentTypes.map((type) {
              return DropdownMenuItem(
                value: type,
                child: Text(type.replaceAll('_', ' ')),
              );
            }).toList(),
            onChanged: (value) {
              if (value != null) {
                setState(() => _documentType = value);
              }
            },
          ),
          const SizedBox(height: 22),
          InkWell(
            onTap: _uploading ? null : _pickFile,
            borderRadius: BorderRadius.circular(14),
            child: Container(
              padding: const EdgeInsets.all(24),
              decoration: BoxDecoration(
                border: Border.all(
                  color: Colors.blue,
                  style: BorderStyle.solid,
                ),
                borderRadius: BorderRadius.circular(14),
              ),
              child: Column(
                children: [
                  const Icon(
                    Icons.cloud_upload_outlined,
                    size: 50,
                    color: Colors.blue,
                  ),
                  const SizedBox(height: 10),
                  Text(
                    _selectedFile?.name ??
                        'Choose PDF, JPG or PNG file',
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  const SizedBox(height: 5),
                  const Text(
                    'Maximum file size: 10 MB',
                    style: TextStyle(
                      color: Colors.grey,
                      fontSize: 12,
                    ),
                  ),
                ],
              ),
            ),
          ),
          const SizedBox(height: 25),
          SizedBox(
            height: 48,
            child: ElevatedButton.icon(
              onPressed: _uploading ? null : _upload,
              icon: const Icon(Icons.upload),
              label: _uploading
                  ? const CircularProgressIndicator()
                  : const Text('Upload Document'),
            ),
          ),
        ],
      ),
    );
  }
}