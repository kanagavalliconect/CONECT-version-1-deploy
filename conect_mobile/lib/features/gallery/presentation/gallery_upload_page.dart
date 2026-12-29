import 'dart:io';
import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:http_parser/http_parser.dart';

import '../../../core/network/dio_client.dart';
import '../../../features/notifications/presentation/widgets/notification_bell.dart';
import '../../../shared/widgets/app_drawer.dart';

class GalleryUploadPage extends StatefulWidget {
  final String role;
  const GalleryUploadPage({super.key, required this.role});

  @override
  State<GalleryUploadPage> createState() => _GalleryUploadPageState();
}

class _GalleryUploadPageState extends State<GalleryUploadPage> {
  static const navy = Color(0xFF0F172A);
  final _dio = DioClient.instance.client;
  final _formKey = GlobalKey<FormState>();
  final _title = TextEditingController();
  final _description = TextEditingController();
  final _caption = TextEditingController();
  final List<PlatformFile> _files = [];
  final List<Uint8List?> _previewBytes = [];
  final _categories = const [
    'School Events',
    'Cultural Celebrations',
    'Sports Activities',
    'Annual Day',
    'Independence Day',
    'Republic Day',
    'Classroom Activities',
    'Student Achievements',
    'Educational Trips',
    'Competitions',
    'Other'
  ];
  String _category = 'School Events';
  String _visibility = 'SCHOOL';
  DateTime _eventDate = DateTime.now();
  bool _publishing = true;
  bool _busy = false;
  double _progress = 0;
  String? _error;
  bool get _admin => widget.role.toUpperCase() == 'ADMIN';

  @override
  void dispose() {
    _title.dispose();
    _description.dispose();
    _caption.dispose();
    super.dispose();
  }

  Future<void> _pickFiles() async {
    try {
      final picked = await FilePicker.pickFiles(
          type: FileType.custom,
          allowedExtensions: const [
            'jpg',
            'jpeg',
            'png',
            'webp',
            'gif',
            'mp4',
            'mov',
            'webm'
          ],
          allowMultiple: true,
          withData: kIsWeb);
      if (picked == null) return;
      final accepted = <PlatformFile>[];
      final previews = <Uint8List?>[];
      for (final file in picked.files) {
        final ext = file.extension?.toLowerCase() ?? '';
        final video = ['mp4', 'mov', 'webm'].contains(ext);
        final allowed =
            video || ['jpg', 'jpeg', 'png', 'webp', 'gif'].contains(ext);
        final sizeOk = file.size <= (video ? 100 : 15) * 1024 * 1024;
        if (!allowed || !sizeOk || (!kIsWeb && file.path == null)) continue;
        accepted.add(file);
        Uint8List? bytes = file.bytes;
        if (!video && bytes == null && file.path != null)
          bytes = await File(file.path!).readAsBytes();
        previews.add(video ? null : bytes);
      }
      if (!mounted) return;
      setState(() {
        _files.addAll(accepted);
        _previewBytes.addAll(previews);
      });
      if (accepted.length != picked.files.length)
        _message(
            'Some files were skipped. Photos must be up to 15 MB and videos up to 100 MB.');
    } catch (error) {
      if (mounted) _message('Could not select files: $error', error: true);
    }
  }

