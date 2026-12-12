import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/super_admin_theme.dart';
import '../../../../../features/feeds/presentation/providers/feeds_provider.dart';

class _Target {
  final String id;
  final String label;
  final String audience;
  final String? targetAudience;
  final String? schoolId;

  const _Target({
    required this.id,
    required this.label,
    required this.audience,
    this.targetAudience,
    this.schoolId,
  });
}

final _targetsProvider = FutureProvider.autoDispose<List<_Target>>((ref) async {
  final res = await DioClient.instance.client.get('/schools');
  final rawSchools = (res.data as List? ?? [])
      .map((e) => Map<String, dynamic>.from(e))
      .where((s) => s['name'] != 'Platform HQ')
      .toList();

  final targets = <_Target>[
    const _Target(
      id: 'all',
      label: '🌐  All Users — every account on Conect',
      audience: 'PLATFORM',
      targetAudience: 'ALL',
    ),
    const _Target(
      id: 'all_students',
      label: '🎓  All Students — across every school',
      audience: 'PLATFORM',
      targetAudience: 'STUDENTS',
    ),
    const _Target(
      id: 'all_teachers',
      label: '👨‍🏫  All Teachers — across every school',
      audience: 'PLATFORM',
      targetAudience: 'TEACHERS',
    ),
    const _Target(
      id: 'all_parents',
      label: '👨‍👩‍👧  All Parents — across every school',
      audience: 'PLATFORM',
      targetAudience: 'PARENTS',
    ),
    const _Target(
      id: 'all_admins',
      label: '🛠  All Admins — across every school',
      audience: 'PLATFORM',
      targetAudience: 'ADMINS',
    ),
    const _Target(
      id: 'public',
      label: '🌍  Public Users — only public feed',
      audience: 'PUBLIC',
      targetAudience: 'PUBLIC',
    ),
  ];

  for (final s in rawSchools) {
    targets.add(_Target(
      id: 'school_${s['id']}',
      label: '🏫  ${s['name']} (${s['code']}) — entire school',
      audience: 'INSTITUTION',
      targetAudience: 'ALL',
      schoolId: s['id'] as String?,
    ));
  }

  return targets;
});

class SuperAdminCreatePostPage extends ConsumerStatefulWidget {
  const SuperAdminCreatePostPage({super.key});
  @override
  ConsumerState<SuperAdminCreatePostPage> createState() =>
      _SuperAdminCreatePostPageState();
}

