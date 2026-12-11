
import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_evaluation_provider.dart';

class AdmissionEvaluationFormScreen extends ConsumerStatefulWidget {
  final String applicationId;

  const AdmissionEvaluationFormScreen({
    super.key,
    required this.applicationId,
  });

  @override
  ConsumerState<AdmissionEvaluationFormScreen> createState() =>
      _AdmissionEvaluationFormScreenState();
}

class _AdmissionEvaluationFormScreenState
    extends ConsumerState<AdmissionEvaluationFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _marksController = TextEditingController();
  final _maxMarksController = TextEditingController(text: '100');
  final _remarksController = TextEditingController();

  String _evaluationType = 'ACADEMIC_REVIEW';
  String _decision = 'PENDING';

  bool _saving = false;

  static const List<String> _evaluationTypes = [
    'ACADEMIC_REVIEW',
    'ENTRANCE_TEST',
    'INTERVIEW',
  ];

  static const List<String> _decisions = [
    'PENDING',
    'RECOMMENDED',
    'NOT_RECOMMENDED',
  ];

  @override
  void dispose() {
    _marksController.dispose();
    _maxMarksController.dispose();
    _remarksController.dispose();
    super.dispose();
  }

  Future<void> _submitEvaluation() async {
    if (_saving || !mounted) return;

    debugPrint('========== EVALUATION SUBMISSION ==========');
    debugPrint('Application ID: ${widget.applicationId}');
    debugPrint('Evaluation Type: $_evaluationType');
    debugPrint('Decision: $_decision');

    if (!_formKey.currentState!.validate()) {
      debugPrint('Form validation failed');
      return;
    }

    final marksText = _marksController.text.trim();
    final maxMarksText = _maxMarksController.text.trim();

    final marks =
        marksText.isEmpty ? null : double.tryParse(marksText);

    final maxMarks =
        maxMarksText.isEmpty ? null : double.tryParse(maxMarksText);

    if (marksText.isNotEmpty && marks == null) {
      _showMessage('Enter valid marks');
      return;
    }

    if (maxMarksText.isNotEmpty && maxMarks == null) {
      _showMessage('Enter valid maximum marks');
      return;
    }

    if (marks != null && maxMarks == null) {
      _showMessage('Enter maximum marks');
      return;
    }

    if (marks != null && maxMarks != null) {
      if (maxMarks <= 0 || marks < 0 || marks > maxMarks) {
        _showMessage(
          'Marks must be between 0 and maximum marks',
        );
        return;
      }
    }

    setState(() {
      _saving = true;
    });

    var submitted = false;

    try {
      debugPrint('Calling evaluation API...');

      final result = await ref
          .read(admissionEvaluationApiProvider)
          .submitEvaluation(
            applicationId: widget.applicationId,
            evaluationType: _evaluationType,
            decision: _decision,
            marks: marks,
            maxMarks: maxMarks,
            remarks: _remarksController.text,
          );

      debugPrint('========== EVALUATION SUCCESS ==========');
      debugPrint('Evaluation ID: ${result.id}');
      debugPrint('Application ID: ${result.applicationId}');
      debugPrint('Decision: ${result.decision}');
      debugPrint('=========================================');

      submitted = true;

      // Refresh evaluation data.
      ref.invalidate(
        applicationEvaluationsProvider(widget.applicationId),
      );

      ref.invalidate(myAdmissionEvaluationsProvider);

      if (!mounted) return;

      // Close the form and return success to the previous screen.
      Navigator.of(context).pop(true);
      return;
    } on DioException catch (e, stackTrace) {
      debugPrint('========== DIO ERROR ==========');
      debugPrint('Message: ${e.message}');
      debugPrint('Status: ${e.response?.statusCode}');
      debugPrint('Response: ${e.response?.data}');
      debugPrint('URL: ${e.requestOptions.uri}');
      debugPrint('Stack: $stackTrace');
      debugPrint('================================');

      if (!mounted) return;

      final responseData = e.response?.data;
      String message = 'Unable to submit evaluation';

      if (responseData is Map) {
        final serverMessage = responseData['message'];

        if (serverMessage is List) {
          message = serverMessage.join(', ');
        } else if (serverMessage != null) {
          message = serverMessage.toString();
        }
      } else if (responseData is String &&
          responseData.isNotEmpty) {
        message = responseData;
      }

      _showMessage(message);
    } catch (e, stackTrace) {
      debugPrint('========== EVALUATION ERROR ==========');
      debugPrint('Error: $e');
      debugPrint('Type: ${e.runtimeType}');
      debugPrint('Stack: $stackTrace');
      debugPrint('======================================');

      if (!mounted) return;

      _showMessage('Evaluation Error: $e');
    } finally {
      // Do not update state after successful navigation.
      if (mounted && !submitted) {
        setState(() {
          _saving = false;
        });
      }
    }
  }

  void _showMessage(String message) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        behavior: SnackBarBehavior.floating,
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Admission Evaluation'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Text(
              'Application ID: ${widget.applicationId}',
              style: Theme.of(context).textTheme.titleMedium,
            ),

            const SizedBox(height: 20),

            DropdownButtonFormField<String>(
              value: _evaluationType,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Evaluation Type',
                border: OutlineInputBorder(),
              ),
              items: _evaluationTypes.map((type) {
                return DropdownMenuItem<String>(
                  value: type,
                  child: Text(type.replaceAll('_', ' ')),
                );
              }).toList(),
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() {
                          _evaluationType = value;
                        });
                      }
                    },
            ),

            const SizedBox(height: 16),

            TextFormField(
              controller: _marksController,
              keyboardType:
                  const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Marks (optional)',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return null;
                }

                final parsed = double.tryParse(value.trim());

                if (parsed == null || parsed < 0) {
                  return 'Enter valid marks';
                }

                return null;
              },
            ),

            const SizedBox(height: 16),

            TextFormField(
              controller: _maxMarksController,
              keyboardType:
                  const TextInputType.numberWithOptions(
                decimal: true,
              ),
              decoration: const InputDecoration(
                labelText: 'Maximum Marks',
                border: OutlineInputBorder(),
              ),
              validator: (value) {
                if (value == null || value.trim().isEmpty) {
                  return null;
                }

                final parsed = double.tryParse(value.trim());

                if (parsed == null || parsed <= 0) {
                  return 'Enter valid maximum marks';
                }

                return null;
              },
            ),

            const SizedBox(height: 16),

            DropdownButtonFormField<String>(
              value: _decision,
              isExpanded: true,
              decoration: const InputDecoration(
                labelText: 'Teacher Recommendation',
                border: OutlineInputBorder(),
              ),
              items: _decisions.map((decision) {
                return DropdownMenuItem<String>(
                  value: decision,
                  child: Text(
                    decision.replaceAll('_', ' '),
                  ),
                );
              }).toList(),
              onChanged: _saving
                  ? null
                  : (value) {
                      if (value != null) {
                        setState(() {
                          _decision = value;
                        });
                      }
                    },
            ),

            const SizedBox(height: 16),

            TextFormField(
              controller: _remarksController,
              maxLines: 5,
              decoration: const InputDecoration(
                labelText: 'Evaluation Remarks',
                hintText: 'Enter evaluation comments and observations',
                border: OutlineInputBorder(),
                alignLabelWithHint: true,
              ),
            ),

            const SizedBox(height: 24),

            SizedBox(
              height: 50,
              child: FilledButton.icon(
                onPressed: _saving ? null : _submitEvaluation,
                icon: _saving
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(
                          strokeWidth: 2,
                        ),
                      )
                    : const Icon(Icons.save),
                label: Text(
                  _saving ? 'Submitting...' : 'Submit Evaluation',
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