  Future<void> _chooseDate() async {
    final value = await showDatePicker(
        context: context,
        initialDate: _eventDate,
        firstDate: DateTime(1990),
        lastDate: DateTime(2120),
        builder: (context, child) => Theme(
            data: Theme.of(context)
                .copyWith(colorScheme: const ColorScheme.light(primary: navy)),
            child: child!));
    if (value != null) setState(() => _eventDate = value);
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_files.isEmpty) {
      _message('Add at least one photo or video.', error: true);
      return;
    }
    setState(() {
      _busy = true;
      _progress = 0;
      _error = null;
    });
    try {
      final created = await _dio.post('/gallery/albums', data: {
        'title': _title.text.trim(),
        'description': _description.text.trim(),
        'category': _category,
        'eventDate': _eventDate.toIso8601String(),
        'visibility': _visibility,
        if (_admin) 'publish': _publishing,
      });
      final albumId = created.data['id'].toString();
      for (var i = 0; i < _files.length; i++) {
        final file = _files[i];
        final MultipartFile upload;
        final contentType = _contentType(file.extension?.toLowerCase() ?? '');
        if (file.bytes != null) {
          upload = MultipartFile.fromBytes(file.bytes!,
              filename: file.name, contentType: MediaType.parse(contentType));
        } else {
          upload = await MultipartFile.fromFile(file.path!,
              filename: file.name, contentType: MediaType.parse(contentType));
        }
        final form =
            FormData.fromMap({'file': upload, 'caption': _caption.text.trim()});
        await _dio.post('/gallery/albums/$albumId/media', data: form,
            onSendProgress: (sent, total) {
          if (!mounted || total <= 0) return;
          setState(() => _progress = (i + sent / total) / _files.length);
        });
        if (mounted) setState(() => _progress = (i + 1) / _files.length);
      }
      if (!mounted) return;
      _message(_admin
          ? (_publishing
              ? 'Gallery published successfully.'
              : 'Gallery saved for review.')
          : 'Gallery submitted for administrator approval.');
      context.pop(true);
    } on DioException catch (error) {
      final message = DioClient.handleError(error).toString();
      if (mounted) setState(() => _error = message);
    } catch (error) {
      if (mounted) setState(() => _error = error.toString());
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _message(String text, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(text),
          backgroundColor: error ? Colors.red.shade700 : navy));
  String _contentType(String extension) => switch (extension) {
        'jpg' || 'jpeg' => 'image/jpeg',
        'png' => 'image/png',
        'webp' => 'image/webp',
        'gif' => 'image/gif',
        'mp4' => 'video/mp4',
        'mov' => 'video/quicktime',
        'webm' => 'video/webm',
        _ => 'application/octet-stream',
      };

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        drawer: const AppDrawer(),
        appBar: AppBar(
            backgroundColor: navy,
            foregroundColor: Colors.white,
            surfaceTintColor: Colors.transparent,
            title: const Text('Create Gallery',
                style: TextStyle(fontWeight: FontWeight.w800)),
            leading: Builder(
                builder: (ctx) => IconButton(
                    tooltip: 'Open navigation menu',
                    onPressed: () => Scaffold.of(ctx).openDrawer(),
                    icon: const Icon(Icons.menu_rounded, color: Colors.white))),
            actions: const [NotificationBell(
                iconColor: Colors.white, buttonColor: Colors.transparent)]),
        body: Form(
            key: _formKey,
            child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 28),
                children: [
                  _heading(),
                  const SizedBox(height: 14),
                  _card(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Event details',
                            style: TextStyle(
                                fontSize: 17,
                                fontWeight: FontWeight.w800,
                                color: Color(0xFF172033))),
                        const SizedBox(height: 14),
                        TextFormField(
                            controller: _title,
                            maxLength: 120,
                            validator: (v) => v == null || v.trim().isEmpty
                                ? 'Enter an album title'
                                : null,
                            decoration: _input(
                                'Album title', Icons.photo_album_outlined)),
                        const SizedBox(height: 8),
                        DropdownButtonFormField<String>(
                            value: _category,
                            decoration:
                                _input('Category', Icons.category_outlined),
                            items: _categories
                                .map((v) =>
                                    DropdownMenuItem(value: v, child: Text(v)))
                                .toList(),
                            onChanged: _busy
                                ? null
                                : (v) =>
                                    setState(() => _category = v ?? _category)),
                        const SizedBox(height: 12),
                        InkWell(
                            onTap: _busy ? null : _chooseDate,
                            borderRadius: BorderRadius.circular(12),
                            child: InputDecorator(
                                decoration: _input('Event date',
                                    Icons.calendar_month_outlined),
                                child: Text(DateFormat('EEEE, d MMMM yyyy')
                                    .format(_eventDate)))),
                        const SizedBox(height: 12),
                        TextFormField(
                            controller: _description,
                            maxLines: 4,
                            maxLength: 4000,
                            decoration: _input(
                                'Description', Icons.notes_rounded,
                                hint:
                                    'Tell families what made this event memorable')),
                        const SizedBox(height: 4),
                        DropdownButtonFormField<String>(
                            value: _visibility,
                            decoration: _input('Who can view this album?',
                                Icons.visibility_outlined),
                            items: const [
                              DropdownMenuItem(
                                  value: 'SCHOOL',
                                  child: Text('School community')),
                              DropdownMenuItem(
                                  value: 'PARENTS',
                                  child: Text('Parents and staff')),
                              DropdownMenuItem(
                                  value: 'PRIVATE', child: Text('Staff only'))
                            ],
                            onChanged: _busy
                                ? null
                                : (v) => setState(
                                    () => _visibility = v ?? _visibility)),
                        if (_admin)
                          SwitchListTile(
                              contentPadding: EdgeInsets.zero,
                              title: const Text('Publish immediately',
                                  style:
                                      TextStyle(fontWeight: FontWeight.w700)),
                              subtitle: const Text(
                                  'Turn off to keep this album in review.'),
                              value: _publishing,
                              activeColor: navy,
                              onChanged: _busy
                                  ? null
                                  : (v) => setState(() => _publishing = v)),
                      ])),
                  const SizedBox(height: 14),
                  _card(Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Row(children: [
                          const Expanded(
                              child: Text('Photos and videos',
                                  style: TextStyle(
                                      fontSize: 17,
                                      fontWeight: FontWeight.w800,
                                      color: Color(0xFF172033)))),
                          TextButton.icon(
                              onPressed: _busy ? null : _pickFiles,
                              icon: const Icon(Icons.add),
                              label: const Text('Select'))
                        ]),
                        const Text(
                            'Photos up to 15 MB · Videos up to 100 MB · JPG, PNG, WebP, GIF, MP4, MOV or WebM',
                            style: TextStyle(
                                color: Color(0xFF64748B), fontSize: 12)),
                        if (_files.isNotEmpty) ...[
                          const SizedBox(height: 12),
                          LayoutBuilder(builder: (context, box) {
                            final count = box.maxWidth > 560 ? 4 : 3;
                            return GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: _files.length,
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: count,
                                        crossAxisSpacing: 8,
                                        mainAxisSpacing: 8),
                                itemBuilder: (_, i) => _fileTile(i));
                          })
                        ],
                        const SizedBox(height: 12),
                        TextField(
                            controller: _caption,
                            maxLength: 500,
                            decoration: _input('Default caption (optional)',
                                Icons.short_text_rounded)),
                      ])),
                  if (_error != null)
                    Padding(
                        padding: const EdgeInsets.only(top: 12),
                        child: Text(_error!,
                            style: TextStyle(
                                color: Colors.red.shade700,
                                fontWeight: FontWeight.w600))),
                  if (_busy) ...[
                    const SizedBox(height: 14),
                    LinearProgressIndicator(
                        value: _progress == 0 ? null : _progress,
                        color: navy,
                        minHeight: 5,
                        borderRadius: BorderRadius.circular(8)),
                    const SizedBox(height: 5),
                    Text(
                        'Uploading ${(_progress * 100).round()}% · Please keep this screen open',
                        style: const TextStyle(
                            color: Color(0xFF64748B), fontSize: 12))
                  ],
                  const SizedBox(height: 16),
                  FilledButton.icon(
                      onPressed: _busy ? null : _submit,
                      style: FilledButton.styleFrom(
                          backgroundColor: navy,
                          foregroundColor: Colors.white,
                          padding: const EdgeInsets.symmetric(vertical: 15),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(13))),
                      icon: _busy
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                          : const Icon(Icons.cloud_upload_outlined),
                      label: Text(
                          _busy
                              ? 'Uploading gallery…'
                              : widget.role.toUpperCase() == 'TEACHER'
                                  ? 'Submit for approval'
                                  : _publishing
                                      ? 'Publish gallery'
                                      : 'Save for review',
                          style: const TextStyle(fontWeight: FontWeight.w800))),
                ])),
      );

  Widget _heading() => const Text('Share a school memory',
      style: TextStyle(
          color: Color(0xFF172033), fontSize: 23, fontWeight: FontWeight.w900));
  Widget _card(Widget child) => Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5EAF1)),
          boxShadow: [
            BoxShadow(
                color: Colors.black.withOpacity(.025),
                blurRadius: 9,
                offset: const Offset(0, 3))
          ]),
      child: child);
  InputDecoration _input(String label, IconData icon, {String? hint}) =>
      InputDecoration(
          labelText: label,
          hintText: hint,
          prefixIcon: Icon(icon, size: 19),
          filled: true,
          fillColor: const Color(0xFFFAFBFD),
          border: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE1E7EF))),
          enabledBorder: OutlineInputBorder(
              borderRadius: BorderRadius.circular(12),
              borderSide: const BorderSide(color: Color(0xFFE1E7EF))));
  Widget _fileTile(int index) {
    final file = _files[index];
    final isVideo =
        ['mp4', 'mov', 'webm'].contains(file.extension?.toLowerCase());
    final bytes = _previewBytes[index];
    return ClipRRect(
        borderRadius: BorderRadius.circular(12),
        child: Stack(fit: StackFit.expand, children: [
          if (isVideo)
            Container(
                color: const Color(0xFF172033),
                child: const Center(
                    child: Icon(Icons.play_circle_fill_rounded,
                        color: Colors.white, size: 42)))
          else if (bytes != null)
            Image.memory(bytes, fit: BoxFit.cover)
          else
            Container(
                color: const Color(0xFFE9EEF5),
                child: const Icon(Icons.photo_outlined,
                    size: 34, color: Color(0xFF64748B))),
          Positioned(
              left: 5,
              right: 26,
              bottom: 5,
              child: Text(file.name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                      color: Colors.white,
                      fontSize: 10,
                      shadows: [Shadow(color: Colors.black, blurRadius: 5)]))),
          Positioned(
              top: 3,
              right: 3,
              child: Material(
                  color: Colors.black54,
                  shape: const CircleBorder(),
                  child: InkWell(
                      onTap: _busy
                          ? null
                          : () => setState(() {
                                _files.removeAt(index);
                                _previewBytes.removeAt(index);
                              }),
                      customBorder: const CircleBorder(),
                      child: const Padding(
                          padding: EdgeInsets.all(4),
                          child: Icon(Icons.close,
                              size: 16, color: Colors.white)))))
        ]));
  }
}
