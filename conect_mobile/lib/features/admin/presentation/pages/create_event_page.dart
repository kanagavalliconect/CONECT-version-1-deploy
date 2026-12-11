import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../shared/widgets/admin/admin_ui.dart';

class CreateEventPage2 extends ConsumerStatefulWidget {
  const CreateEventPage2({super.key});
  @override
  ConsumerState<CreateEventPage2> createState() => _CreateEventPage2State();
}

class _CreateEventPage2State extends ConsumerState<CreateEventPage2> {
  final _title = TextEditingController();
  final _category = TextEditingController(text: 'Academic');
  final _location = TextEditingController();
  final _desc = TextEditingController();
  bool _loading = false;

  @override
  void dispose() {
    _title.dispose();
    _category.dispose();
    _location.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      final start = DateTime.now().add(const Duration(days: 7));
      await DioClient.instance.client.post('/events', data: {
        'title': _title.text,
        'category': _category.text,
        'description': _desc.text,
        'location': _location.text,
        'startAt': start.toIso8601String(),
        'endAt': start.add(const Duration(hours: 4)).toIso8601String(),
      });
      Fluttertoast.showToast(msg: '✅ Event created');
      if (mounted) context.pop();
    } catch (e) {
      Fluttertoast.showToast(msg: '❌ Failed: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: t.textOnPrimary,
        title: Text('Create Event',
            style:
                TextStyle(fontWeight: FontWeight.w800, color: t.textOnPrimary)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AdminSpacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminTextField(
              label: 'Event Title',
              required: true,
              controller: _title,
              prefixIcon: Icons.event_outlined,
            ),
            const SizedBox(height: AdminSpacing.lg),
            AdminTextField(
              label: 'Category',
              required: true,
              controller: _category,
              prefixIcon: Icons.category_outlined,
            ),
            const SizedBox(height: AdminSpacing.lg),
            AdminTextField(
              label: 'Location',
              required: true,
              controller: _location,
              prefixIcon: Icons.location_on_outlined,
            ),
            const SizedBox(height: AdminSpacing.lg),
            AdminTextField(
              label: 'Description',
              controller: _desc,
              prefixIcon: Icons.description_outlined,
              maxLines: 3,
            ),
            const SizedBox(height: AdminSpacing.xxl),
            AdminButton(
              label: 'Create Event',
              icon: Icons.check,
              loading: _loading,
              expand: true,
              onPressed: _submit,
            ),
          ],
        ),
      ),
    );
  }
}
