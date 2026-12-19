import 'dart:io';
import 'dart:convert'; // ✅ ADD THIS LINE
import 'dart:typed_data';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:file_picker/file_picker.dart';
import 'package:video_player/video_player.dart';
import '../../data/video_upload_service.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../profile/presentation/providers/profile_provider.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../providers/feeds_provider.dart';

class CreatePostPage extends ConsumerStatefulWidget {
  const CreatePostPage({super.key});

  @override
  ConsumerState<CreatePostPage> createState() => _CreatePostPageState();
}

class _CreatePostPageState extends ConsumerState<CreatePostPage> {
  final _contentCtrl = TextEditingController();
  final _tagsCtrl = TextEditingController();
  final _locationCtrl = TextEditingController();
  final ValueNotifier<double> _schoolUploadProgress = ValueNotifier<double>(0);

  String _category = 'ALL';
  bool _isLoading = false;
  double _uploadProgress = 0;

  // Media State
  PlatformFile? _mediaFile;
  Uint8List? _mediaBytes;
  bool _isVideo = false;
  VideoPlayerController? _videoController;

  static const _categories = [
    'ALL',
    'ACHIEVEMENTS',
    'EVENTS',
    'SPORTS',
    'ACADEMIC'
  ];

  @override
  void dispose() {
    _contentCtrl.dispose();
    _tagsCtrl.dispose();
    _locationCtrl.dispose();
    _schoolUploadProgress.dispose();
    _videoController?.dispose();
    super.dispose();
  }

  Future<void> _pickMedia() async {
    try {
      final result = await FilePicker.pickFiles(
        type: FileType.custom,
        allowedExtensions: [
          'jpg',
          'jpeg',
          'png',
          'mp4',
          'mov',
          'webm',
          'avi',
        ],
        withData: kIsWeb,
      );

      if (result == null || result.files.isEmpty) return;

      final file = result.files.single;
      final isVid =
          ['mp4', 'mov', 'webm', 'avi'].contains(file.extension?.toLowerCase());

      await _videoController?.dispose();
      _videoController = null;

      if (isVid) {
        setState(() {
          _mediaFile = file;
          _mediaBytes = null;
          _isVideo = true;
        });

        // Show the selected clip immediately. Preview initialization can take
        // time for large videos, so it should not block the composer.
        if (!kIsWeb && file.path != null) {
          final controller = VideoPlayerController.file(File(file.path!));
          _videoController = controller;
          _initializeVideoPreview(controller);
        }
      } else {
        final bytes = file.bytes ?? await File(file.path!).readAsBytes();
        if (mounted) {
          setState(() {
            _mediaFile = file;
            _mediaBytes = bytes;
            _isVideo = false;
          });
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to pick media: $e')),
        );
      }
    }
  }

  Future<void> _initializeVideoPreview(
    VideoPlayerController controller,
  ) async {
    try {
      await controller.initialize();
      await controller.setLooping(true);
      if (mounted && identical(_videoController, controller)) setState(() {});
    } catch (_) {
      if (identical(_videoController, controller)) {
        _videoController = null;
        if (mounted) setState(() {});
      }
      await controller.dispose();
    }
  }

  void _removeMedia() {
    setState(() {
      _mediaFile = null;
      _mediaBytes = null;
      _isVideo = false;
      _videoController?.dispose();
      _videoController = null;
    });
  }

