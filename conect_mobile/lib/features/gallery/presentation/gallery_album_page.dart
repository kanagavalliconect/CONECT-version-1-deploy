import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:video_player/video_player.dart';

import '../../../core/network/dio_client.dart';
import '../../../features/notifications/presentation/widgets/notification_bell.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../auth/presentation/providers/auth_provider.dart';
import 'gallery_image.dart';
import 'gallery_video_preview.dart';

class GalleryAlbumPage extends ConsumerStatefulWidget {
  final String id;
  final String role;
  const GalleryAlbumPage({super.key, required this.id, required this.role});

  @override
  ConsumerState<GalleryAlbumPage> createState() => _GalleryAlbumPageState();
}

class _GalleryAlbumPageState extends ConsumerState<GalleryAlbumPage> {
  static const navy = Color(0xFF0F172A);
  final _dio = DioClient.instance.client;
  Map<String, dynamic>? _album;
  bool _loading = true;
  String? _error;
  bool _working = false;
  bool get _admin => widget.role.toUpperCase() == 'ADMIN';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final response = await _dio.get('/gallery/albums/${widget.id}');
      if (mounted)
        setState(
            () => _album = Map<String, dynamic>.from(response.data as Map));
    } on DioException catch (error) {
      if (mounted)
        setState(() => _error = DioClient.handleError(error).toString());
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _review(String status) async {
    try {
      setState(() => _working = true);
      await _dio.patch('/gallery/albums/${widget.id}/approval',
          data: {'status': status});
      await _load();
    } on DioException catch (error) {
      if (mounted)
        _message(DioClient.handleError(error).toString(), error: true);
    } finally {
      if (mounted) setState(() => _working = false);
    }
  }

  Future<void> _deleteAlbum() async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Delete this gallery?'),
                content: const Text(
                    'The album and its uploaded media will be removed.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style:
                          FilledButton.styleFrom(backgroundColor: Colors.red),
                      child: const Text('Delete'))
                ]));
    if (ok != true) return;
    try {
      await _dio.delete('/gallery/albums/${widget.id}');
      if (mounted) context.pop();
    } on DioException catch (error) {
      if (mounted)
        _message(DioClient.handleError(error).toString(), error: true);
    }
  }

  Future<void> _deleteMedia(Map<String, dynamic> media) async {
    final ok = await showDialog<bool>(
        context: context,
        builder: (context) => AlertDialog(
                title: const Text('Remove this item?'),
                content: const Text(
                    'This photo or video will be deleted from the album.'),
                actions: [
                  TextButton(
                      onPressed: () => Navigator.pop(context, false),
                      child: const Text('Cancel')),
                  FilledButton(
                      onPressed: () => Navigator.pop(context, true),
                      style:
                          FilledButton.styleFrom(backgroundColor: Colors.red),
                      child: const Text('Remove'))
                ]));
    if (ok != true) return;
    try {
      await _dio.delete('/gallery/media/${media['id']}');
      await _load();
    } on DioException catch (error) {
      if (mounted)
        _message(DioClient.handleError(error).toString(), error: true);
    }
  }

  Future<void> _edit() async {
    final album = _album!;
    final title = TextEditingController(text: album['title']?.toString());
    final description =
        TextEditingController(text: album['description']?.toString());
    var category = album['category']?.toString() ?? 'Other';
    var visibility = album['visibility']?.toString() ?? 'SCHOOL';
    var eventDate = DateTime.tryParse(album['eventDate']?.toString() ?? '') ??
        DateTime.now();
    final result = await showDialog<bool>(
        context: context,
        builder: (context) => StatefulBuilder(
            builder: (context, update) => AlertDialog(
                    title: const Text('Edit album details'),
                    content: SizedBox(
                        width: 420,
                        child: SingleChildScrollView(
                            child: Column(
                                mainAxisSize: MainAxisSize.min,
                                children: [
                              TextField(
                                  controller: title,
                                  maxLength: 120,
                                  decoration: const InputDecoration(
                                      labelText: 'Album title')),
                              TextField(
                                  controller: description,
                                  maxLines: 4,
                                  maxLength: 4000,
                                  decoration: const InputDecoration(
                                      labelText: 'Description')),
                              DropdownButtonFormField<String>(
                                initialValue: category,
                                decoration: const InputDecoration(
                                    labelText: 'Category'),
                                items: const [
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
                                ]
                                    .map((value) => DropdownMenuItem(
                                        value: value, child: Text(value)))
                                    .toList(),
                                onChanged: (value) =>
                                    update(() => category = value ?? category),
                              ),
                              DropdownButtonFormField<String>(
                                initialValue: visibility,
                                decoration: const InputDecoration(
                                    labelText: 'Visibility'),
                                items: const [
                                  DropdownMenuItem(
                                      value: 'SCHOOL',
                                      child: Text('School community')),
                                  DropdownMenuItem(
                                      value: 'PARENTS',
                                      child: Text('Parents and staff')),
                                  DropdownMenuItem(
                                      value: 'PRIVATE',
                                      child: Text('Staff only'))
                                ],
                                onChanged: (value) => update(
                                    () => visibility = value ?? visibility),
                              ),
                              ListTile(
                                  contentPadding: EdgeInsets.zero,
                                  leading:
                                      const Icon(Icons.calendar_today_outlined),
                                  title: const Text('Event date'),
                                  subtitle: Text(DateFormat('d MMM yyyy')
                                      .format(eventDate)),
                                  onTap: () async {
                                    final picked = await showDatePicker(
                                        context: context,
                                        initialDate: eventDate,
                                        firstDate: DateTime(1990),
                                        lastDate: DateTime(2120));
                                    if (picked != null)
                                      update(() => eventDate = picked);
                                  }),
                            ]))),
                    actions: [
                      TextButton(
                          onPressed: () => Navigator.pop(context, false),
                          child: const Text('Cancel')),
                      FilledButton(
                          onPressed: () => Navigator.pop(context, true),
                          child: const Text('Save'))
                    ])));
    if (result == true) {
      try {
        await _dio.patch('/gallery/albums/${widget.id}', data: {
          'title': title.text.trim(),
          'description': description.text.trim(),
          'category': category,
          'visibility': visibility,
          'eventDate': eventDate.toIso8601String(),
        });
        await _load();
      } on DioException catch (error) {
        if (mounted)
          _message(DioClient.handleError(error).toString(), error: true);
      }
    }
    title.dispose();
    description.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final userId = ref.watch(authProvider).user?.id;
    final album = _album;
    final isOwner = album?['createdBy']?['id'] == userId;
    final canEdit =
        _admin || (widget.role.toUpperCase() == 'TEACHER' && isOwner);
    final media = List<dynamic>.from(album?['media'] as List? ?? []);
    final photos = media.where((m) => m['mediaType'] == 'IMAGE').toList();
    return Scaffold(
      backgroundColor: const Color(0xFFF5F7FB),
      drawer: const AppDrawer(),
      appBar: AppBar(
          backgroundColor: navy,
          foregroundColor: Colors.white,
          surfaceTintColor: Colors.transparent,
          title: Text(album?['title']?.toString() ?? 'Gallery Album',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: const TextStyle(fontWeight: FontWeight.w800)),
          leading: Builder(
              builder: (ctx) => IconButton(
                  tooltip: 'Open navigation menu',
                  onPressed: () => Scaffold.of(ctx).openDrawer(),
                  icon: const Icon(Icons.menu_rounded, color: Colors.white))),
          actions: [
            const NotificationBell(
                iconColor: Colors.white, buttonColor: Colors.transparent),
            if (canEdit)
              IconButton(
                  tooltip: 'Edit album',
                  onPressed: _edit,
                  icon: const Icon(Icons.edit_outlined)),
            if (canEdit)
              IconButton(
                  tooltip: 'Delete album',
                  onPressed: _deleteAlbum,
                  icon: const Icon(Icons.delete_outline_rounded))
          ]),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
              ? _errorView()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 30),
                      children: [
                        _cover(album!, media),
                        const SizedBox(height: 14),
                        _details(album),
                        if (_admin && album['approvalStatus'] == 'PENDING') ...[
                          const SizedBox(height: 12),
                          _reviewCard()
                        ],
                        const SizedBox(height: 20),
                        Row(children: [
                          Expanded(
                              child: Text('Photos & videos',
                                  style: const TextStyle(
                                      fontSize: 19,
                                      fontWeight: FontWeight.w900,
                                      color: Color(0xFF172033)))),
                          Text('${album['mediaCount'] ?? media.length} items',
                              style: const TextStyle(
                                  color: Color(0xFF64748B),
                                  fontWeight: FontWeight.w600))
                        ]),
                        const SizedBox(height: 12),
                        if (media.isEmpty)
                          _empty()
                        else
                          LayoutBuilder(builder: (context, box) {
                            final columns = box.maxWidth > 760
                                ? 4
                                : box.maxWidth > 520
                                    ? 3
                                    : 2;
                            return GridView.builder(
                                shrinkWrap: true,
                                physics: const NeverScrollableScrollPhysics(),
                                itemCount: media.length,
                                gridDelegate:
                                    SliverGridDelegateWithFixedCrossAxisCount(
                                        crossAxisCount: columns,
                                        crossAxisSpacing: 9,
                                        mainAxisSpacing: 9,
                                        childAspectRatio: .95),
                                itemBuilder: (_, i) => _mediaTile(
                                    Map<String, dynamic>.from(media[i] as Map),
                                    i,
                                    photos,
                                    canEdit));
                          }),
                      ])),
    );
  }

  Widget _cover(Map<String, dynamic> album, List<dynamic> media) {
    final url = album['coverImageUrl']?.toString();
    Map? video;
    for (final entry in media) {
      if (entry is Map && entry['mediaType'] == 'VIDEO') {
        video = entry;
        break;
      }
    }
    return ClipRRect(
        borderRadius: BorderRadius.circular(18),
        child: Container(
            height: 220,
            color: const Color(0xFFE2E8F0),
            child: url?.isNotEmpty == true
                ? GalleryImage(
                    url: url!, fit: BoxFit.cover, width: double.infinity,
                    placeholder: const Center(
                        child: Icon(Icons.broken_image_outlined, size: 50)))
                : video != null
                    ? GalleryVideoPreview(
                        url: video['mediaUrl']?.toString() ?? '')
                    : const Center(
                    child: Icon(Icons.photo_library_outlined,
                        color: Color(0xFF94A3B8), size: 56))));
  }

  Widget _details(Map<String, dynamic> album) => Container(
      padding: const EdgeInsets.all(17),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(color: const Color(0xFFE5EAF1))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Expanded(
              child: Text(album['title']?.toString() ?? '',
                  style: const TextStyle(
                      color: Color(0xFF172033),
                      fontSize: 21,
                      fontWeight: FontWeight.w900))),
          _status(album['approvalStatus']?.toString() ?? '')
        ]),
        const SizedBox(height: 9),
        Wrap(spacing: 8, runSpacing: 8, children: [
          _pill(Icons.category_outlined, album['category']?.toString() ?? ''),
          _pill(Icons.calendar_today_outlined, _date(album['eventDate'])),
          _pill(Icons.person_outline,
              album['createdBy']?['name']?.toString() ?? 'School staff')
        ]),
        if ((album['description']?.toString() ?? '').isNotEmpty) ...[
          const SizedBox(height: 12),
          Text(album['description'].toString(),
              style: const TextStyle(color: Color(0xFF475569), height: 1.5))
        ],
        const SizedBox(height: 12),
        Row(children: [
          const Icon(Icons.photo_outlined, size: 17, color: Color(0xFF64748B)),
          const SizedBox(width: 5),
          Text('${album['photoCount'] ?? 0} photos',
              style: const TextStyle(color: Color(0xFF64748B))),
          const SizedBox(width: 14),
          const Icon(Icons.movie_outlined, size: 17, color: Color(0xFF64748B)),
          const SizedBox(width: 5),
          Text('${album['videoCount'] ?? 0} videos',
              style: const TextStyle(color: Color(0xFF64748B)))
        ]),
      ]));

  Widget _reviewCard() => Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
          color: const Color(0xFFFFF7E6),
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFF6D99A))),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('Teacher submission awaiting review',
            style: TextStyle(
                fontWeight: FontWeight.w800, color: Color(0xFF754A00))),
        const SizedBox(height: 10),
        Row(children: [
          Expanded(
              child: OutlinedButton(
                  onPressed: _working ? null : () => _review('REJECTED'),
                  child: const Text('Decline'))),
          const SizedBox(width: 10),
          Expanded(
              child: FilledButton.icon(
                  style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF15803D)),
                  onPressed: _working ? null : () => _review('APPROVED'),
                  icon: _working
                      ? const SizedBox(
                          width: 16,
                          height: 16,
                          child: CircularProgressIndicator(
                              strokeWidth: 2, color: Colors.white))
                      : const Icon(Icons.check),
                  label: const Text('Approve')))
        ])
      ]));

  Widget _mediaTile(Map<String, dynamic> item, int index, List<dynamic> photos,
      bool canEdit) {
    final video = item['mediaType'] == 'VIDEO';
    final url =
        item['thumbnailUrl']?.toString() ?? item['mediaUrl']?.toString() ?? '';
    return InkWell(
        onTap: () => video
            ? _play(item)
            : _viewPhoto(
                item, photos, photos.indexWhere((p) => p['id'] == item['id'])),
        borderRadius: BorderRadius.circular(13),
        child: ClipRRect(
            borderRadius: BorderRadius.circular(13),
            child: Stack(fit: StackFit.expand, children: [
              if (!video)
                GalleryImage(url: url, fit: BoxFit.cover,
                    memCacheWidth: 1000, placeholder: _placeholder())
              else if (item['thumbnailUrl']?.toString().isNotEmpty == true)
                GalleryImage(url: url, fit: BoxFit.cover,
                    memCacheWidth: 1000, placeholder: _placeholder())
              else
                GalleryVideoPreview(url: item['mediaUrl'].toString()),
              if (video)
                const Center(
                    child: Icon(Icons.play_circle_fill_rounded,
                        size: 47, color: Colors.white)),
              if ((item['caption']?.toString() ?? '').isNotEmpty)
                Positioned(
                    left: 0,
                    right: 0,
                    bottom: 0,
                    child: Container(
                        padding: const EdgeInsets.all(7),
                        color: Colors.black54,
                        child: Text(item['caption'].toString(),
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11)))),
              if (canEdit)
                Positioned(
                    top: 4,
                    right: 4,
                    child: IconButton(
                        tooltip: 'Delete media',
                        visualDensity: VisualDensity.compact,
                        onPressed: () => _deleteMedia(item),
                        icon: const Icon(Icons.delete_outline_rounded,
                            color: Colors.white),
                        style: IconButton.styleFrom(
                            backgroundColor: Colors.black45,
                            padding: const EdgeInsets.all(5))))
            ])));
  }

  void _viewPhoto(
      Map<String, dynamic> selected, List<dynamic> photos, int index) {
    if (index < 0) return;
    showDialog<void>(
        context: context,
        barrierColor: Colors.black,
        builder: (context) =>
            _PhotoViewer(photos: photos, initialIndex: index));
  }

  void _play(Map<String, dynamic> item) {
    showDialog<void>(
        context: context,
        barrierColor: Colors.black,
        builder: (context) => _GalleryVideoPlayer(
            url: item['mediaUrl'].toString(),
            caption: item['caption']?.toString() ?? ''));
  }

  Widget _pill(IconData icon, String value) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 7),
      decoration: BoxDecoration(
          color: const Color(0xFFF1F5F9),
          borderRadius: BorderRadius.circular(20)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        Icon(icon, size: 14, color: const Color(0xFF64748B)),
        const SizedBox(width: 5),
        Text(value,
            style: const TextStyle(
                color: Color(0xFF475569),
                fontSize: 11,
                fontWeight: FontWeight.w600))
      ]));
  Widget _status(String value) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
          color: value == 'APPROVED'
              ? const Color(0xFFDCFCE7)
              : const Color(0xFFFFF1D6),
          borderRadius: BorderRadius.circular(18)),
      child: Text(value,
          style: TextStyle(
              color: value == 'APPROVED'
                  ? const Color(0xFF15803D)
                  : const Color(0xFF9A6700),
              fontSize: 10,
              fontWeight: FontWeight.w800)));
  Widget _placeholder() => Container(
      color: const Color(0xFFE2E8F0),
      child: const Center(
          child:
              Icon(Icons.photo_outlined, color: Color(0xFF94A3B8), size: 34)));
  Widget _empty() => Container(
      padding: const EdgeInsets.all(30),
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(16)),
      child: const Column(children: [
        Icon(Icons.collections_outlined, size: 42, color: Color(0xFF94A3B8)),
        SizedBox(height: 8),
        Text('No photos or videos yet',
            style: TextStyle(
                color: Color(0xFF64748B), fontWeight: FontWeight.w700))
      ]));
  Widget _errorView() => Center(
          child: Column(mainAxisSize: MainAxisSize.min, children: [
        const Icon(Icons.lock_outline, size: 48, color: Color(0xFF64748B)),
        const SizedBox(height: 10),
        Text(_error ?? 'Gallery unavailable', textAlign: TextAlign.center),
        const SizedBox(height: 12),
        FilledButton(
            onPressed: _load,
            style: FilledButton.styleFrom(backgroundColor: navy),
            child: const Text('Retry'))
      ]));
  String _date(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    return date == null
        ? 'Date not set'
        : DateFormat('d MMM yyyy').format(date);
  }

  void _message(String message, {bool error = false}) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text(message),
          backgroundColor: error ? Colors.red.shade700 : navy));
}

