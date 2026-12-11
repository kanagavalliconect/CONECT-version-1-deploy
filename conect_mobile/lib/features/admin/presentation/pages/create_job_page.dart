import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/admin/admin_ui.dart';

class AdminCreateJobPage extends ConsumerStatefulWidget {
  const AdminCreateJobPage({super.key});
  @override
  ConsumerState<AdminCreateJobPage> createState() => _AdminCreateJobPageState();
}

class _AdminCreateJobPageState extends ConsumerState<AdminCreateJobPage> {
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _desc = TextEditingController();
  final _salaryRange = TextEditingController();
  final _experience = TextEditingController();
  final _type = TextEditingController(text: 'Full-time');
  bool _urgent = false;
  bool _loading = false;

  @override
  void dispose() {
    _title.dispose();
    _desc.dispose();
    _salaryRange.dispose();
    _experience.dispose();
    _type.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!(_formKey.currentState?.validate() ?? false)) return;
    setState(() => _loading = true);
    try {
      await DioClient.instance.client.post('/careers', data: {
        'title': _title.text,
        'description': _desc.text,
        'salaryMin': 40000,
        'salaryMax': 60000,
        'salaryRange': _salaryRange.text,
        'experience': _experience.text,
        'type': _type.text,
        'urgent': _urgent,
        'requirements': ['Auto-generated'],
      });
      Fluttertoast.showToast(msg: 'Job created successfully.');
      if (mounted) context.pop();
    } catch (e) {
      Fluttertoast.showToast(msg: 'Failed to create job: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    return Scaffold(
      backgroundColor: t.background,
      body: LayoutBuilder(
        builder: (context, constraints) {
          final compact = constraints.maxWidth < 600;
          return SingleChildScrollView(
            padding: EdgeInsets.fromLTRB(
              compact ? 16 : 28,
              compact ? 20 : 28,
              compact ? 16 : 28,
              36,
            ),
            child: Center(
              child: ConstrainedBox(
                constraints: const BoxConstraints(maxWidth: 760),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Create Job', style: AdminText.pageTitle(t)),
                    const SizedBox(height: 6),
                    Text(
                      'Share an opportunity with the CONECT community.',
                      style: AdminText.caption(t),
                    ),
                    const SizedBox(height: AdminSpacing.xxl),
                    AdminCard(
                      child: Padding(
                        padding: EdgeInsets.all(compact ? 18 : 24),
                        child: Form(
                          key: _formKey,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              AdminTextField(
                                label: 'Job Title',
                                required: true,
                                controller: _title,
                                hint: 'e.g., Mathematics Teacher',
                                prefixIcon: Icons.work_outline,
                              ),
                              const SizedBox(height: AdminSpacing.lg),
                              AdminTextField(
                                label: 'Description',
                                required: true,
                                controller: _desc,
                                hint:
                                    'Describe the role and its responsibilities',
                                prefixIcon: Icons.description_outlined,
                                maxLines: 4,
                              ),
                              const SizedBox(height: AdminSpacing.lg),
                              AdminTextField(
                                label: 'Salary Range',
                                controller: _salaryRange,
                                hint: 'e.g., ₹30,000–₹45,000 per month',
                                prefixIcon: Icons.currency_rupee,
                              ),
                              const SizedBox(height: AdminSpacing.lg),
                              AdminTextField(
                                label: 'Experience',
                                controller: _experience,
                                hint: 'e.g., 2+ years',
                                prefixIcon: Icons.timeline,
                              ),
                              const SizedBox(height: AdminSpacing.md),
                              Container(
                                decoration: BoxDecoration(
                                  color: t.surfaceAlt,
                                  borderRadius: BorderRadius.circular(12),
                                ),
                                child: SwitchListTile.adaptive(
                                  contentPadding: EdgeInsets.symmetric(
                                    horizontal: compact ? 12 : 16,
                                  ),
                                  title: Text('Urgent Hiring',
                                      style: AdminText.bodyStrong(t)),
                                  subtitle: Text(
                                    'Highlight this role as an urgent opportunity.',
                                    style: AdminText.caption(t),
                                  ),
                                  activeThumbColor: t.primary,
                                  value: _urgent,
                                  onChanged: (v) => setState(() => _urgent = v),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(height: AdminSpacing.xxl),
                    AdminButton(
                      label: 'Create Job',
                      icon: Icons.check,
                      loading: _loading,
                      expand: true,
                      onPressed: _submit,
                    ),
                  ],
                ),
              ),
            ),
          );
        },
      ),
    );
  }
}
