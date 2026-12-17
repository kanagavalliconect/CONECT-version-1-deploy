import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:file_picker/file_picker.dart';
import 'package:image_picker/image_picker.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/cached_image.dart';
import '../../data/homework_models.dart';
import '../../data/homework_repository.dart';

class HomeworkDetailPage extends StatefulWidget {
  final String homeworkId;
  final String? collegeId;
  final bool canGrade;
  final bool canSubmit;
  const HomeworkDetailPage({
    super.key,
    required this.homeworkId,
    this.collegeId,
    this.canGrade = false,
    this.canSubmit = false,
  });

  @override
  State<HomeworkDetailPage> createState() => _HomeworkDetailPageState();
}

class _HomeworkDetailPageState extends State<HomeworkDetailPage> {
  Homework? _hw;
  List<HomeworkSubmission> _subs = [];
  bool _loading = true;
  bool _busy = false;

  bool get _isTeacher => widget.canGrade;
  bool get _isStudent => widget.canSubmit;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() => _loading = true);
    try {
      final hw = await homeworkRepositoryProvider
          .getOne(widget.homeworkId, overrideCollegeId: widget.collegeId);
      List<HomeworkSubmission> subs = [];
      if (_isTeacher || !_isStudent) {
        subs = await homeworkRepositoryProvider
            .listSubmissions(widget.homeworkId,
                overrideCollegeId: widget.collegeId);
      } else {
        subs = await homeworkRepositoryProvider
            .mySubmissions(widget.homeworkId,
                overrideCollegeId: widget.collegeId);
      }
      if (mounted) {
        setState(() {
          _hw = hw;
          _subs = subs;
          _loading = false;
        });
      }
    } catch (e) {
      if (mounted) {
        setState(() => _loading = false);
        _snack('Error: $e');
      }
    }
  }

  Future<void> _run(Future<void> Function() action) async {
    setState(() => _busy = true);
    try {
      await action();
      await _load();
    } catch (e) {
      if (mounted) _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  static const _allowedExts = [
    'pdf', 'png', 'jpg', 'jpeg', 'gif', 'webp',
    'doc', 'docx', 'xls', 'xlsx', 'ppt', 'pptx', 'txt',
  ];
  static const _maxFileBytes = 10 * 1024 * 1024;

  Future<void> _openSubmit() async {
    final contentCtrl = TextEditingController();
    final files = <_PickedFile>[];
    double? progress;
    bool uploading = false;

    Future<void> addImages(void Function() setLocal) async {
      final imgs = await ImagePicker().pickMultiImage(
          maxWidth: 1600, maxHeight: 1600, imageQuality: 80);
      if (imgs.isEmpty) return;
      for (final img in imgs) {
        final bytes = await img.readAsBytes();
        if (bytes.length > _maxFileBytes) {
          _snack('${img.name} exceeds 10 MB');
          continue;
        }
        files.add(_PickedFile(img.name, bytes));
      }
      setLocal();
    }

    Future<void> addDocs(void Function() setLocal) async {
      final res = await FilePicker.pickFiles(
        allowMultiple: true,
        withData: true,
        type: FileType.any,
        allowedExtensions: _allowedExts,
      );
      if (res == null) return;
      for (final f in res.files) {
        final ext = f.extension?.toLowerCase() ?? '';
        if (!_allowedExts.contains(ext)) {
          _snack('${f.name}: file type not allowed');
          continue;
        }
        if (f.size > _maxFileBytes) {
          _snack('${f.name} exceeds 10 MB');
          continue;
        }
        final bytes = f.bytes;
        if (bytes == null) continue;
        files.add(_PickedFile(f.name, bytes));
      }
      setLocal();
    }

    final ok = await showModalBottomSheet<bool>(
      context: context,
      isScrollControlled: true,
      backgroundColor: AppColors.surfaceAlt,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(22)),
      ),
      builder: (ctx) {
        return StatefulBuilder(
          builder: (ctx, setLocal) {
            return Padding(
              padding: EdgeInsets.only(
                  bottom: MediaQuery.of(ctx).viewInsets.bottom),
              child: SingleChildScrollView(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(20, 14, 20, 24),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Center(
                        child: Container(
                          width: 44,
                          height: 5,
                          decoration: BoxDecoration(
                            color: AppColors.border,
                            borderRadius: BorderRadius.circular(3),
                          ),
                        ),
                      ),
                      const SizedBox(height: 16),
                      const Text('Submit Homework',
                          style: TextStyle(
                              fontSize: 17,
                              fontWeight: FontWeight.w900,
                              color: AppColors.textPrimary)),
                      const SizedBox(height: 4),
                      Text('Due ${_fmt(_hw?.dueDate ?? '')}',
                          style: const TextStyle(
                              fontSize: 12.5,
                              fontWeight: FontWeight.w600,
                              color: AppColors.textMuted)),
                      const SizedBox(height: 14),
                      TextField(
                        controller: contentCtrl,
                        maxLines: 4,
                        decoration: InputDecoration(
                          hintText: 'Type your answer (optional if attaching)',
                          filled: true,
                          fillColor: AppColors.surface,
                          border: OutlineInputBorder(
                            borderRadius: BorderRadius.circular(12),
                            borderSide: BorderSide(color: AppColors.border),
                          ),
                        ),
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: uploading
                                  ? null
                                  : () => addImages(() => setLocal(() {})),
                              icon: const Icon(Icons.image_rounded, size: 18),
                              label: const Text('Image'),
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: OutlinedButton.icon(
                              onPressed: uploading
                                  ? null
                                  : () => addDocs(() => setLocal(() {})),
                              icon: const Icon(Icons.insert_drive_file_rounded,
                                  size: 18),
                              label: const Text('Document'),
                            ),
                          ),
                        ],
                      ),
                      if (files.isNotEmpty) ...[
                        const SizedBox(height: 12),
                        ...files.asMap().entries.map((e) {
                          final i = e.key;
                          final f = e.value;
                          return Container(
                            margin: const EdgeInsets.only(bottom: 6),
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 8),
                            decoration: BoxDecoration(
                              color: AppColors.surface,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(color: AppColors.border),
                            ),
                            child: Row(
                              children: [
                                const Icon(Icons.attach_file_rounded,
                                    size: 16, color: AppColors.accent),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: Text(f.name,
                                      maxLines: 1,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                          fontSize: 12.5,
                                          fontWeight: FontWeight.w600,
                                          color: AppColors.textPrimary)),
                                ),
                                Text(_size(f.bytes.length),
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: AppColors.textMuted)),
                                if (!uploading)
                                  IconButton(
                                    icon: const Icon(Icons.close_rounded,
                                        size: 18),
                                    color: AppColors.danger,
                                    onPressed: () =>
                                        setLocal(() => files.removeAt(i)),
                                  ),
                              ],
                            ),
                          );
                        }),
                      ],
                      if (uploading && progress != null) ...[
                        const SizedBox(height: 12),
                        ClipRRect(
                          borderRadius: BorderRadius.circular(6),
                          child: LinearProgressIndicator(
                            value: progress,
                            minHeight: 6,
                            backgroundColor: AppColors.border,
                            color: AppColors.primary,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text('Uploading ${(progress! * 100).round()}%',
                            style: const TextStyle(
                                fontSize: 11.5,
                                color: AppColors.textMuted)),
                      ],
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: uploading
                                  ? null
                                  : () => Navigator.pop(ctx, false),
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: const Text('Cancel'),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: FilledButton(
                              onPressed: uploading
                                  ? null
                                  : () async {
                                      if (contentCtrl.text.trim().isEmpty &&
                                          files.isEmpty) {
                                        _snack(
                                            'Add an answer or attach a file');
                                        return;
                                      }
                                      setLocal(() {
                                        uploading = true;
                                        progress = 0;
                                      });
                                      try {
                                        await homeworkRepositoryProvider.submit(
                                          widget.homeworkId,
                                          content: contentCtrl.text.trim().isEmpty
                                              ? null
                                              : contentCtrl.text.trim(),
                                          files: files
                                              .map((f) => f.bytes)
                                              .toList(),
                                          overrideCollegeId: widget.collegeId,
                                          onSendProgress: (s, t) {
                                            if (ctx.mounted) {
                                              setLocal(() => progress =
                                                  t > 0 ? s / t : 0);
                                            }
                                          },
                                        );
                                        if (ctx.mounted) {
                                          Navigator.pop(ctx, true);
                                        }
                                      } catch (e) {
                                        if (ctx.mounted) {
                                          setLocal(() => uploading = false);
                                        }
                                        _snack('Upload failed: $e');
                                      }
                                    },
                              style: FilledButton.styleFrom(
                                backgroundColor: AppColors.primary,
                                foregroundColor: AppColors.textOnPrimary,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 14),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(12)),
                              ),
                              child: uploading
                                  ? const SizedBox(
                                      width: 20,
                                      height: 20,
                                      child: CircularProgressIndicator(
                                          strokeWidth: 2.2,
                                          color: Colors.white))
                                  : const Text('Submit',
                                      style: TextStyle(
                                          fontWeight: FontWeight.w800)),
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
            );
          },
        );
      },
    );
    if (ok == true) {
      await _load();
      _snack('Submitted successfully');
    }
  }

  String _size(int bytes) {
    if (bytes < 1024) return '$bytes B';
    if (bytes < 1024 * 1024) return '${(bytes / 1024).round()} KB';
    return '${(bytes / (1024 * 1024)).toStringAsFixed(1)} MB';
  }

  Future<void> _grade(HomeworkSubmission s) async {
    final gradeCtrl = TextEditingController(text: s.grade ?? '');
    final fbCtrl = TextEditingController(text: s.feedback ?? '');
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: AppColors.surface,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Grade submission',
            style: TextStyle(
                fontSize: 15,
                fontWeight: FontWeight.w800,
                color: AppColors.textPrimary)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            TextField(
              controller: gradeCtrl,
              decoration: InputDecoration(
                labelText: 'Grade (e.g. A / B / Pass)',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppColors.border)),
              ),
            ),
            const SizedBox(height: 10),
            TextField(
              controller: fbCtrl,
              maxLines: 2,
              decoration: InputDecoration(
                labelText: 'Feedback',
                border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(10),
                    borderSide: BorderSide(color: AppColors.border)),
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                foregroundColor: AppColors.textOnPrimary),
            child: const Text('Save'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    await _run(() => homeworkRepositoryProvider.grade(
          widget.homeworkId,
          s.id,
          grade: gradeCtrl.text.trim().isEmpty ? null : gradeCtrl.text.trim(),
          feedback: fbCtrl.text.trim().isEmpty ? null : fbCtrl.text.trim(),
          overrideCollegeId: widget.collegeId,
        ));
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        title: const Text('Homework',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      bottomNavigationBar: (_loading || _hw == null) ? null : _bottomBar(_hw!),
      body: SafeArea(
        child: _loading
            ? const Center(
                child: CircularProgressIndicator(color: AppColors.primary))
            : _hw == null
                ? const Center(
                    child: Text('Homework not found',
                        style: TextStyle(color: AppColors.textMuted)))
                : _body(_hw!),
      ),
    );
  }

  Widget _bottomBar(Homework h) {
    final actions = <Widget>[];
    if (_isStudent && h.isOpen) {
      actions.add(_btn('Submit', Icons.upload_rounded, _openSubmit,
          AppColors.primary));
    }
    if (_isTeacher) {
      if (h.status == 'DRAFT') {
        actions.add(_btn('Publish', Icons.publish_rounded,
            () => _run(() => homeworkRepositoryProvider
                .publish(h.id, overrideCollegeId: widget.collegeId)),
            AppColors.success));
      }
      if (h.status == 'PUBLISHED') {
        actions.add(_btn('Close', Icons.lock_rounded,
            () => _run(() => homeworkRepositoryProvider
                .close(h.id, overrideCollegeId: widget.collegeId)),
            AppColors.danger));
      }
    }
    if (actions.isEmpty) return const SizedBox.shrink();
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: Border(top: BorderSide(color: AppColors.border)),
      ),
      child: SafeArea(top: false, child: Row(children: actions)),
    );
  }

  Widget _btn(String label, IconData icon, VoidCallback onTap, Color color) =>
      Expanded(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4),
          child: FilledButton.icon(
            onPressed: _busy ? null : onTap,
            style: FilledButton.styleFrom(
              backgroundColor: color,
              foregroundColor: AppColors.textOnPrimary,
              padding: const EdgeInsets.symmetric(vertical: 14),
              shape: RoundedRectangleBorder(
                  borderRadius: BorderRadius.circular(12)),
            ),
            icon: Icon(icon, size: 18),
            label: Text(label,
                style:
                    const TextStyle(fontWeight: FontWeight.w800, fontSize: 13)),
          ),
        ),
      );

  Widget _body(Homework h) {
    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
        16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.primary,
              borderRadius: BorderRadius.circular(16),
              boxShadow: [
                BoxShadow(
                    color: AppColors.primary.withOpacity(0.25),
                    blurRadius: 16,
                    offset: const Offset(0, 6))
              ],
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 10, vertical: 4),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.18),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(h.status,
                          style: const TextStyle(
                              fontSize: 11.5,
                              fontWeight: FontWeight.w800,
                              color: Colors.white)),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Text(h.title,
                    style: const TextStyle(
                        fontSize: 19,
                        fontWeight: FontWeight.w900,
                        color: Colors.white)),
                const SizedBox(height: 14),
                if ((h.subjectName ?? '').isNotEmpty)
                  _heroRow(Icons.menu_book_rounded, h.subjectName!),
                _heroRow(Icons.event_rounded, 'Due ${_fmt(h.dueDate)}'),
                if (h.closeAt != null)
                  _heroRow(Icons.lock_clock_rounded,
                      'Closes ${_fmt(h.closeAt!)}'),
              ],
            ),
          ),
          const SizedBox(height: 16),
          _card('Description', [
            Text(h.description,
                style: const TextStyle(
                    fontSize: 14, height: 1.4, color: AppColors.textPrimary)),
          ]),
          if ((h.instructions ?? '').isNotEmpty) ...[
            const SizedBox(height: 12),
            _card('Instructions', [
              Text(h.instructions!,
                  style: const TextStyle(
                      fontSize: 14, height: 1.4, color: AppColors.textPrimary)),
            ]),
          ],
          if (h.attachmentUrls.isNotEmpty) ...[
            const SizedBox(height: 12),
            _card('Reference files', [
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: h.attachmentUrls
                    .map((u) => ClipRRect(
                          borderRadius: BorderRadius.circular(10),
                          child: CachedImage(
                              u.startsWith('http')
                                  ? u
                                  : '${DioClient.origin}$u',
                              width: 92,
                              height: 92,
                              fit: BoxFit.cover,
                              errorBuilder: (_, __, ___) => Container(
                                  width: 92,
                                  height: 92,
                                  color: AppColors.surfaceAlt,
                                  child: const Icon(
                                      Icons.insert_drive_file_rounded,
                                      color: AppColors.textMuted))),
                        ))
                    .toList(),
              ),
            ]),
          ],
          const SizedBox(height: 12),
          _card(_isStudent ? 'My submissions' : 'Submissions', _subsChildren(h)),
        ],
      ),
    );
  }

  List<Widget> _subsChildren(Homework h) {
    final graded = _subs.where((s) => s.isGraded).length;
    final children = <Widget>[];
    if (!_isStudent && _subs.isNotEmpty) {
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Row(
          children: [
            _chip('${_subs.length} submitted', AppColors.accent),
            const SizedBox(width: 8),
            _chip('$graded graded', AppColors.success),
            const SizedBox(width: 8),
            _chip('${_subs.length - graded} pending', AppColors.warning),
          ],
        ),
      ));
    }
    if (_subs.isEmpty) {
      children.add(const Text('No submissions yet.',
          style: TextStyle(fontSize: 13, color: AppColors.textMuted)));
      return children;
    }
    for (final s in _subs) {
      children.add(Padding(
        padding: const EdgeInsets.only(bottom: 12),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (!_isStudent && (s.studentName ?? '').isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(bottom: 4),
                child: Text(s.studentName!,
                    style: const TextStyle(
                        fontSize: 14.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
              ),
            Row(
              children: [
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                  decoration: BoxDecoration(
                    color: _subColor(s.status).withOpacity(0.14),
                    borderRadius: BorderRadius.circular(6),
                  ),
                  child: Text(s.status,
                      style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _subColor(s.status))),
                ),
                const Spacer(),
                Text('Attempt ${s.attempt}',
                    style: const TextStyle(
                        fontSize: 11.5, color: AppColors.textMuted)),
              ],
            ),
            const SizedBox(height: 6),
            if ((s.content ?? '').isNotEmpty)
              Text(s.content!,
                  style: const TextStyle(
                      fontSize: 13.5, color: AppColors.textPrimary)),
            if (s.attachmentUrls.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: s.attachmentUrls
                      .map((u) => ClipRRect(
                            borderRadius: BorderRadius.circular(8),
                            child: CachedImage(
                                u.startsWith('http')
                                    ? u
                                    : '${DioClient.origin}$u',
                                width: 64,
                                height: 64,
                                fit: BoxFit.cover,
                                errorBuilder: (_, __, ___) => Container(
                                    width: 64,
                                    height: 64,
                                    color: AppColors.surfaceAlt,
                                    child: const Icon(
                                        Icons.broken_image_rounded,
                                        color: AppColors.textMuted))),
                          ))
                      .toList(),
                ),
              ),
            if (s.grade != null && s.grade!.isNotEmpty)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Text('Grade: ${s.grade}',
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w800,
                        color: AppColors.primary)),
              ),
            if ((s.feedback ?? '').isNotEmpty)
              Text(s.feedback!,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.textMuted)),
            if (_isTeacher)
              Align(
                alignment: Alignment.centerRight,
                child: TextButton.icon(
                  onPressed: () => _grade(s),
                  icon: const Icon(Icons.edit_rounded, size: 16),
                  label: Text(s.isGraded ? 'Edit grade' : 'Grade'),
                ),
              ),
          ],
        ),
      ));
    }
    return children;
  }

  Widget _chip(String label, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
        decoration: BoxDecoration(
          color: color.withOpacity(0.14),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Text(label,
            style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w800,
                color: color)),
      );

  Widget _heroRow(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(top: 6),
        child: Row(
          children: [
            Icon(icon, size: 16, color: Colors.white.withOpacity(0.9)),
            const SizedBox(width: 8),
            Expanded(
              child: Text(text,
                  style: TextStyle(
                      fontSize: 13.5,
                      fontWeight: FontWeight.w600,
                      color: Colors.white.withOpacity(0.95))),
            ),
          ],
        ),
      );

  Widget _card(String title, List<Widget> children) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title.toUpperCase(),
              style: const TextStyle(
                  fontSize: 11,
                  fontWeight: FontWeight.w800,
                  color: AppColors.textMuted,
                  letterSpacing: 0.6)),
          const SizedBox(height: 10),
          ...children,
        ],
      ),
    );
  }

  Color _subColor(String s) {
    switch (s) {
      case 'GRADED':
        return AppColors.success;
      case 'LATE':
        return AppColors.warning;
      case 'RETURNED':
        return AppColors.danger;
      default:
        return AppColors.accent;
    }
  }

  String _fmt(String iso) {
    final d = DateTime.tryParse(iso);
    if (d == null) return iso;
    const m = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun', 'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    final hh = d.hour.toString().padLeft(2, '0');
    final mm = d.minute.toString().padLeft(2, '0');
    return '${d.day} ${m[d.month - 1]} ${d.year} · $hh:$mm';
  }
}
class _PickedFile {
  final String name;
  final Uint8List bytes;
  _PickedFile(this.name, this.bytes);
}