class _PhotoViewer extends StatefulWidget {
  final List<dynamic> photos;
  final int initialIndex;
  const _PhotoViewer({required this.photos, required this.initialIndex});
  @override
  State<_PhotoViewer> createState() => _PhotoViewerState();
}

class _PhotoViewerState extends State<_PhotoViewer> {
  late final PageController _page =
      PageController(initialPage: widget.initialIndex);
  int _index = 0;
  @override
  void initState() {
    super.initState();
    _index = widget.initialIndex;
  }

  @override
  void dispose() {
    _page.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
          child: Stack(children: [
        PageView.builder(
            controller: _page,
            itemCount: widget.photos.length,
            onPageChanged: (v) => setState(() => _index = v),
            itemBuilder: (_, i) {
              final item = widget.photos[i] as Map;
              return InteractiveViewer(
                  minScale: 1,
                  maxScale: 5,
                  child: Center(
                      child: GalleryImage(
                          url: item['mediaUrl'].toString(),
                          fit: BoxFit.contain,
                          memCacheWidth: 2200,
                          placeholder: const Icon(Icons.broken_image,
                              color: Colors.white, size: 50))));
            }),
        Positioned(
            top: 8,
            right: 8,
            child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white, size: 28))),
        Positioned(
            top: 12,
            left: 12,
            child: Text('${_index + 1} / ${widget.photos.length}',
                style: const TextStyle(
                    color: Colors.white, fontWeight: FontWeight.w700))),
        Positioned(
            left: 18,
            right: 18,
            bottom: 22,
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              if ((widget.photos[_index]['caption']?.toString() ?? '')
                  .isNotEmpty)
                Text(widget.photos[_index]['caption'].toString(),
                    textAlign: TextAlign.center,
                    style: const TextStyle(
                        color: Colors.white,
                        fontSize: 15,
                        fontWeight: FontWeight.w600)),
              const SizedBox(height: 4),
              Text(_photoDate(widget.photos[_index]['createdAt']),
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ]))
      ])));
}

