import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admissions_provider.dart';

class AdmissionFormPage extends ConsumerStatefulWidget {
  const AdmissionFormPage({super.key});

  @override
  ConsumerState<AdmissionFormPage> createState() => _AdmissionFormPageState();
}

class _AdmissionFormPageState extends ConsumerState<AdmissionFormPage> {
  final _formKey = GlobalKey<FormState>();

  final _firstNameController = TextEditingController();
  final _lastNameController = TextEditingController();
  final _phoneController = TextEditingController();
  final _emailController = TextEditingController();
  final _dobController = TextEditingController();
  final _genderController = TextEditingController();

  final _fatherNameController = TextEditingController();
  final _motherNameController = TextEditingController();
  final _guardianPhoneController = TextEditingController();
  final _parentEmailController = TextEditingController();

  final _addressController = TextEditingController();
  final _cityController = TextEditingController();
  final _stateController = TextEditingController();
  final _pincodeController = TextEditingController();

  final _previousSchoolController = TextEditingController();
  final _previousClassController = TextEditingController();
  final _previousPercentageController = TextEditingController();

  final _applyingClassController = TextEditingController();
  final _academicYearController = TextEditingController();
  final _notesController = TextEditingController();

  String _gender = 'Male';
  String _bloodGroup = '';
  String _category = 'General';
  String _status = 'PENDING';

  bool _isSubmitting = false;

  @override
  void dispose() {
    _firstNameController.dispose();
    _lastNameController.dispose();
    _phoneController.dispose();
    _emailController.dispose();
    _dobController.dispose();
    _genderController.dispose();

    _fatherNameController.dispose();
    _motherNameController.dispose();
    _guardianPhoneController.dispose();
    _parentEmailController.dispose();

    _addressController.dispose();
    _cityController.dispose();
    _stateController.dispose();
    _pincodeController.dispose();

    _previousSchoolController.dispose();
    _previousClassController.dispose();
    _previousPercentageController.dispose();

    _applyingClassController.dispose();
    _academicYearController.dispose();
    _notesController.dispose();

    super.dispose();
  }

  Future<void> _selectDate() async {
    final date = await showDatePicker(
      context: context,
      initialDate: DateTime(2015),
      firstDate: DateTime(1990),
      lastDate: DateTime.now(),
    );

    if (date != null) {
      _dobController.text =
          '${date.year}-${date.month.toString().padLeft(2, '0')}-${date.day.toString().padLeft(2, '0')}';
    }
  }

  Future<void> _submitForm() async {
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSubmitting = true);

    final data = <String, dynamic>{
      'firstName': _firstNameController.text.trim(),
      'lastName': _lastNameController.text.trim(),
      'phone': _phoneController.text.trim(),
      'email': _emailController.text.trim(),
      'dateOfBirth': _dobController.text.trim(),
      'gender': _gender,
      'fatherName': _fatherNameController.text.trim(),
      'motherName': _motherNameController.text.trim(),
      'guardianPhone': _guardianPhoneController.text.trim(),
      'parentEmail': _parentEmailController.text.trim(),
      'address': _addressController.text.trim(),
      'city': _cityController.text.trim(),
      'state': _stateController.text.trim(),
      'pincode': _pincodeController.text.trim(),
      'previousSchool': _previousSchoolController.text.trim(),
      'previousClass': _previousClassController.text.trim(),
      'previousPercentage': _previousPercentageController.text.trim(),
      'applyingClass': _applyingClassController.text.trim(),
      'academicYear': _academicYearController.text.trim(),
      'bloodGroup': _bloodGroup,
      'category': _category,
      'notes': _notesController.text.trim(),
      'status': _status,
    };

    // Remove optional fields that the user left empty.
    data.removeWhere((key, value) => value is String && value.trim().isEmpty);

