
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_enquiry_provider.dart';

class AdmissionEnquiryFormScreen extends ConsumerStatefulWidget {
  const AdmissionEnquiryFormScreen({super.key});

  @override
  ConsumerState<AdmissionEnquiryFormScreen> createState() =>
      _AdmissionEnquiryFormScreenState();
}

class _AdmissionEnquiryFormScreenState
    extends ConsumerState<AdmissionEnquiryFormScreen> {
  final _formKey = GlobalKey<FormState>();

  final _studentName = TextEditingController();
  final _parentName = TextEditingController();
  final _email = TextEditingController();
  final _phone = TextEditingController();
  final _interestedClass = TextEditingController();
  final _academicYear = TextEditingController();
  final _remarks = TextEditingController();

  String _source = 'WALK_IN';
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    final startYear = now.month >= 6 ? now.year : now.year - 1;
    _academicYear.text = '$startYear-${startYear + 1}';
  }

  @override
  void dispose() {
    _studentName.dispose();
    _parentName.dispose();
    _email.dispose();
    _phone.dispose();
    _interestedClass.dispose();
    _academicYear.dispose();
    _remarks.dispose();
    super.dispose();
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);

    try {
      await ref.read(admissionEnquiryApiProvider).createEnquiry(
            studentName: _studentName.text.trim(),
            parentName: _parentName.text.trim().isEmpty
                ? null
                : _parentName.text.trim(),
            email: _email.text.trim().isEmpty
                ? null
                : _email.text.trim(),
            phone: _phone.text.trim(),
            interestedClass: _interestedClass.text.trim().isEmpty
                ? null
                : _interestedClass.text.trim(),
            academicYear: _academicYear.text.trim(),
            source: _source,
            remarks: _remarks.text.trim().isEmpty
                ? null
                : _remarks.text.trim(),
          );

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Enquiry created successfully')),
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Unable to create enquiry: $error')),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    TextInputType keyboardType = TextInputType.text,
    String? Function(String?)? validator,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        validator: validator,
        decoration: InputDecoration(
          labelText: label,
          border: const OutlineInputBorder(),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: const Text('New Admission Enquiry')),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            _field(
              'Student Name',
              _studentName,
              validator: (value) =>
                  value == null || value.trim().isEmpty
                      ? 'Enter student name'
                      : null,
            ),
            _field('Parent / Guardian Name', _parentName),
            _field(
              'Email Address',
              _email,
              keyboardType: TextInputType.emailAddress,
              validator: (value) {
                if (value == null || value.trim().isEmpty) return null;
                return RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                        .hasMatch(value.trim())
                    ? null
                    : 'Enter a valid email';
              },
            ),
            _field(
              'Phone Number',
              _phone,
              keyboardType: TextInputType.phone,
              validator: (value) =>
                  value == null || value.trim().isEmpty
                      ? 'Enter phone number'
                      : null,
            ),
            _field('Interested Class / Course', _interestedClass),
            _field(
              'Academic Year',
              _academicYear,
              validator: (value) =>
                  value == null || value.trim().isEmpty
                      ? 'Enter academic year'
                      : null,
            ),
            DropdownButtonFormField<String>(
              value: _source,
              decoration: const InputDecoration(
                labelText: 'Enquiry Source',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'WALK_IN',
                  child: Text('Walk-in'),
                ),
                DropdownMenuItem(
                  value: 'WEBSITE',
                  child: Text('Website'),
                ),
                DropdownMenuItem(
                  value: 'PHONE',
                  child: Text('Phone'),
                ),
                DropdownMenuItem(
                  value: 'REFERRAL',
                  child: Text('Referral'),
                ),
                DropdownMenuItem(
                  value: 'ADVERTISEMENT',
                  child: Text('Advertisement'),
                ),
                DropdownMenuItem(
                  value: 'OTHER',
                  child: Text('Other'),
                ),
              ],
              onChanged: (value) {
                if (value != null) setState(() => _source = value);
              },
            ),
            const SizedBox(height: 14),
            _field(
              'Remarks',
              _remarks,
              maxLines: 3,
            ),
            const SizedBox(height: 10),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: _saving
                  ? const SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving...' : 'Create Enquiry'),
            ),
          ],
        ),
      ),
    );
  }
}
