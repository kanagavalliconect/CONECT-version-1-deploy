import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../../../../core/network/dio_client.dart';
import '../../providers/managers_provider.dart';

class AddManagerPage extends ConsumerStatefulWidget {
  const AddManagerPage({super.key});

  @override
  ConsumerState<AddManagerPage> createState() => _AddManagerPageState();
}

class _AddManagerPageState extends ConsumerState<AddManagerPage> {
  final _formKey = GlobalKey<FormState>();
  final _nameCtrl = TextEditingController();
  final _emailCtrl = TextEditingController();
  final _phoneCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  String? _schoolId;
  bool _isLoading = false;
  bool _loadingSchools = true;
  String? _schoolsError;
  List<Map<String, dynamic>> _schools = [];

  @override
  void initState() {
    super.initState();
    _fetchSchools();
  }

  @override
  void dispose() {
    _nameCtrl.dispose();
    _emailCtrl.dispose();
    _phoneCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _fetchSchools() async {
    setState(() {
      _loadingSchools = true;
      _schoolsError = null;
    });
    try {
      final res = await DioClient.instance.client
          .get('/users/managers/available-schools');
      final data = res.data;
      if (data is List) {
        setState(() {
          _schools = data.cast<Map<String, dynamic>>();
          _loadingSchools = false;
        });
      } else {
        setState(() {
          _schools = [];
          _loadingSchools = false;
        });
      }
    } catch (e) {
      setState(() {
        _schoolsError = e.toString();
        _loadingSchools = false;
      });
    }
  }

  Future<void> _submit() async {
    if (_schoolId == null) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Please select an institution'),
          backgroundColor: SuperAdminTheme.danger,
        ),
      );
      return;
    }
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isLoading = true);
    try {
      await DioClient.instance.client.post('/users/manager', data: {
        'name': _nameCtrl.text.trim(),
        'email': _emailCtrl.text.trim(),
        'phone': _phoneCtrl.text.trim().isEmpty ? null : _phoneCtrl.text.trim(),
        'password': _passwordCtrl.text,
        'schoolId': _schoolId,
      });
      ref.invalidate(managersListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Manager created successfully'),
              backgroundColor: SuperAdminTheme.success),
        );
        context.pop();
      }
    } catch (e) {
      String msg = 'Failed to create manager';
      if (e.toString().contains('already')) {
        msg = 'Email already in use';
      } else if (e.toString().contains('400')) {
        msg = 'Invalid data. Check all fields.';
      }
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(msg), backgroundColor: SuperAdminTheme.danger),
        );
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Center(
        child: Container(
          constraints: const BoxConstraints(maxWidth: 700),
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: SuperAdminTheme.border),
          ),
          child: Form(
            key: _formKey,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Add Manager',
                    style:
                        TextStyle(fontSize: 22, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                const Text(
                    'Create a manager account and assign to an institution.',
                    style: TextStyle(color: SuperAdminTheme.textMuted)),
                const SizedBox(height: 24),
                const Text('Personal Information',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _nameCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Full Name *', border: OutlineInputBorder()),
                  validator: (v) => v!.isEmpty ? 'Required' : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _emailCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Email *', border: OutlineInputBorder()),
                  validator: (v) => v!.isEmpty || !v.contains('@')
                      ? 'Valid email required'
                      : null,
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _phoneCtrl,
                  decoration: const InputDecoration(
                      labelText: 'Phone (optional)',
                      border: OutlineInputBorder()),
                ),
                const SizedBox(height: 24),
                const Text('Institution Assignment',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                _buildSchoolSelector(),
                const SizedBox(height: 24),
                const Text('Account Setup',
                    style:
                        TextStyle(fontSize: 16, fontWeight: FontWeight.w800)),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _passwordCtrl,
                  obscureText: true,
                  decoration: const InputDecoration(
                      labelText: 'Temporary Password * (min 6)',
                      border: OutlineInputBorder()),
                  validator: (v) => v!.length < 6 ? 'Min 6 characters' : null,
                ),
                const SizedBox(height: 32),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => context.pop(),
                        style: OutlinedButton.styleFrom(
                            padding: const EdgeInsets.symmetric(vertical: 16)),
                        child: const Text('Cancel'),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Expanded(
                      flex: 2,
                      child: FilledButton(
                        onPressed:
                            (_isLoading || _schools.isEmpty) ? null : _submit,
                        style: FilledButton.styleFrom(
                          backgroundColor: SuperAdminTheme.maroonPrimary,
                          padding: const EdgeInsets.symmetric(vertical: 16),
                        ),
                        child: _isLoading
                            ? const SizedBox(
                                width: 20,
                                height: 20,
                                child: CircularProgressIndicator(
                                    color: Colors.white, strokeWidth: 2))
                            : const Text('Create Manager'),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildSchoolSelector() {
    if (_loadingSchools) {
      return const Padding(
        padding: EdgeInsets.symmetric(vertical: 16),
        child: Row(
          children: [
            SizedBox(
                width: 20,
                height: 20,
                child: CircularProgressIndicator(strokeWidth: 2)),
            SizedBox(width: 12),
            Text('Loading institutions...'),
          ],
        ),
      );
    }

    if (_schoolsError != null) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: SuperAdminTheme.danger.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: SuperAdminTheme.danger.withOpacity(0.3)),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            const Row(
              children: [
                Icon(Icons.error_outline, color: SuperAdminTheme.danger),
                SizedBox(width: 8),
                Expanded(
                  child: Text('Could not load institutions',
                      style: TextStyle(
                          fontWeight: FontWeight.w700,
                          color: SuperAdminTheme.danger)),
                ),
              ],
            ),
            const SizedBox(height: 8),
            Text(_schoolsError!,
                style: const TextStyle(
                    fontSize: 11, color: SuperAdminTheme.danger),
                maxLines: 5,
                overflow: TextOverflow.ellipsis),
            const SizedBox(height: 8),
            TextButton.icon(
              onPressed: _fetchSchools,
              icon: const Icon(Icons.refresh, size: 16),
              label: const Text('Retry'),
              style:
                  TextButton.styleFrom(foregroundColor: SuperAdminTheme.danger),
            ),
          ],
        ),
      );
    }

    if (_schools.isEmpty) {
      return Container(
        padding: const EdgeInsets.all(16),
        decoration: BoxDecoration(
          color: SuperAdminTheme.warning.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(color: SuperAdminTheme.warning.withOpacity(0.3)),
        ),
        child: const Row(
          children: [
            Icon(Icons.info_outline, color: SuperAdminTheme.warning),
            SizedBox(width: 8),
            Expanded(
              child: Text(
                  'No institutions available. Please create a school first.',
                  style: TextStyle(color: SuperAdminTheme.warning)),
            ),
          ],
        ),
      );
    }

    return DropdownButtonFormField<String>(
      decoration: const InputDecoration(
        labelText: 'Assign to Institution *',
        border: OutlineInputBorder(),
        prefixIcon: Icon(Icons.school_outlined),
      ),
      value: _schoolId,
      items: _schools.map((s) {
        final name = s['name']?.toString() ?? 'Unnamed';
        final code = s['code']?.toString() ?? '';
        final type = s['institutionType']?.toString() ??
            s['type']?.toString() ??
            'SCHOOL';
        return DropdownMenuItem(
          value: s['id']?.toString(),
          child: Text('$name ($code) — $type'),
        );
      }).toList(),
      onChanged: (v) => setState(() => _schoolId = v),
      validator: (v) => v == null ? 'Select an institution' : null,
    );
  }
}
