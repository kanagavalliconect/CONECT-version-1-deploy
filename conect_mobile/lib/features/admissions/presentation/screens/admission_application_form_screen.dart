import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../data/models/admission_application_model.dart';
import '../providers/admission_application_provider.dart';

class AdmissionApplicationFormScreen extends ConsumerStatefulWidget {
  final AdmissionApplicationModel? application;

  const AdmissionApplicationFormScreen({
    super.key,
    this.application,
  });

  @override
  ConsumerState<AdmissionApplicationFormScreen> createState() =>
      _AdmissionApplicationFormScreenState();
}

class _AdmissionApplicationFormScreenState
    extends ConsumerState<AdmissionApplicationFormScreen> {
  final _formKey = GlobalKey<FormState>();

  late final TextEditingController _firstName;
  late final TextEditingController _lastName;
  late final TextEditingController _email;
  late final TextEditingController _phone;
  late final TextEditingController _dob;
  late final TextEditingController _applyingClass;
  late final TextEditingController _academicYear;
  late final TextEditingController _address;
  late final TextEditingController _parentName;
  late final TextEditingController _parentPhone;

  String? _gender;
  bool _saving = false;

  bool get _editing => widget.application != null;

  @override
  void initState() {
    super.initState();

    final app = widget.application;

    _firstName = TextEditingController(text: app?.firstName ?? '');
    _lastName = TextEditingController(text: app?.lastName ?? '');
    _email = TextEditingController(text: app?.email ?? '');
    _phone = TextEditingController(text: app?.phone ?? '');
    _dob = TextEditingController(text: app?.dateOfBirth ?? '');
    _applyingClass =
        TextEditingController(text: app?.applyingClass ?? '');
    _academicYear = TextEditingController(
      text: app?.academicYear ??
          '${DateTime.now().year}-${DateTime.now().year + 1}',
    );
    _address = TextEditingController(text: app?.address ?? '');
    _parentName = TextEditingController(text: app?.parentName ?? '');
    _parentPhone = TextEditingController(text: app?.parentPhone ?? '');
    _gender = app?.gender;
  }

  @override
  void dispose() {
    _firstName.dispose();
    _lastName.dispose();
    _email.dispose();
    _phone.dispose();
    _dob.dispose();
    _applyingClass.dispose();
    _academicYear.dispose();
    _address.dispose();
    _parentName.dispose();
    _parentPhone.dispose();
    super.dispose();
  }

  Widget _field(
    String label,
    TextEditingController controller, {
    bool required = false,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 15),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        decoration: InputDecoration(
          labelText: label,
          border: OutlineInputBorder(
            borderRadius: BorderRadius.circular(10),
          ),
        ),
        validator: (value) {
          if (required &&
              (value == null || value.trim().isEmpty)) {
            return '$label is required';
          }

          if (label == 'Email' &&
              value != null &&
              value.trim().isNotEmpty &&
              !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$')
                  .hasMatch(value.trim())) {
            return 'Enter a valid email address';
          }

          if ((label == 'Phone' || label == 'Parent Phone') &&
              value != null &&
              value.trim().isNotEmpty &&
              !RegExp(r'^[0-9+\-\s]{7,15}$')
                  .hasMatch(value.trim())) {
            return 'Enter a valid phone number';
          }

          return null;
        },
      ),
    );
  }

  Future<void> _save({required bool submit}) async {
    if (!_formKey.currentState!.validate()) return;

    if (_gender == null || _gender!.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please select gender')),
      );
      return;
    }

    setState(() => _saving = true);

    try {
      final api = ref.read(admissionApplicationApiProvider);

      final payload = {
        'firstName': _firstName.text.trim(),
        'lastName': _lastName.text.trim(),
        'email': _email.text.trim(),
        'phone': _phone.text.trim(),
        'dateOfBirth': _dob.text.trim().isEmpty
            ? null
            : _dob.text.trim(),
        'gender': _gender,
        'applyingClass': _applyingClass.text.trim(),
        'academicYear': _academicYear.text.trim(),
        'address': _address.text.trim().isEmpty
            ? null
            : _address.text.trim(),
        'parentName': _parentName.text.trim().isEmpty
            ? null
            : _parentName.text.trim(),
        'parentPhone': _parentPhone.text.trim().isEmpty
            ? null
            : _parentPhone.text.trim(),
      };

      AdmissionApplicationModel saved;

      if (_editing) {
        saved = await api.updateDraft(
          widget.application!.id,
          payload,
        );
      } else {
        saved = await api.createDraft(payload);
      }

      if (submit) {
        saved = await api.submitApplication(saved.id);
      }

      ref.invalidate(admissionApplicationsProvider);
      ref.invalidate(admissionApplicationDetailsProvider(saved.id));

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            submit
                ? 'Application submitted successfully'
                : 'Draft saved successfully',
          ),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, saved);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isDraft = widget.application == null ||
        widget.application!.status == 'DRAFT';

    return Scaffold(
      appBar: AppBar(
        title: Text(_editing ? 'Edit Application' : 'New Application'),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            const Text(
              'Student Information',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
            _field('First Name', _firstName, required: true),
            _field('Last Name', _lastName, required: true),
            _field(
              'Email',
              _email,
              required: true,
              keyboardType: TextInputType.emailAddress,
            ),
            _field(
              'Phone',
              _phone,
              required: true,
              keyboardType: TextInputType.phone,
            ),
            _field(
              'Date of Birth (YYYY-MM-DD)',
              _dob,
            ),
            DropdownButtonFormField<String>(
              value: _gender,
              decoration: const InputDecoration(
                labelText: 'Gender',
                border: OutlineInputBorder(),
              ),
              items: const [
                DropdownMenuItem(
                  value: 'MALE',
                  child: Text('Male'),
                ),
                DropdownMenuItem(
                  value: 'FEMALE',
                  child: Text('Female'),
                ),
                DropdownMenuItem(
                  value: 'OTHER',
                  child: Text('Other'),
                ),
              ],
              onChanged: (value) {
                setState(() => _gender = value);
              },
            ),
            const SizedBox(height: 20),
            const Text(
              'Admission Information',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
            _field(
              'Applying Class / Course',
              _applyingClass,
              required: true,
            ),
            _field(
              'Academic Year',
              _academicYear,
              required: true,
            ),
            _field('Address', _address, maxLines: 3),
            const SizedBox(height: 20),
            const Text(
              'Parent / Guardian Information',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.bold,
              ),
            ),
            const SizedBox(height: 15),
            _field('Parent Name', _parentName),
            _field(
              'Parent Phone',
              _parentPhone,
              keyboardType: TextInputType.phone,
            ),
            const SizedBox(height: 20),
            if (isDraft) ...[
              SizedBox(
                height: 48,
                child: OutlinedButton(
                  onPressed: _saving
                      ? null
                      : () => _save(submit: false),
                  child: const Text('Save as Draft'),
                ),
              ),
              const SizedBox(height: 12),
              SizedBox(
                height: 48,
                child: ElevatedButton(
                  onPressed: _saving
                      ? null
                      : () => _save(submit: true),
                  child: _saving
                      ? const CircularProgressIndicator()
                      : const Text('Submit Application'),
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }
}