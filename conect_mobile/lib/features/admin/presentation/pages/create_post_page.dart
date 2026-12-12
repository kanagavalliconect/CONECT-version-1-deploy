import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:fluttertoast/fluttertoast.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../../features/feeds/presentation/providers/feeds_provider.dart';
import '../../../../shared/widgets/admin/admin_ui.dart';

class AdminCreatePostPage extends ConsumerStatefulWidget {
  const AdminCreatePostPage({super.key});
  @override
  ConsumerState<AdminCreatePostPage> createState() =>
      _AdminCreatePostPageState();
}

class _AdminCreatePostPageState extends ConsumerState<AdminCreatePostPage> {
  final _content = TextEditingController();
  final _title = TextEditingController();
  final _hashtags = TextEditingController();
  String _category = 'ACHIEVEMENTS';
  bool _loading = false;

  @override
  void dispose() {
    _content.dispose();
    _title.dispose();
    _hashtags.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    setState(() => _loading = true);
    try {
      await DioClient.instance.client.post('/feeds', data: {
        'content': _content.text,
        'title': _title.text,
        'category': _category,
        'hashtags': _hashtags.text,
      });
      await ref.read(feedsProvider.notifier).refresh();
      Fluttertoast.showToast(msg: '✅ Post created');
      if (mounted) context.pop();
    } catch (e) {
      Fluttertoast.showToast(msg: '❌ Failed: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: ref.watch(themeTokensProvider).background,
      appBar: AppBar(
        backgroundColor: ref.watch(themeTokensProvider).primary,
        foregroundColor: ref.watch(themeTokensProvider).textOnPrimary,
        title: Text('Create Post',
            style: TextStyle(
                fontWeight: FontWeight.w800,
                color: ref.watch(themeTokensProvider).textOnPrimary)),
      ),
      body: SingleChildScrollView(
        padding: const EdgeInsets.all(AdminSpacing.xxl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            AdminTextField(
              label: 'Title',
              controller: _title,
              prefixIcon: Icons.title,
            ),
            const SizedBox(height: AdminSpacing.lg),
            AdminTextField(
              label: 'Content',
              required: true,
              controller: _content,
              prefixIcon: Icons.description_outlined,
              maxLines: 4,
            ),
            const SizedBox(height: AdminSpacing.lg),
            AdminTextField(
              label: 'Hashtags',
              controller: _hashtags,
              prefixIcon: Icons.tag,
              hint: '#sports #achievement',
            ),
            const SizedBox(height: AdminSpacing.lg),
            AdminDropdownField<String>(
              label: 'Category',
              value: _category,
              items: const [
                DropdownMenuItem(
                    value: 'ACHIEVEMENTS', child: Text('Achievements')),
                DropdownMenuItem(value: 'EVENTS', child: Text('Events')),
                DropdownMenuItem(value: 'SPORTS', child: Text('Sports')),
                DropdownMenuItem(value: 'NOTICE', child: Text('Notice')),
              ],
              onChanged: (v) => setState(() => _category = v ?? 'ACHIEVEMENTS'),
            ),
            const SizedBox(height: AdminSpacing.xxl),
            AdminButton(
              label: 'Publish Post',
              icon: Icons.send,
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