class _GalleryVideoPlayer extends StatefulWidget {
  final String url;
  final String caption;
  const _GalleryVideoPlayer({required this.url, required this.caption});
  @override
  State<_GalleryVideoPlayer> createState() => _GalleryVideoPlayerState();
}

class _GalleryVideoPlayerState extends State<_GalleryVideoPlayer> {
  late final VideoPlayerController _controller =
      VideoPlayerController.networkUrl(Uri.parse(widget.url));
  bool _ready = false;
  String _duration(Duration value) =>
      '${value.inMinutes.remainder(60).toString().padLeft(2, '0')}:${value.inSeconds.remainder(60).toString().padLeft(2, '0')}';
  @override
  void initState() {
    super.initState();
    _controller.initialize().then((_) {
      if (mounted) setState(() => _ready = true);
    }).catchError((_) {
      if (mounted) setState(() => _ready = false);
    });
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Dialog.fullscreen(
      backgroundColor: Colors.black,
      child: SafeArea(
          child: Stack(children: [
        Center(
            child: _ready
                ? AspectRatio(
                    aspectRatio: _controller.value.aspectRatio,
                    child: VideoPlayer(_controller))
                : const CircularProgressIndicator(color: Colors.white)),
        Positioned(
            top: 4,
            right: 8,
            child: IconButton(
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close, color: Colors.white, size: 28))),
        if (widget.caption.isNotEmpty)
          Positioned(
              left: 16,
              right: 16,
              bottom: 72,
              child: Text(widget.caption,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      color: Colors.white, fontWeight: FontWeight.w600))),
        if (_ready)
          Positioned(
              left: 12,
              right: 12,
              bottom: 12,
              child: ValueListenableBuilder<VideoPlayerValue>(
                  valueListenable: _controller,
                  builder: (context, value, _) => Row(children: [
                        IconButton(
                            color: Colors.white,
                            onPressed: () => value.isPlaying
                                ? _controller.pause()
                                : _controller.play(),
                            icon: Icon(value.isPlaying
                                ? Icons.pause_circle_filled
                                : Icons.play_circle_fill)),
                        Text(_duration(value.position),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11)),
                        const SizedBox(width: 8),
                        Expanded(
                            child: VideoProgressIndicator(_controller,
                                allowScrubbing: true,
                                colors: const VideoProgressColors(
                                    playedColor: Color(0xFF60A5FA),
                                    bufferedColor: Colors.white38,
                                    backgroundColor: Colors.white12))),
                        const SizedBox(width: 8),
                        Text(_duration(value.duration),
                            style: const TextStyle(
                                color: Colors.white, fontSize: 11)),
                      ])))
      ])));
}

String _photoDate(dynamic value) {
  final date = DateTime.tryParse(value?.toString() ?? '');
  return date == null ? '' : DateFormat('d MMM yyyy').format(date);
}