class _SuperAdminCreatePostPageState
    extends ConsumerState<SuperAdminCreatePostPage> {
  final _contentCtrl = TextEditingController();
  final _titleCtrl = TextEditingController();
  String? _selectedTargetId;
  _Target? _selectedTarget;
  bool _posting = false;

  // 👇 Media state
  XFile? _pickedMedia;
  String? _mediaBase64;
  bool _isVideo = false;

  Future<void> _pickMedia({required bool isVideo}) async {
    final picker = ImagePicker();
    try {
      final XFile? file;
      if (isVideo) {
        file = await picker.pickVideo(
          source: ImageSource.gallery,
        );
      } else {
        file = await picker.pickImage(
          source: ImageSource.gallery,
          maxWidth: 1600,
          imageQuality: 85,
        );
      }
      if (file == null) return;

      final bytes = await file.readAsBytes();
      final base64Str =
          'data:${isVideo ? 'video' : 'image'}/${file.mimeType?.split('/').last ?? 'png'};base64,${base64Encode(bytes)}';

      setState(() {
        _pickedMedia = file;
        _mediaBase64 = base64Str;
        _isVideo = isVideo;
      });
    } catch (e) {
      if (mounted) _showError('Failed to pick media: $e');
    }
  }

  void _clearMedia() {
    setState(() {
      _pickedMedia = null;
      _mediaBase64 = null;
      _isVideo = false;
    });
  }

  Future<String> _uploadMedia(XFile file) async {
    final MultipartFile multipart = kIsWeb
        ? MultipartFile.fromBytes(
            await file.readAsBytes(),
            filename: file.name,
          )
        : await MultipartFile.fromFile(
            file.path,
            filename: file.name,
          );
    final response = await DioClient.instance.client.post(
      '/feeds/upload-video',
      data: FormData.fromMap({'file': multipart}),
    );
    final responseData = response.data;
    final publicUrl =
        responseData is Map ? responseData['publicUrl']?.toString() : null;
    if (publicUrl == null || publicUrl.isEmpty) {
      throw StateError('The media upload did not return a public URL.');
    }
    return publicUrl;
  }

  Future<void> _submit() async {
    // Clear any old snackbars first
    ScaffoldMessenger.of(context).clearSnackBars();

    if (_contentCtrl.text.trim().isEmpty) {
      _showError('Content cannot be empty');
      return;
    }
    if (_selectedTarget == null) {
      _showError('Please select who to send this post to');
      return;
    }

    setState(() => _posting = true);
    try {
      final mediaUrl =
          _pickedMedia == null ? null : await _uploadMedia(_pickedMedia!);
      final payload = <String, dynamic>{
        'content': _contentCtrl.text.trim(),
        if (_titleCtrl.text.trim().isNotEmpty) 'title': _titleCtrl.text.trim(),
        'audience': _selectedTarget!.audience,
        if (_selectedTarget!.targetAudience != null)
          'targetAudience': _selectedTarget!.targetAudience,
        if (_selectedTarget!.schoolId != null)
          'targetSchoolId': _selectedTarget!.schoolId,
        if (mediaUrl != null) 'mediaUrl': mediaUrl,
      };

      await DioClient.instance.client.post('/posts', data: payload);
      await ref.read(feedsProvider.notifier).refresh();

      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('Post published to "${_selectedTarget!.label}"'),
            backgroundColor: Colors.green,
          ),
        );
        context.pop();
      }
    } catch (e) {
      if (mounted) _showError('Failed: $e');
    } finally {
      if (mounted) setState(() => _posting = false);
    }
  }

  void _showError(String msg) {
    ScaffoldMessenger.of(context).clearSnackBars(); // 👈 ADD THIS
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(msg),
        backgroundColor: Colors.red,
        duration: const Duration(seconds: 2), // 👈 shorter
      ),
    );
  }

  @override
  void dispose() {
    _contentCtrl.dispose();
    _titleCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final targetsAsync = ref.watch(_targetsProvider);

    return Scaffold(
      backgroundColor: SuperAdminTheme.background,
      body: SafeArea(
        bottom: true,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 600;
            final horizontalPadding = compact ? 18.0 : 32.0;

            return SingleChildScrollView(
              keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
              padding: EdgeInsets.fromLTRB(
                horizontalPadding,
                compact ? 20 : 28,
                horizontalPadding,
                28,
              ),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 780),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'Create a Post',
                        style: TextStyle(
                          color: SuperAdminTheme.textPrimary,
                          fontSize: compact ? 24 : 28,
                          fontWeight: FontWeight.w800,
                          letterSpacing: -0.5,
                        ),
                      ),
                      const SizedBox(height: 5),
                      const Text(
                        'Choose who should see this post',
                        style: TextStyle(
                          color: SuperAdminTheme.textMuted,
                          fontSize: 14,
                        ),
                      ),
                      SizedBox(height: compact ? 26 : 32),
                      _fieldLabel('Send To'),
                      const SizedBox(height: 9),
                      targetsAsync.when(
                        loading: () => const Padding(
                          padding: EdgeInsets.symmetric(vertical: 18),
                          child: LinearProgressIndicator(
                            color: SuperAdminTheme.maroonPrimary,
                            backgroundColor: Color(0xFFEFF2F6),
                            minHeight: 2,
                          ),
                        ),
                        error: (e, _) => Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(14),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(14),
                            border: Border.all(color: const Color(0xFFE4E4E7)),
                          ),
                          child: Text(
                            'Failed to load targets: $e',
                            style: const TextStyle(
                              color: SuperAdminTheme.textMuted,
                              fontSize: 13,
                            ),
                          ),
                        ),
                        data: (targets) => DropdownButtonFormField<String>(
                          initialValue: _selectedTargetId,
                          isExpanded: true,
                          icon: const Icon(
                            Icons.keyboard_arrow_down_rounded,
                            color: SuperAdminTheme.maroonPrimary,
                          ),
                          decoration: _inputDecoration(
                            hintText: 'Choose recipients',
                            prefixIcon: Icons.people_alt_outlined,
                          ),
                          items: targets.map((target) {
                            return DropdownMenuItem<String>(
                              value: target.id,
                              child: Text(
                                target.label,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(
                                  color: SuperAdminTheme.textPrimary,
                                  fontSize: 14,
                                ),
                              ),
                            );
                          }).toList(),
                          onChanged: (value) {
                            setState(() {
                              _selectedTargetId = value;
                              _selectedTarget = targets
                                  .firstWhere((target) => target.id == value);
                            });
                          },
                        ),
                      ),
                      const SizedBox(height: 24),
                      _fieldLabel('Title (optional)'),
                      const SizedBox(height: 9),
                      TextField(
                        controller: _titleCtrl,
                        textCapitalization: TextCapitalization.sentences,
                        decoration: _inputDecoration(
                          hintText: 'Announcement title',
                        ),
                      ),
                      const SizedBox(height: 24),
                      _fieldLabel('Content'),
                      const SizedBox(height: 9),
                      TextField(
                        controller: _contentCtrl,
                        minLines: 8,
                        maxLines: 12,
                        textCapitalization: TextCapitalization.sentences,
                        textAlignVertical: TextAlignVertical.top,
                        decoration: _inputDecoration(
                          hintText: 'Write your post…',
                          contentPadding: const EdgeInsets.fromLTRB(
                            16,
                            16,
                            16,
                            18,
                          ),
                        ),
                      ),
                      const SizedBox(height: 24),
                      _fieldLabel('Photo / Video (optional)'),
                      const SizedBox(height: 10),
                      if (_pickedMedia == null)
                        LayoutBuilder(
                          builder: (context, buttonConstraints) {
                            final stackButtons =
                                buttonConstraints.maxWidth < 380;
                            final photoButton = _mediaButton(
                              icon: Icons.image_outlined,
                              label: 'Add Photo',
                              onPressed: () => _pickMedia(isVideo: false),
                            );
                            final videoButton = _mediaButton(
                              icon: Icons.videocam_outlined,
                              label: 'Add Video',
                              onPressed: () => _pickMedia(isVideo: true),
                            );

                            if (stackButtons) {
                              return Column(
                                children: [
                                  photoButton,
                                  const SizedBox(height: 10),
                                  videoButton,
                                ],
                              );
                            }

                            return Row(
                              children: [
                                Expanded(child: photoButton),
                                const SizedBox(width: 12),
                                Expanded(child: videoButton),
                              ],
                            );
                          },
                        )
                      else
                        Container(
                          padding: const EdgeInsets.all(12),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(color: const Color(0xFFE4E4E7)),
                          ),
                          child: Column(
                            children: [
                              if (!_isVideo)
                                ClipRRect(
                                  borderRadius: BorderRadius.circular(11),
                                  child: Image.memory(
                                    base64Decode(_mediaBase64!.split(',').last),
                                    height: compact ? 190 : 280,
                                    width: double.infinity,
                                    fit: BoxFit.cover,
                                  ),
                                )
                              else
                                Container(
                                  height: compact ? 170 : 240,
                                  width: double.infinity,
                                  decoration: BoxDecoration(
                                    color: const Color(0xFFF1F5F9),
                                    borderRadius: BorderRadius.circular(11),
                                  ),
                                  child: const Center(
                                    child: Icon(
                                      Icons.videocam_outlined,
                                      color: SuperAdminTheme.maroonPrimary,
                                      size: 48,
                                    ),
                                  ),
                                ),
                              const SizedBox(height: 8),
                              Row(
                                children: [
                                  Container(
                                    width: 34,
                                    height: 34,
                                    decoration: BoxDecoration(
                                      color: const Color(0xFFF1F5F9),
                                      borderRadius: BorderRadius.circular(10),
                                    ),
                                    child: Icon(
                                      _isVideo
                                          ? Icons.videocam_outlined
                                          : Icons.image_outlined,
                                      color: SuperAdminTheme.maroonPrimary,
                                      size: 18,
                                    ),
                                  ),
                                  const SizedBox(width: 10),
                                  Expanded(
                                    child: Text(
                                      _pickedMedia!.name,
                                      style: const TextStyle(
                                        color: SuperAdminTheme.textPrimary,
                                        fontSize: 13,
                                        fontWeight: FontWeight.w600,
                                      ),
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                    ),
                                  ),
                                  IconButton(
                                    tooltip: 'Remove attachment',
                                    icon: const Icon(
                                      Icons.close_rounded,
                                      color: SuperAdminTheme.maroonPrimary,
                                    ),
                                    onPressed: _clearMedia,
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      const SizedBox(height: 30),
                      SizedBox(
                        width: double.infinity,
                        height: 54,
                        child: FilledButton.icon(
                          onPressed: _posting ? null : _submit,
                          style: FilledButton.styleFrom(
                            backgroundColor: SuperAdminTheme.maroonPrimary,
                            foregroundColor: Colors.white,
                            disabledBackgroundColor:
                                SuperAdminTheme.maroonPrimary.withValues(
                              alpha: 0.55,
                            ),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          icon: _posting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2,
                                  ),
                                )
                              : Container(
                                  width: 27,
                                  height: 27,
                                  decoration: const BoxDecoration(
                                    color: Colors.white,
                                    shape: BoxShape.circle,
                                  ),
                                  child: const Icon(
                                    Icons.send_outlined,
                                    color: SuperAdminTheme.maroonPrimary,
                                    size: 15,
                                  ),
                                ),
                          label: Text(
                            _posting ? 'Publishing…' : 'Publish Post',
                            style: const TextStyle(
                              fontSize: 15,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _fieldLabel(String label) {
    return Text(
      label,
      style: const TextStyle(
        color: SuperAdminTheme.textPrimary,
        fontSize: 13,
        fontWeight: FontWeight.w700,
      ),
    );
  }

  InputDecoration _inputDecoration({
    required String hintText,
    IconData? prefixIcon,
    EdgeInsetsGeometry? contentPadding,
  }) {
    const radius = BorderRadius.all(Radius.circular(13));

    return InputDecoration(
      hintText: hintText,
      hintStyle: const TextStyle(
        color: SuperAdminTheme.textMuted,
        fontSize: 14,
        fontWeight: FontWeight.w400,
      ),
      prefixIcon: prefixIcon == null
          ? null
          : Icon(prefixIcon, color: SuperAdminTheme.maroonPrimary, size: 20),
      filled: true,
      fillColor: Colors.white,
      contentPadding: contentPadding ??
          const EdgeInsets.symmetric(horizontal: 16, vertical: 15),
      enabledBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: Color(0xFFE4E4E7)),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(
          color: SuperAdminTheme.maroonPrimary,
          width: 1.4,
        ),
      ),
      errorBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: Color(0xFFE4E4E7)),
      ),
      focusedErrorBorder: OutlineInputBorder(
        borderRadius: radius,
        borderSide: const BorderSide(color: SuperAdminTheme.maroonPrimary),
      ),
    );
  }

  Widget _mediaButton({
    required IconData icon,
    required String label,
    required VoidCallback onPressed,
  }) {
    return SizedBox(
      width: double.infinity,
      height: 52,
      child: OutlinedButton.icon(
        onPressed: onPressed,
        style: OutlinedButton.styleFrom(
          foregroundColor: SuperAdminTheme.maroonPrimary,
          side: const BorderSide(color: Color(0xFFD9DDE3)),
          shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(13),
          ),
          textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w700),
        ),
        icon: Icon(icon, color: SuperAdminTheme.maroonPrimary, size: 19),
        label: Text(label),
      ),
    );
  }
}
