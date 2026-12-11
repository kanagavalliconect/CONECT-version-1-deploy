import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/careers_provider.dart';

class CreateJobPage extends ConsumerStatefulWidget {
  const CreateJobPage({super.key});

  @override
  ConsumerState<CreateJobPage> createState() => _CreateJobPageState();
}

class _CreateJobPageState extends ConsumerState<CreateJobPage> {
  final _titleCtrl = TextEditingController();
  final _descCtrl = TextEditingController();
  final _salaryMinCtrl = TextEditingController();
  final _salaryMaxCtrl = TextEditingController();
  final _experienceCtrl = TextEditingController();
  final _reqCtrl = TextEditingController();

  String _type = 'Full-time';
  bool _urgent = false;
  bool _isLoading = false;

  static const _types = ['Full-time', 'Part-time', 'Contract', 'Internship'];

  @override
  void dispose() {
    _titleCtrl.dispose();
    _descCtrl.dispose();
    _salaryMinCtrl.dispose();
    _salaryMaxCtrl.dispose();
    _experienceCtrl.dispose();
    _reqCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (_titleCtrl.text.trim().isEmpty ||
        _descCtrl.text.trim().isEmpty ||
        _salaryMinCtrl.text.trim().isEmpty ||
        _salaryMaxCtrl.text.trim().isEmpty ||
        _experienceCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Please fill all required fields')),
      );
      return;
    }

    final min = int.tryParse(_salaryMinCtrl.text.trim());
    final max = int.tryParse(_salaryMaxCtrl.text.trim());
    if (min == null || max == null || min <= 0 || max < min) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Invalid salary range')),
      );
      return;
    }

    setState(() => _isLoading = true);
    try {
      final success = await ref.read(careersProvider.notifier).createJob(
            title: _titleCtrl.text.trim(),
            description: _descCtrl.text.trim(),
            salaryMin: min,
            salaryMax: max,
            salaryRange: '₹${_formatIndian(min)} - ₹${_formatIndian(max)}',
            experience: _experienceCtrl.text.trim(),
            type: _type,
            urgent: _urgent,
            requirements: _reqCtrl.text
                .split('\n')
                .map((s) => s.trim())
                .where((s) => s.isNotEmpty)
                .toList(),
          );

      if (mounted) {
        if (success) {
          HapticFeedback.mediumImpact();
          context.pop();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text('Failed to post job'),
              backgroundColor: AppColors.danger,
            ),
          );
        }
      }
    } finally {
      if (mounted) setState(() => _isLoading = false);
    }
  }

  String _formatIndian(int n) {
    final s = n.toString();
    if (s.length <= 3) return s;
    return '${s.substring(0, s.length - 3)},${s.substring(s.length - 3)}';
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text(
          'Post a Job',
          style: TextStyle(
              color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: FilledButton(
              onPressed: _isLoading ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: Colors.white,
                foregroundColor: AppColors.primary,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: _isLoading
                  ? SizedBox(
                      width: 18,
                      height: 18,
                      child: CircularProgressIndicator(
                          strokeWidth: 2, color: AppColors.primary),
                    )
                  : const Text('Publish',
                      style: TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 700),
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                // Info banner
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.primary.withOpacity(0.08),
                    borderRadius: BorderRadius.circular(12),
                    border:
                        Border.all(color: AppColors.primary.withOpacity(0.2)),
                  ),
                  child: Row(
                    children: [
                      Icon(Icons.info_outline,
                          color: AppColors.primary, size: 20),
                      const SizedBox(width: 10),
                      Expanded(
                        child: Text(
                          'Jobs you post will be visible to students and parents across your school.',
                          style: TextStyle(
                              fontSize: 12,
                              color: AppColors.primary,
                              fontWeight: FontWeight.w600),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),

                // Job title
                _label('Job Title *'),
                TextField(
                  controller: _titleCtrl,
                  decoration: const InputDecoration(
                    hintText: 'e.g. Senior Mathematics Teacher',
                  ),
                ),
                const SizedBox(height: 16),

                // Description
                _label('Description *'),
                TextField(
                  controller: _descCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText:
                        'Describe the role, responsibilities, and what you are looking for...',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),

                // Salary
                _label('Salary Range (₹) *'),
                Row(
                  children: [
                    Expanded(
                      child: TextField(
                        controller: _salaryMinCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        decoration:
                            const InputDecoration(hintText: 'Min (e.g. 45000)'),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Text('to',
                        style: TextStyle(
                            color: AppColors.textMuted,
                            fontWeight: FontWeight.w600)),
                    const SizedBox(width: 10),
                    Expanded(
                      child: TextField(
                        controller: _salaryMaxCtrl,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly
                        ],
                        decoration:
                            const InputDecoration(hintText: 'Max (e.g. 65000)'),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 16),

                // Experience
                _label('Experience Required *'),
                TextField(
                  controller: _experienceCtrl,
                  decoration: const InputDecoration(
                    hintText: 'e.g. 4-7 Years',
                  ),
                ),
                const SizedBox(height: 16),

                // Type chips
                _label('Employment Type'),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: _types.map((t) {
                    final isSel = _type == t;
                    return GestureDetector(
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _type = t);
                      },
                      child: AnimatedContainer(
                        duration: const Duration(milliseconds: 200),
                        padding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 8),
                        decoration: BoxDecoration(
                          color: isSel ? AppColors.primary : AppColors.surface,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                              color:
                                  isSel ? AppColors.primary : AppColors.border),
                        ),
                        child: Text(
                          t,
                          style: TextStyle(
                            color: isSel ? Colors.white : AppColors.textPrimary,
                            fontWeight: FontWeight.w700,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 16),

                // Requirements
                _label('Requirements (one per line)'),
                TextField(
                  controller: _reqCtrl,
                  maxLines: 4,
                  decoration: const InputDecoration(
                    hintText:
                        'M.Sc. Mathematics\nB.Ed. preferred\n5+ years teaching experience',
                    alignLabelWithHint: true,
                  ),
                ),
                const SizedBox(height: 16),

                // Urgent toggle
                Container(
                  padding: const EdgeInsets.all(14),
                  decoration: BoxDecoration(
                    color: AppColors.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.border),
                  ),
                  child: Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: AppColors.danger.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Text('🔥', style: TextStyle(fontSize: 18)),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Mark as Urgent',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700, fontSize: 14)),
                            Text('Shows a red URGENT badge on the job card',
                                style: TextStyle(
                                    fontSize: 11, color: AppColors.textMuted)),
                          ],
                        ),
                      ),
                      Switch(
                        value: _urgent,
                        activeColor: AppColors.primary,
                        onChanged: (v) => setState(() => _urgent = v),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _label(String text) => Padding(
        padding: const EdgeInsets.only(bottom: 8, left: 4),
        child: Text(
          text,
          style: TextStyle(
              fontWeight: FontWeight.w700,
              fontSize: 13,
              color: AppColors.textPrimary),
        ),
      );
}
