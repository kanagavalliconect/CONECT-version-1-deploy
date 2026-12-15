import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/careers_provider.dart';

class JobApplicationPage extends ConsumerStatefulWidget {
  final String jobId;
  const JobApplicationPage({super.key, required this.jobId});

  @override
  ConsumerState<JobApplicationPage> createState() => _JobApplicationPageState();
}

class _JobApplicationPageState extends ConsumerState<JobApplicationPage> {
  int _step = 0;
  bool _submitting = false;

  // Form controllers
  final _name = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _experience = TextEditingController();
  final _linkedin = TextEditingController();

  // ✅ Resume state
  String? _resumeFileName;
  Uint8List? _resumeBytes;
  String? _resumeBase64;

  @override
  void dispose() {
    _name.dispose();
    _email.dispose();
    _phone.dispose();
    _experience.dispose();
    _linkedin.dispose();
    super.dispose();
  }

  // ✅ Validate current step before moving forward
  bool _validateStep(int step) {
    if (step == 0) {
      if (_name.text.trim().isEmpty) {
        _showError('Please enter your full name');
        return false;
      }
      final emailRegex = RegExp(r'^[\w\.\-]+@([\w\-]+\.)+[\w\-]{2,4}$');
      if (!emailRegex.hasMatch(_email.text.trim())) {
        _showError('Please enter a valid email');
        return false;
      }
      if (_phone.text.trim().length < 10) {
        _showError('Please enter a valid phone number');
        return false;
      }
    }
    if (step == 1) {
      if (_experience.text.trim().isEmpty) {
        _showError('Please enter your years of experience');
        return false;
      }
      if (_resumeFileName == null) {
        _showError('Please upload your resume to continue');
        return false;
      }
    }
    return true;
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(msg),
          backgroundColor: AppColors.danger,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  void _nextStep() {
    if (!_validateStep(_step)) return;
    if (_step < 2) {
      setState(() => _step++);
    } else {
      _submitApplication();
    }
  }

  void _prevStep() {
    if (_step > 0) setState(() => _step--);
  }

  Future<void> _pickResume() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: ['pdf', 'doc', 'docx'],
        withData: kIsWeb,
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final sizeInMb = file.size / (1024 * 1024);
      if (sizeInMb > 5) {
        _showError('File too large. Max 5MB.');
        return;
      }

      // ✅ Get bytes safely
      Uint8List? bytes;
      if (kIsWeb) {
        bytes = file.bytes;
      } else if (file.path != null) {
        bytes = await File(file.path!).readAsBytes();
      }

      if (bytes == null) {
        _showError('Could not read file');
        return;
      }

      // ✅ Non-nullable local for interpolation
      final bytesNonNull = bytes;
      final extension = file.extension?.toLowerCase();
      final mimeType = switch (extension) {
        'doc' => 'application/msword',
        'docx' =>
          'application/vnd.openxmlformats-officedocument.wordprocessingml.document',
        _ => 'application/pdf',
      };
      final base64String =
          'data:$mimeType;base64,${base64Encode(bytesNonNull)}';

      setState(() {
        _resumeFileName = file.name;
        _resumeBytes = bytesNonNull;
        _resumeBase64 = base64String;
      });

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Resume selected: ${file.name}'),
            backgroundColor: AppColors.success,
            duration: const Duration(seconds: 1),
          ),
        );
      }
    } catch (e) {
      _showError('Failed to pick file: $e');
    }
  }

  // ✅ Pick resume file

  Future<void> _submitApplication() async {
    setState(() => _submitting = true);
    try {
      var source = 'SCHOOL';
      var databaseId = widget.jobId;
      final separator = widget.jobId.indexOf(':');
      if (separator > 0) {
        final prefix = widget.jobId.substring(0, separator).toUpperCase();
        if (prefix == 'SCHOOL' || prefix == 'COLLEGE') {
          source = prefix;
          databaseId = widget.jobId.substring(separator + 1);
        }
      }
      final jobs = ref.read(careersProvider).valueOrNull;
      if (jobs != null) {
        for (final job in jobs) {
          if (job.id == widget.jobId) {
            source = job.sourceKey;
            databaseId = job.databaseId;
            break;
          }
        }
      }
      final endpoint = source == 'COLLEGE'
          ? '/community/careers/COLLEGE/${Uri.encodeComponent(databaseId)}/apply'
          : '/careers/${Uri.encodeComponent(databaseId)}/apply';

      await DioClient.instance.client.post(
        endpoint,
        data: {
          'resumeUrl': _resumeBase64 ?? 'data:application/pdf;base64,',
          'resumeFileName': _resumeFileName,
          'applicantName': _name.text.trim(),
          'applicantEmail': _email.text.trim(),
          'applicantPhone': _phone.text.trim(),
          'experience': _experience.text.trim(),
          'linkedin': _linkedin.text.trim(),
        },
      );

      if (mounted) {
        showDialog(
          context: context,
          barrierDismissible: false,
          builder: (ctx) => AlertDialog(
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.check_circle,
                    color: AppColors.success, size: 64),
                const SizedBox(height: 16),
                const Text(
                  'Application Submitted!',
                  style: TextStyle(fontSize: 20, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 8),
                Text(
                  'Your application has been received. Our HR team will review it shortly.',
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.textMuted),
                ),
                const SizedBox(height: 24),
                SizedBox(
                  width: double.infinity,
                  child: ElevatedButton(
                    onPressed: () {
                      Navigator.pop(ctx);
                      context.pop();
                    },
                    child: const Text('Done'),
                  ),
                ),
              ],
            ),
          ),
        );
      }
    } on DioException catch (e) {
      if (mounted) {
        _showError(DioClient.handleError(e).message);
      }
    } catch (e) {
      if (mounted) {
        _showError('Failed to submit application: $e');
      }
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final jobsAsync = ref.watch(careersProvider);

    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        title: Text('Apply: Step ${_step + 1} of 3'),
        backgroundColor: const Color(0xFF0F172A),
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        titleTextStyle: const TextStyle(
          color: Colors.white,
          fontSize: 20,
          fontWeight: FontWeight.w600,
        ),
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
      ),
      body: jobsAsync.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (_, __) => const Center(child: Text('Failed to load job')),
        data: (jobs) {
          final job = jobs.firstWhere((j) => j.id == widget.jobId);

          return Column(
            children: [
              // Progress Bar
              LinearProgressIndicator(
                value: (_step + 1) / 3,
                backgroundColor: AppColors.border,
                valueColor: AlwaysStoppedAnimation(AppColors.primary),
                minHeight: 4,
              ),

              Expanded(
                child: SingleChildScrollView(
                  padding: const EdgeInsets.all(20),
                  child: [
                    _buildPersonalStep(job),
                    _buildProfessionalStep(),
                    _buildDocumentsStep(),
                  ][_step],
                ),
              ),

              // Bottom Navigation
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: AppColors.border)),
                ),
                child: Row(
                  children: [
                    if (_step > 0)
                      Expanded(
                        child: OutlinedButton(
                          onPressed: _submitting ? null : _prevStep,
                          style: OutlinedButton.styleFrom(
                              minimumSize: const Size(0, 50)),
                          child: const Text('Back'),
                        ),
                      ),
                    if (_step > 0) const SizedBox(width: 12),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton(
                        onPressed: _submitting ? null : _nextStep,
                        style: ElevatedButton.styleFrom(
                            minimumSize: const Size(0, 50)),
                        child: _submitting
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2),
                              )
                            : Text(
                                _step == 2 ? 'Submit Application' : 'Continue'),
                      ),
                    ),
                  ],
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  // ─── STEP 1: PERSONAL ───
  Widget _buildPersonalStep(JobModel job) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          'Applying for: ${job.title}',
          style: TextStyle(
              fontSize: 16,
              fontWeight: FontWeight.w800,
              color: AppColors.primary),
        ),
        const SizedBox(height: 24),
        const Text('Personal Information',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        _field(_name, 'Full Name', Icons.person_outline),
        _field(_email, 'Email Address', Icons.email_outlined,
            keyboardType: TextInputType.emailAddress),
        _field(_phone, 'Phone Number', Icons.phone_outlined,
            keyboardType: TextInputType.phone),
        _field(_linkedin, 'LinkedIn Profile (Optional)', Icons.link),
      ],
    );
  }

  // ─── STEP 2: PROFESSIONAL ───
  Widget _buildProfessionalStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Professional Details',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        _field(_experience, 'Total Years of Experience', Icons.timeline,
            keyboardType: TextInputType.number),
        const SizedBox(height: 16),
        const Text('Current Resume/CV',
            style: TextStyle(fontWeight: FontWeight.w600, fontSize: 14)),
        const SizedBox(height: 8),
        GestureDetector(
          onTap: _submitting ? null : _pickResume,
          child: Container(
            width: double.infinity,
            padding: const EdgeInsets.all(24),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(
                color: _resumeFileName != null
                    ? AppColors.success
                    : AppColors.border,
                width: 1.5,
              ),
            ),
            child: Column(
              children: [
                Icon(
                  _resumeFileName != null
                      ? Icons.check_circle_rounded
                      : Icons.upload_file,
                  size: 40,
                  color: _resumeFileName != null
                      ? AppColors.success
                      : AppColors.primary,
                ),
                const SizedBox(height: 12),
                Text(
                  _resumeFileName ?? 'Click to upload Resume',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    fontWeight: FontWeight.w700,
                    color: _resumeFileName != null
                        ? AppColors.success
                        : AppColors.primary,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  _resumeFileName != null
                      ? 'Tap to change'
                      : 'PDF, DOCX up to 5MB',
                  style:
                      TextStyle(fontSize: 12, color: AppColors.textMuted),
                ),
              ],
            ),
          ),
        ),
      ],
    );
  }

  // ─── STEP 3: REVIEW ───
  Widget _buildDocumentsStep() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        const Text('Review & Submit',
            style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800)),
        const SizedBox(height: 16),
        Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: Column(
            children: [
              _reviewRow('Name', _name.text),
              const Divider(),
              _reviewRow('Email', _email.text),
              const Divider(),
              _reviewRow('Phone', _phone.text),
              const Divider(),
              _reviewRow('Experience', '${_experience.text} years'),
              const Divider(),
              _reviewRow('Resume', _resumeFileName ?? 'N/A'),
            ],
          ),
        ),
        const SizedBox(height: 24),
        Row(
          children: [
            Icon(Icons.info_outline, color: AppColors.primary, size: 20),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                'By submitting, you agree to our Terms & Conditions and Privacy Policy.',
                style: TextStyle(fontSize: 12, color: AppColors.textMuted),
              ),
            ),
          ],
        ),
      ],
    );
  }

  Widget _field(
    TextEditingController controller,
    String label,
    IconData icon, {
    TextInputType? keyboardType,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: TextField(
        controller: controller,
        keyboardType: keyboardType,
        decoration: InputDecoration(
          labelText: label,
          prefixIcon: Icon(icon, color: AppColors.textMuted),
          filled: true,
          fillColor: Colors.white,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border),
          ),
          enabledBorder: OutlineInputBorder(
            borderRadius: BorderRadius.circular(12),
            borderSide: const BorderSide(color: AppColors.border),
          ),
        ),
      ),
    );
  }

  Widget _reviewRow(String label, String value) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 8),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label,
              style: TextStyle(color: AppColors.textMuted, fontSize: 13)),
          Flexible(
            child: Text(
              value.isEmpty ? 'N/A' : value,
              style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 13),
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}