    try {
      final createAdmission = ref.read(createAdmissionProvider);
      final result = await createAdmission(data);

      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            'Admission application submitted successfully'
            '${result['applicationNo'] != null ? ': ${result['applicationNo']}' : ''}',
          ),
          backgroundColor: Colors.green,
        ),
      );

      Navigator.pop(context, true);
    } catch (error) {
      if (!mounted) return;

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(error.toString()),
          backgroundColor: Colors.red,
        ),
      );
    } finally {
      if (mounted) {
        setState(() => _isSubmitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    return Form(
      key: _formKey,
      child: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          _sectionTitle('Student Information'),
          _field(
            controller: _firstNameController,
            label: 'First Name',
            required: true,
          ),
          _field(
            controller: _lastNameController,
            label: 'Last Name',
          ),
          _field(
            controller: _phoneController,
            label: 'Student Contact Number',
            required: true,
            keyboardType: TextInputType.phone,
          ),
          _field(
            controller: _emailController,
            label: 'Student Email',
            keyboardType: TextInputType.emailAddress,
          ),
          _field(
            controller: _dobController,
            label: 'Date of Birth',
            readOnly: true,
            onTap: _selectDate,
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _gender,
            decoration: const InputDecoration(
              labelText: 'Gender',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(value: 'Male', child: Text('Male')),
              DropdownMenuItem(value: 'Female', child: Text('Female')),
              DropdownMenuItem(value: 'Other', child: Text('Other')),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _gender = value);
            },
          ),
          const SizedBox(height: 12),
          DropdownButtonFormField<String>(
            value: _bloodGroup.isEmpty ? null : _bloodGroup,
            decoration: const InputDecoration(
              labelText: 'Blood Group',
              border: OutlineInputBorder(),
            ),
            items: const [
              'A+',
              'A-',
              'B+',
              'B-',
              'O+',
              'O-',
              'AB+',
              'AB-',
            ].map((value) {
              return DropdownMenuItem(
                value: value,
                child: Text(value),
              );
            }).toList(),
            onChanged: (value) {
              setState(() => _bloodGroup = value ?? '');
            },
          ),
          _sectionTitle('Parent / Guardian Information'),
          _field(
            controller: _fatherNameController,
            label: 'Father Name',
          ),
          _field(
            controller: _motherNameController,
            label: 'Mother Name',
          ),
          _field(
            controller: _guardianPhoneController,
            label: 'Parent / Guardian Phone',
            keyboardType: TextInputType.phone,
          ),
          _field(
            controller: _parentEmailController,
            label: 'Parent Email',
            keyboardType: TextInputType.emailAddress,
          ),
          _sectionTitle('Address Information'),
          _field(
            controller: _addressController,
            label: 'Full Address',
            maxLines: 3,
          ),
          _field(
            controller: _cityController,
            label: 'City',
          ),
          _field(
            controller: _stateController,
            label: 'State',
          ),
          _field(
            controller: _pincodeController,
            label: 'PIN Code',
            keyboardType: TextInputType.number,
          ),
          _sectionTitle('Previous Education'),
          _field(
            controller: _previousSchoolController,
            label: 'Previous School Name',
          ),
          _field(
            controller: _previousClassController,
            label: 'Previous Class',
          ),
          _field(
            controller: _previousPercentageController,
            label: 'Previous Percentage / Grade',
          ),
          _sectionTitle('Admission Details'),
          _field(
            controller: _applyingClassController,
            label: 'Applying Class',
            required: true,
          ),
          _field(
            controller: _academicYearController,
            label: 'Academic Year',
            hint: 'Example: 2026-2027',
          ),
          DropdownButtonFormField<String>(
            value: _category,
            decoration: const InputDecoration(
              labelText: 'Category',
              border: OutlineInputBorder(),
            ),
            items: const [
              DropdownMenuItem(
                value: 'General',
                child: Text('General'),
              ),
              DropdownMenuItem(
                value: 'OBC',
                child: Text('OBC'),
              ),
              DropdownMenuItem(
                value: 'SC',
                child: Text('SC'),
              ),
              DropdownMenuItem(
                value: 'ST',
                child: Text('ST'),
              ),
              DropdownMenuItem(
                value: 'Other',
                child: Text('Other'),
              ),
            ],
            onChanged: (value) {
              if (value != null) setState(() => _category = value);
            },
          ),
          const SizedBox(height: 12),
          _field(
            controller: _notesController,
            label: 'Additional Notes',
            maxLines: 4,
          ),
          const SizedBox(height: 24),
          SizedBox(
            height: 50,
            child: FilledButton.icon(
              onPressed: _isSubmitting ? null : _submitForm,
              icon: _isSubmitting
                  ? const SizedBox(
                      height: 18,
                      width: 18,
                      child: CircularProgressIndicator(
                        strokeWidth: 2,
                        color: Colors.white,
                      ),
                    )
                  : const Icon(Icons.save),
              label: Text(
                _isSubmitting
                    ? 'Submitting...'
                    : 'Submit Admission Application',
              ),
            ),
          ),
          const SizedBox(height: 30),
        ],
      ),
    );
  }

  Widget _sectionTitle(String title) {
    return Padding(
      padding: const EdgeInsets.only(top: 24, bottom: 14),
      child: Text(
        title,
        style: const TextStyle(
          fontSize: 18,
          fontWeight: FontWeight.bold,
        ),
      ),
    );
  }

  Widget _field({
    required TextEditingController controller,
    required String label,
    bool required = false,
    TextInputType keyboardType = TextInputType.text,
    int maxLines = 1,
    bool readOnly = false,
    VoidCallback? onTap,
    String? hint,
  }) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: TextFormField(
        controller: controller,
        keyboardType: keyboardType,
        maxLines: maxLines,
        readOnly: readOnly,
        onTap: onTap,
        decoration: InputDecoration(
          labelText: required ? '$label *' : label,
          hintText: hint,
          border: const OutlineInputBorder(),
        ),
        validator: required
            ? (value) {
                if (value == null || value.trim().isEmpty) {
                  return '$label is required';
                }
                return null;
              }
            : null,
      ),
    );
  }
}
