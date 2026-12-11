import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/admission_settings_provider.dart';

class AdmissionSettingsScreen extends ConsumerStatefulWidget {
  const AdmissionSettingsScreen({super.key});

  @override
  ConsumerState<AdmissionSettingsScreen> createState() =>
      _AdmissionSettingsScreenState();
}

class _AdmissionSettingsScreenState
    extends ConsumerState<AdmissionSettingsScreen> {
  final _yearController = TextEditingController(text: '2026-2027');
  final _feeController = TextEditingController(text: '0');
  final _documentsController = TextEditingController(
    text: 'Birth Certificate,Transfer Certificate,'
        'Previous Marksheet,Passport Size Photo',
  );
  final _classesController = TextEditingController(
    text: 'Class 1,Class 2,Class 3',
  );

  DateTime? _startDate;
  DateTime? _endDate;

  bool _applicationOpen = false;
  bool _entranceTestRequired = false;
  bool _interviewRequired = false;
  bool _saving = false;
  bool _loaded = false;

  @override
  void dispose() {
    _yearController.dispose();
    _feeController.dispose();
    _documentsController.dispose();
    _classesController.dispose();
    super.dispose();
  }

  Future<void> _pickDate({required bool start}) async {
    final selected = await showDatePicker(
      context: context,
      initialDate: start
          ? (_startDate ?? DateTime.now())
          : (_endDate ?? DateTime.now().add(
              const Duration(days: 30),
            )),
      firstDate: DateTime(2020),
      lastDate: DateTime(2040),
    );

    if (selected == null) return;

    setState(() {
      if (start) {
        _startDate = selected;
      } else {
        _endDate = selected;
      }
    });
  }

  void _loadSettings() {
    final year = _yearController.text.trim();

    if (year.isEmpty) return;

    ref.invalidate(admissionSettingsProvider(year));
    _loaded = false;
  }

  void _applySettings(dynamic settings) {
    if (settings == null || _loaded) return;

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _loaded) return;

      setState(() {
        _applicationOpen = settings.applicationOpen;
        _startDate = settings.startDate;
        _endDate = settings.endDate;
        _feeController.text = settings.applicationFee.toString();
        _documentsController.text =
            settings.requiredDocuments.join(',');
        _classesController.text =
            settings.availableClasses.join(',');
        _entranceTestRequired = settings.entranceTestRequired;
        _interviewRequired = settings.interviewRequired;
        _loaded = true;
      });
    });
  }

  Future<void> _save() async {
    final year = _yearController.text.trim();
    final fee = double.tryParse(_feeController.text.trim());

    if (year.isEmpty) {
      _message('Enter academic year');
      return;
    }

    if (fee == null || fee < 0) {
      _message('Enter a valid application fee');
      return;
    }

    if (_startDate != null &&
        _endDate != null &&
        _endDate!.isBefore(_startDate!)) {
      _message('End date cannot be before start date');
      return;
    }

    final documents = _documentsController.text
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();

    final classes = _classesController.text
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();

    setState(() => _saving = true);

    try {
      await ref.read(admissionSettingsApiProvider).saveSettings(
            academicYear: year,
            applicationOpen: _applicationOpen,
            startDate: _startDate,
            endDate: _endDate,
            requiredDocuments: documents,
            availableClasses: classes,
            entranceTestRequired: _entranceTestRequired,
            interviewRequired: _interviewRequired,
            applicationFee: fee,
          );

      ref.invalidate(admissionSettingsProvider(year));

      if (!mounted) return;

      _message('Admission settings saved successfully');
    } catch (e) {
      if (!mounted) return;
      _message('Unable to save settings: $e');
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _message(String value) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(value)),
    );
  }

  String _dateText(DateTime? date) {
    if (date == null) return 'Not selected';

    return '${date.day.toString().padLeft(2, '0')}/'
        '${date.month.toString().padLeft(2, '0')}/'
        '${date.year}';
  }

  @override
  Widget build(BuildContext context) {
    final year = _yearController.text.trim();

    final settingsAsync = ref.watch(
      admissionSettingsProvider(year),
    );

    return Scaffold(
      appBar: AppBar(
        title: const Text('Admission Settings'),
        actions: [
          IconButton(
            onPressed: _loadSettings,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: settingsAsync.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stack) => Center(
          child: Text('Unable to load settings: $error'),
        ),
        data: (settings) {
          _applySettings(settings);

          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _yearController,
                decoration: const InputDecoration(
                  labelText: 'Academic Year',
                  hintText: '2026-2027',
                  border: OutlineInputBorder(),
                ),
                onSubmitted: (_) => _loadSettings(),
              ),
              const SizedBox(height: 16),

              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Open Applications'),
                subtitle: const Text(
                  'Allow students to submit admission applications',
                ),
                value: _applicationOpen,
                onChanged: (value) {
                  setState(() => _applicationOpen = value);
                },
              ),

              const Divider(),

              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Application Start Date'),
                subtitle: Text(_dateText(_startDate)),
                trailing: const Icon(Icons.calendar_month),
                onTap: () => _pickDate(start: true),
              ),

              ListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Application End Date'),
                subtitle: Text(_dateText(_endDate)),
                trailing: const Icon(Icons.calendar_month),
                onTap: () => _pickDate(start: false),
              ),

              const SizedBox(height: 16),

              TextField(
                controller: _feeController,
                keyboardType: const TextInputType.numberWithOptions(
                  decimal: true,
                ),
                decoration: const InputDecoration(
                  labelText: 'Application Fee',
                  prefixText: '₹ ',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 20),

              Text(
                'Admission Requirements',
                style: Theme.of(context).textTheme.titleLarge,
              ),

              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Entrance Examination Required'),
                value: _entranceTestRequired,
                onChanged: (value) {
                  setState(() => _entranceTestRequired = value);
                },
              ),

              SwitchListTile(
                contentPadding: EdgeInsets.zero,
                title: const Text('Interview Required'),
                value: _interviewRequired,
                onChanged: (value) {
                  setState(() => _interviewRequired = value);
                },
              ),

              const SizedBox(height: 16),

              TextField(
                controller: _documentsController,
                maxLines: 4,
                decoration: const InputDecoration(
                  labelText: 'Required Documents',
                  hintText: 'Separate document names with commas',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 16),

              TextField(
                controller: _classesController,
                maxLines: 3,
                decoration: const InputDecoration(
                  labelText: 'Available Classes / Courses',
                  hintText: 'Separate names with commas',
                  border: OutlineInputBorder(),
                ),
              ),

              const SizedBox(height: 24),

              SizedBox(
                height: 50,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  icon: const Icon(Icons.save),
                  label: Text(
                    _saving ? 'Saving...' : 'Save Admission Settings',
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }
}