  Future<void> _submit() async {
    if (_contentCtrl.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: const Text('Please write something first')),
      );
      return;
    }

    setState(() => _isLoading = true);

    try {
      String? mediaUrl;

      if (_mediaFile != null) {
        if (_isVideo) {
          mediaUrl = await VideoUploadService.uploadVideo(
            file: _mediaFile!,
            schoolOnly: _isSchoolCampusUser,
            onProgress: (p) {
              if (!mounted) return;
              if (_isSchoolCampusUser) {
                _schoolUploadProgress.value = p;
              } else {
                setState(() => _uploadProgress = p);
              }
            },
          );
        } else {
          // Image → base64 (unchanged)
          final bytes =
              _mediaFile!.bytes ?? await File(_mediaFile!.path!).readAsBytes();
          final base64String = base64Encode(bytes);
          mediaUrl = 'data:image/jpeg;base64,$base64String';
        }
      }

      final success = await ref.read(feedsProvider.notifier).createPost(
            content: _contentCtrl.text.trim(),
            title: _locationCtrl.text.trim(),
            category: _category,
            hashtags: _tagsCtrl.text.trim(),
            mediaUrl: mediaUrl,
          );

      if (mounted) {
        if (success) {
          final user = ref.read(authProvider).user;
          if (user != null && user.id.isNotEmpty) {
            final isCollege = user.institutionType.toUpperCase() == 'COLLEGE' ||
                    user.role.toUpperCase().startsWith('COLLEGE_');
            final ownerId =
                user.id.startsWith('SCHOOL:') || user.id.startsWith('COLLEGE:')
                ? user.id
                : '${isCollege ? 'COLLEGE' : 'SCHOOL'}:${user.id}';
            ref.invalidate(profilePostsNotifierProvider(ownerId));
          }
          context.pop();
        } else {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: const Text('Failed to create post')),
          );
        }
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: $e'), backgroundColor: AppColors.danger),
        );
      }
    } finally {
      if (mounted) {
        if (_isSchoolCampusUser) _schoolUploadProgress.value = 0;
        setState(() {
          _isLoading = false;
          _uploadProgress = 0;
        });
    }
  }
  }

  bool get _isSchoolCampusUser {
    final user = ref.read(authProvider).user;
    final role = user?.role.toUpperCase() ?? '';
    return user != null &&
        role != 'SUPER_ADMIN' &&
        !role.startsWith('COLLEGE_') &&
        user.institutionType.toUpperCase() != 'COLLEGE';
  }

  @override
  Widget build(BuildContext context) {
    // If the keyboard is open, we don't want to show the bottom sheet padding
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Scaffold(
      backgroundColor: Theme.of(context).colorScheme.surface,
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        foregroundColor: Colors.white,
        surfaceTintColor: Theme.of(context).colorScheme.primary,
        elevation: 0,
        leading: Builder(
          builder: (drawerContext) => IconButton(
            tooltip: 'Open navigation menu',
            icon: const Icon(Icons.menu_rounded, color: Colors.white),
            onPressed: () => Scaffold.of(drawerContext).openDrawer(),
          ),
        ),
        title: const Text(
          'Create Post',
          style: const TextStyle(
              color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18),
        ),
        actions: [
          IconButton(
            tooltip: 'Close',
            icon: const Icon(Icons.close, color: Colors.white),
            onPressed: () => context.pop(),
          ),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
            child: FilledButton(
              onPressed: _isLoading ? null : _submit,
              style: FilledButton.styleFrom(
                backgroundColor: Theme.of(context).colorScheme.primary,
                foregroundColor: Colors.white,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(20)),
                padding: const EdgeInsets.symmetric(horizontal: 20),
              ),
              child: _isLoading
                  ? ValueListenableBuilder<double>(
                      valueListenable: _schoolUploadProgress,
                      builder: (context, schoolProgress, _) {
                        final progress = _isSchoolCampusUser
                            ? schoolProgress
                            : _uploadProgress;
                        return SizedBox(
                      width: _isVideo ? 42 : 18,
                          child: _isVideo && progress > 0
                          ? Center(
                              child: Text(
                                    '${(progress * 100).round()}%',
                                style: const TextStyle(
                                  color: Colors.white,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w700,
                                ),
                              ),
                            )
                          : const Center(
                                  child: SizedBox(
                                width: 18,
                                height: 18,
                                    child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              ),
                            ),
                        );
                      },
                    )
                  : const Text('Publish',
                      style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
          ),
        ],
      ),
      body: Padding(
        padding: EdgeInsets.only(bottom: bottomInset),
        child: Column(
          children: [
            // ─── SCROLLABLE UPPER SECTION ───
            Expanded(
              child: SingleChildScrollView(
                padding: const EdgeInsets.all(20),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    // Author Header
                    Row(
                      children: [
                        CircleAvatar(
                          radius: 20,
                          backgroundColor: Theme.of(context)
                              .colorScheme
                              .primary
                              .withOpacity(0.12),
                          child: const Icon(Icons.person,
                              color: Colors.white, size: 20),
                        ),
                        const SizedBox(width: 12),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('Posting to Campus',
                                style: TextStyle(
                                    fontWeight: FontWeight.w700,
                                    color: Theme.of(context)
                                        .colorScheme
                                        .onSurface)),
                            Text('Public Feed',
                                style: TextStyle(
                                    fontSize: 11, color: AppColors.textMuted)),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 20),

                    // Text Area (Expands to fill height)
                    TextField(
                      controller: _contentCtrl,
                      maxLines: null,
                      keyboardType: TextInputType.multiline,
                      style: TextStyle(
                          fontSize: 18,
                          height: 1.5,
                          color: Theme.of(context).colorScheme.onSurface),
                      decoration: InputDecoration(
                        hintText: 'What\'s happening on campus?',
                        hintStyle:
                            TextStyle(fontSize: 18, color: AppColors.textMuted),
                        border: InputBorder.none,
                        filled: false,
                        contentPadding: EdgeInsets.zero,
                      ),
                    ),

                    // Media Preview
                    if (_mediaFile != null) ...[
                      const SizedBox(height: 16),
                      AspectRatio(
                        aspectRatio: 16 / 9,
                        child: Container(
                          decoration: BoxDecoration(
                            color: Theme.of(context)
                                .colorScheme
                                .surfaceContainerHighest,
                            borderRadius: BorderRadius.circular(16),
                            border: Border.all(
                                color: Theme.of(context)
                                    .colorScheme
                                    .outlineVariant),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: Stack(
                            fit: StackFit.expand,
                            children: [
                              // ✅ FIX: Route Video vs Image correctly
                              if (_isVideo)
                                _videoController != null &&
                                        _videoController!.value.isInitialized
                                    ? ClipRect(
                                        child: FittedBox(
                                          fit: BoxFit.cover,
                                          child: SizedBox(
                                            width: _videoController!
                                                .value.size.width,
                                            height: _videoController!
                                                .value.size.height,
                                            child:
                                                VideoPlayer(_videoController!),
                                          ),
                                        ),
                                      )
                                    : Center(
                                        child: Column(
                                          mainAxisSize: MainAxisSize.min,
                                          children: [
                                            Icon(Icons.movie_outlined,
                                                size: 42,
                                                color: AppColors.textMuted),
                                            const SizedBox(height: 8),
                                            Text('Video selected',
                                                style: TextStyle(
                                                    color:
                                                        AppColors.textMuted)),
                                          ],
                                        ),
                                      )
                              else if (_mediaBytes != null)
                                Image.memory(_mediaBytes!, fit: BoxFit.cover)
                              else
                                const Center(
                                    child: const CircularProgressIndicator()),

                              // Play/Pause button for video
                              if (_isVideo &&
                                  _videoController != null &&
                                  _videoController!.value.isInitialized)
                                Center(
                                  child: IconButton(
                                    iconSize: 50,
                                    onPressed: () {
                                      setState(() {
                                        _videoController!.value.isPlaying
                                            ? _videoController!.pause()
                                            : _videoController!.play();
                                      });
                                    },
                                    icon: Icon(
                                      _videoController!.value.isPlaying
                                          ? Icons.pause_circle_filled
                                          : Icons.play_circle_filled,
                                      color: Colors.white.withOpacity(0.8),
                                    ),
                                  ),
                                ),

                              // Remove Media Button
                              Positioned(
                                top: 8,
                                right: 8,
                                child: IconButton(
                                  onPressed: _removeMedia,
                                  style: IconButton.styleFrom(
                                      backgroundColor: Colors.white54),
                                  icon: const Icon(Icons.close,
                                      color: Colors.white, size: 18),
                                ),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ],

                    // Media Preview

                    const SizedBox(height: 20),

                    // Metadata (Hashtags & Location)
                    TextField(
                      controller: _tagsCtrl,
                      style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.primary,
                          fontWeight: FontWeight.w600),
                      decoration: const InputDecoration(
                        prefixIcon: const Icon(Icons.tag, size: 20),
                        hintText: 'Add hashtags',
                        filled: false,
                        border: InputBorder.none,
                      ),
                    ),
                    TextField(
                      controller: _locationCtrl,
                      style: TextStyle(
                          fontSize: 14,
                          color: Theme.of(context).colorScheme.onSurface),
                      decoration: const InputDecoration(
                        prefixIcon:
                            const Icon(Icons.location_on_outlined, size: 20),
                        hintText: 'Add location or title',
                        filled: false,
                        border: InputBorder.none,
                      ),
                    ),
                  ],
                ),
              ),
            ),

            // ─── FIXED BOTTOM TOOLBAR ───
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.surface,
                border: Border(
                    top: BorderSide(
                        color: Theme.of(context).colorScheme.outlineVariant)),
              ),
              child: SafeArea(
                top: false,
                child: Row(
                  children: [
                    // Photo/Video Button
                    InkWell(
                      onTap: _pickMedia,
                      borderRadius: BorderRadius.circular(8),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          color: Theme.of(context)
                              .colorScheme
                              .primary
                              .withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Icon(Icons.image_outlined,
                                color: Theme.of(context).colorScheme.primary,
                                size: 20),
                            const SizedBox(width: 6),
                            Text('Photo / Video',
                                style: TextStyle(
                                    color:
                                        Theme.of(context).colorScheme.primary,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 13)),
                          ],
                        ),
                      ),
                    ),
                    const Spacer(),

                    // Category Dropdown (Saves screen space)
                    PopupMenuButton<String>(
                      initialValue: _category,
                      onSelected: (val) => setState(() => _category = val),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(12)),
                      itemBuilder: (context) => _categories.map((c) {
                        return PopupMenuItem(
                          value: c,
                          child: Row(
                            children: [
                              if (_category == c)
                                Icon(Icons.check,
                                    size: 16,
                                    color:
                                        Theme.of(context).colorScheme.primary)
                              else
                                const SizedBox(width: 16),
                              const SizedBox(width: 8),
                              Text(_label(c)),
                            ],
                          ),
                        );
                      }).toList(),
                      child: Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 8),
                        decoration: BoxDecoration(
                          border: Border.all(
                              color:
                                  Theme.of(context).colorScheme.outlineVariant),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: Row(
                          children: [
                            Text(_label(_category),
                                style: const TextStyle(
                                    fontSize: 13, fontWeight: FontWeight.w600)),
                            const SizedBox(width: 4),
                            const Icon(Icons.arrow_drop_down, size: 18),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  static String _label(String c) {
    if (c == 'ALL') return 'All';
    return c
        .split('_')
        .map((w) =>
            w.isEmpty ? '' : w[0].toUpperCase() + w.substring(1).toLowerCase())
        .join(' ');
  }
}
