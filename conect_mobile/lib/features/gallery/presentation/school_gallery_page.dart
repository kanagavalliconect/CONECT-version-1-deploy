import 'dart:async';

import 'package:dio/dio.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../core/network/dio_client.dart';
import '../../../features/notifications/presentation/widgets/notification_bell.dart';
import 'gallery_image.dart';
import 'gallery_video_preview.dart';
import '../../../shared/widgets/app_drawer.dart';
import '../../auth/presentation/providers/auth_provider.dart';

class SchoolGalleryPage extends ConsumerStatefulWidget {
  final String role;
  const SchoolGalleryPage({super.key, required this.role});

  @override
  ConsumerState<SchoolGalleryPage> createState() => _SchoolGalleryPageState();
}

class _SchoolGalleryPageState extends ConsumerState<SchoolGalleryPage> {
  static const navy = Color(0xFF0F172A);
  static const page = Color(0xFFF5F7FB);
  final _dio = DioClient.instance.client;
  final _search = TextEditingController();
  final _scroll = ScrollController();
  Timer? _debounce;
  List<dynamic> _albums = [];
  List<dynamic> _uploaders = [];
  List<dynamic> _recentPhotos = [];
  List<dynamic> _recentVideos = [];
  List<String> _categories = ['All'];
  Map<String, dynamic> _stats = {};
  String _category = 'All';
  String _mediaType = 'ALL';
  String? _uploadedBy;
  DateTime? _fromDate;
  DateTime? _toDate;
  bool _loading = true, _moreLoading = false, _hasMore = false, _grid = true;
  bool _mediaLoadFailed = false;
  String? _error;
  int _page = 1;
  bool get _admin => widget.role.toUpperCase() == 'ADMIN';
  bool get _canUpload =>
      ['ADMIN', 'TEACHER'].contains(widget.role.toUpperCase());

  @override
  void initState() {
    super.initState();
    _scroll.addListener(_onScroll);
    _load();
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _search.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (_scroll.position.pixels > _scroll.position.maxScrollExtent - 420 &&
        _hasMore &&
        !_moreLoading) _loadMore();
  }

  Future<void> _load({bool reset = true}) async {
    if (reset) {
      setState(() {
        _loading = true;
        _error = null;
        _page = 1;
      });
    }
    try {
      final response = await _dio.get('/gallery/albums', queryParameters: {
        'page': _page,
        'pageSize': 20,
        'search': _search.text.trim(),
        'category': _category,
        if (_mediaType != 'ALL') 'mediaType': _mediaType,
        if (_uploadedBy != null) 'uploadedBy': _uploadedBy,
        if (_fromDate != null) 'from': _fromDate!.toIso8601String(),
        if (_toDate != null)
          'to': _toDate!.add(const Duration(days: 1)).toIso8601String(),
      });
      final data = Map<String, dynamic>.from(response.data as Map);
      if (!mounted) return;
      setState(() {
        final rows = List<dynamic>.from(data['items'] as List? ?? []);
        if (reset)
          _albums = rows;
        else
          _albums.addAll(rows);
        _hasMore = data['hasMore'] == true;
      });
      if (reset) {
        if (mounted) setState(() => _mediaLoadFailed = false);
        try {
          final media = await Future.wait([
            _dio.get('/gallery/media', queryParameters: {'type': 'IMAGE'}),
            _dio.get('/gallery/media', queryParameters: {'type': 'VIDEO'}),
          ]);
          if (mounted) {
            setState(() {
              _recentPhotos = List<dynamic>.from(media[0].data as List? ?? []);
              _recentVideos = List<dynamic>.from(media[1].data as List? ?? []);
            });
          }
        } catch (_) {
          if (mounted) setState(() => _mediaLoadFailed = true);
        }
      }
      if (_categories.length == 1) {
        try {
          final categoryResponse = await _dio.get('/gallery/categories');
          if (mounted)
            setState(() => _categories = [
                  'All',
                  ...List<String>.from(categoryResponse.data as List)
                ]);
        } catch (_) {}
      }
      if (_admin) {
        final stats = await _dio.get('/gallery/stats');
        if (mounted)
          setState(() => _stats = Map<String, dynamic>.from(stats.data as Map));
        if (_uploaders.isEmpty) {
          final uploaders = await _dio.get('/gallery/uploaders');
          if (mounted)
            setState(
                () => _uploaders = List<dynamic>.from(uploaders.data as List));
        }
      }
    } on DioException catch (e) {
      if (mounted && reset)
        setState(() => _error = DioClient.handleError(e).toString());
    } finally {
      if (mounted)
        setState(() {
          _loading = false;
          _moreLoading = false;
        });
    }
  }

  Future<void> _loadMore() async {
    if (_loading || _moreLoading || !_hasMore) return;
    setState(() {
      _moreLoading = true;
      _page++;
    });
    await _load(reset: false);
  }

  void _searchChanged(String _) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350), () => _load());
  }

  @override
  Widget build(BuildContext context) {
    final user = ref.watch(authProvider).user;
    return Scaffold(
      backgroundColor: page,
      drawer: const AppDrawer(),
      appBar: AppBar(
        backgroundColor: navy,
        foregroundColor: Colors.white,
        surfaceTintColor: Colors.transparent,
        title: const Text('School Gallery',
            style: TextStyle(fontWeight: FontWeight.w800)),
        leading: Builder(
            builder: (ctx) => IconButton(
                tooltip: 'Open navigation menu',
                icon: const Icon(Icons.menu_rounded, color: Colors.white),
                onPressed: () => Scaffold.of(ctx).openDrawer())),
        actions: [
          const NotificationBell(
              iconColor: Colors.white, buttonColor: Colors.transparent),
          if ((user?.avatarUrl ?? '').isNotEmpty)
            Padding(
                padding: const EdgeInsets.only(right: 12),
                child: CircleAvatar(
                    radius: 16,
                    backgroundImage: NetworkImage(user!.avatarUrl!))),
          IconButton(
              tooltip: 'Refresh',
              onPressed: () => _load(),
              icon: const Icon(Icons.refresh_rounded)),
        ],
      ),
      body: _loading && _albums.isEmpty
          ? const Center(child: CircularProgressIndicator())
          : _error != null && _albums.isEmpty
              ? _errorState()
              : RefreshIndicator(
                  onRefresh: _load,
                  child: ListView(
                      controller: _scroll,
                      padding: const EdgeInsets.fromLTRB(16, 16, 16, 96),
                      children: [
                        _hero(),
                        if (_admin) ...[
                          _adminStats(),
                          const SizedBox(height: 16)
                        ],
                        _searchField(),
                        const SizedBox(height: 12),
                        _filters(),
                        const SizedBox(height: 18),
                        if (_albums.isNotEmpty) ...[
                          _sectionHeader('Featured moments',
                              action: _viewToggle()),
                          const SizedBox(height: 12),
                          _featured(_albums.first),
                          const SizedBox(height: 20),
                          _sectionHeader('Recent photos'),
                          const SizedBox(height: 10),
                          _recentPhotos.isEmpty
                              ? _mediaEmpty(
                                  _mediaLoadFailed
                                      ? 'Photos could not load. Pull down to retry.'
                                      : 'No photos have been added yet.',
                                  Icons.photo_outlined)
                              : _mediaStrip(_recentPhotos, isVideo: false),
                          const SizedBox(height: 18),
                          _sectionHeader('Recent videos'),
                          const SizedBox(height: 10),
                          _recentVideos.isEmpty
                              ? _mediaEmpty(
                                  _mediaLoadFailed
                                      ? 'Videos could not load. Pull down to retry.'
                                      : 'No videos have been added yet.',
                                  Icons.videocam_outlined)
                              : _mediaStrip(_recentVideos, isVideo: true),
                          const SizedBox(height: 22),
                          _sectionHeader('Recent memories',
                              subtitle:
                                  '${_albums.length}${_hasMore ? '+' : ''} albums'),
                          const SizedBox(height: 12),
                          _albumCollection(),
                        ] else
                          _emptyState(),
                        if (_moreLoading)
                          const Padding(
                              padding: EdgeInsets.all(20),
                              child:
                                  Center(child: CircularProgressIndicator())),
                      ])),
      floatingActionButton: _canUpload
          ? FloatingActionButton.extended(
              backgroundColor: navy,
              foregroundColor: Colors.white,
              elevation: 5,
              onPressed: () async {
                await context.push('/gallery/upload?role=${widget.role}');
                if (mounted) _load();
              },
              icon: const Icon(Icons.add_photo_alternate_outlined),
              label: const Text('Add gallery'),
            )
          : null,
    );
  }

  Widget _hero() => Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
            gradient: const LinearGradient(
                colors: [navy, Color(0xFF253A61)],
                begin: Alignment.topLeft,
                end: Alignment.bottomRight),
            borderRadius: BorderRadius.circular(18),
            boxShadow: [
              BoxShadow(
                  color: navy.withOpacity(.12),
                  blurRadius: 16,
                  offset: const Offset(0, 7))
            ]),
        child: Row(children: [
          Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                const Text('Moments that make us',
                    style: TextStyle(
                        color: Colors.white70,
                        fontSize: 13,
                        fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                const Text('one school community',
                    style: TextStyle(
                        color: Colors.white,
                        fontSize: 21,
                        fontWeight: FontWeight.w800)),
                const SizedBox(height: 8),
                const Text('Celebrations, achievements and everyday learning.',
                    style: TextStyle(color: Color(0xFFE2E8F0), fontSize: 12)),
              ])),
          const SizedBox(width: 12),
          const Icon(Icons.auto_awesome_rounded,
              color: Color(0xFFFBBF24), size: 38),
        ]),
      );

  Widget _adminStats() => Row(children: [
        _stat('Albums', _stats['totalAlbums']),
        _stat('Photos', _stats['totalPhotos']),
        _stat('Videos', _stats['totalVideos']),
        _stat('Review', _stats['pendingApprovals']),
        _stat('Published', _stats['publishedAlbums']),
      ]);
  Widget _stat(String label, dynamic value) => Expanded(
      child: Container(
          margin: const EdgeInsets.only(right: 7),
          padding: const EdgeInsets.symmetric(vertical: 11, horizontal: 9),
          decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(13),
              border: Border.all(color: const Color(0xFFE6EAF0))),
          child: Column(children: [
            Text('${value ?? 0}',
                style: const TextStyle(
                    color: navy, fontSize: 17, fontWeight: FontWeight.w800)),
            Text(label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
                style: const TextStyle(
                    color: Color(0xFF64748B),
                    fontSize: 10,
                    fontWeight: FontWeight.w600))
          ])));

  Widget _searchField() => TextField(
        controller: _search,
        onChanged: _searchChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
            prefixIcon: const Icon(Icons.search_rounded),
            hintText: 'Search events, albums or categories',
            filled: true,
            fillColor: Colors.white,
            suffixIcon: _search.text.isEmpty
                ? null
                : IconButton(
                    icon: const Icon(Icons.close),
                    onPressed: () {
                      _search.clear();
                      _load();
                    }),
            border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE4E9F1))),
            enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(14),
                borderSide: const BorderSide(color: Color(0xFFE4E9F1)))),
      );

  Widget _filters() =>
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(
            height: 40,
            child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: _categories.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (_, i) {
                  final item = _categories[i];
                  final selected = item == _category;
                  return ChoiceChip(
                      label: Text(item),
                      selected: selected,
                      onSelected: (_) {
                        setState(() => _category = item);
                        _load();
                      },
                      selectedColor: navy,
                      backgroundColor: Colors.white,
                      labelStyle: TextStyle(
                          color: selected ? Colors.white : navy,
                          fontSize: 12,
                          fontWeight: FontWeight.w600),
                      side: BorderSide(
                          color: selected ? navy : const Color(0xFFE2E8F0)));
                })),
        const SizedBox(height: 8),
        Row(children: [
          Expanded(
              child: Wrap(spacing: 8, children: [
            _typeChip('All', 'ALL'),
            _typeChip('Photos', 'IMAGE'),
            _typeChip('Videos', 'VIDEO'),
          ])),
          IconButton(
              tooltip:
                  _fromDate == null ? 'Filter by date' : 'Clear date filter',
              onPressed: _fromDate == null
                  ? _chooseDateRange
                  : () {
                      setState(() {
                        _fromDate = null;
                        _toDate = null;
                      });
                      _load();
                    },
              icon: Icon(
                  _fromDate == null
                      ? Icons.date_range_outlined
                      : Icons.event_available_rounded,
                  color: navy)),
          if (_admin)
            IconButton(
                tooltip: 'Review pending albums',
                onPressed: () => _showPending(),
                icon: const Icon(Icons.fact_check_outlined, color: navy)),
        ]),
        if (_admin && _uploaders.isNotEmpty) ...[
          const SizedBox(height: 6),
          DropdownButtonFormField<String>(
              value: _uploadedBy ?? 'ALL',
              isExpanded: true,
              decoration: InputDecoration(
                  labelText: 'Uploaded by',
                  prefixIcon: const Icon(Icons.person_search_outlined),
                  filled: true,
                  fillColor: Colors.white,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(12))),
              items: [
                const DropdownMenuItem(
                    value: 'ALL', child: Text('All uploaders')),
                ..._uploaders.map((u) => DropdownMenuItem(
                    value: u['id'].toString(),
                    child: Text('${u['name']} · ${u['role']}')))
              ],
              onChanged: (value) {
                setState(() => _uploadedBy = value == 'ALL' ? null : value);
                _load();
              }),
        ],
      ]);
  Widget _typeChip(String title, String value) => ChoiceChip(
      label: Text(title),
      selected: _mediaType == value,
      onSelected: (_) {
        setState(() => _mediaType = value);
        _load();
      },
      selectedColor: const Color(0xFFE2E8F0),
      backgroundColor: Colors.white,
      labelStyle: const TextStyle(
          color: navy, fontSize: 11, fontWeight: FontWeight.w600),
      side: const BorderSide(color: Color(0xFFE2E8F0)));

  Widget _sectionHeader(String title, {String? subtitle, Widget? action}) =>
      Row(children: [
        Expanded(
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(title,
              style: const TextStyle(
                  color: Color(0xFF172033),
                  fontSize: 18,
                  fontWeight: FontWeight.w800)),
          if (subtitle != null)
            Text(subtitle,
                style: const TextStyle(color: Color(0xFF64748B), fontSize: 12))
        ])),
        if (action != null) action
      ]);
  Widget _viewToggle() => Container(
      decoration: BoxDecoration(
          color: Colors.white, borderRadius: BorderRadius.circular(10)),
      child: Row(mainAxisSize: MainAxisSize.min, children: [
        IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'Grid view',
            onPressed: () => setState(() => _grid = true),
            icon: Icon(Icons.grid_view_rounded,
                color: _grid ? navy : Colors.blueGrey)),
        IconButton(
            visualDensity: VisualDensity.compact,
            tooltip: 'List view',
            onPressed: () => setState(() => _grid = false),
            icon: Icon(Icons.view_list_rounded,
                color: !_grid ? navy : Colors.blueGrey))
      ]));

  Widget _featured(dynamic raw) {
    final album = Map<String, dynamic>.from(raw as Map);
    final cover = album['coverImageUrl']?.toString();
    final videoCover = album['coverVideoUrl']?.toString();
    return InkWell(
        onTap: () => _open(album),
        borderRadius: BorderRadius.circular(18),
        child: Container(
            height: 205,
            decoration: BoxDecoration(
                color: const Color(0xFFCBD5E1),
                borderRadius: BorderRadius.circular(18)),
            child: Stack(children: [
              if (cover?.isNotEmpty == true)
                Positioned.fill(
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: GalleryImage(
                            url: cover!, fit: BoxFit.cover,
                            placeholder: _imagePlaceholder()))),
              if ((cover == null || cover.isEmpty) &&
                  videoCover?.isNotEmpty == true)
                Positioned.fill(
                    child: ClipRRect(
                        borderRadius: BorderRadius.circular(18),
                        child: GalleryVideoPreview(url: videoCover!))),
              Positioned.fill(
                  child: ClipRRect(
                      borderRadius: BorderRadius.circular(18),
                      child: Container(
                          decoration: const BoxDecoration(
                              gradient: LinearGradient(
                                  begin: Alignment.topCenter,
                                  end: Alignment.bottomCenter,
                                  colors: [
                            Colors.transparent,
                            Color(0xCC0F172A)
                          ]))))),
              if (cover == null || cover.isEmpty)
                const Center(
                    child: Icon(Icons.photo_library_outlined,
                        size: 56, color: Colors.white70)),
              Positioned(
                  left: 16,
                  right: 16,
                  bottom: 14,
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(album['title']?.toString() ?? 'School moment',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Colors.white,
                                fontSize: 18,
                                fontWeight: FontWeight.w800)),
                        const SizedBox(height: 4),
                        Text(
                            '${album['category'] ?? 'School event'} · ${_date(album['eventDate'])} · ${album['mediaCount'] ?? 0} items',
                            style: const TextStyle(
                                color: Colors.white70, fontSize: 12)),
                      ])),
            ])));
  }

  Widget _albumCollection() => _grid
      ? LayoutBuilder(builder: (context, box) {
          final columns = box.maxWidth > 700 ? 3 : 2;
          return GridView.builder(
              shrinkWrap: true,
              physics: const NeverScrollableScrollPhysics(),
              itemCount: _albums.length,
              gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                  crossAxisCount: columns,
                  crossAxisSpacing: 12,
                  mainAxisSpacing: 12,
                  childAspectRatio: .86),
              itemBuilder: (_, i) => _albumCard(_albums[i]));
        })
      : Column(
          children: _albums.map((album) => _albumListTile(album)).toList());

  Widget _mediaStrip(List<dynamic> items, {required bool isVideo}) {
    return SizedBox(
      height: 154,
      child: ListView.separated(
        scrollDirection: Axis.horizontal,
        itemCount: items.length > 12 ? 12 : items.length,
        separatorBuilder: (_, __) => const SizedBox(width: 10),
        itemBuilder: (_, index) {
          final item = Map<String, dynamic>.from(items[index] as Map);
          final album = Map<String, dynamic>.from(item['album'] as Map? ?? {});
          final thumbnail = item['thumbnailUrl']?.toString();
          final url = isVideo ? thumbnail : item['mediaUrl']?.toString();
          return InkWell(
            onTap: () => _open(album),
            borderRadius: BorderRadius.circular(13),
            child: SizedBox(
              width: 168,
              child: ClipRRect(
                borderRadius: BorderRadius.circular(13),
                child: Stack(fit: StackFit.expand, children: [
                  if (isVideo && (thumbnail == null || thumbnail.isEmpty))
                    GalleryVideoPreview(
                        url: item['mediaUrl']?.toString() ?? '')
                  else if (url?.isNotEmpty == true)
                    GalleryImage(url: url!, fit: BoxFit.cover,
                        memCacheWidth: 700, placeholder: _imagePlaceholder())
                  else
                    Container(
                        color: navy,
                        child: Icon(
                            isVideo
                                ? Icons.play_circle_outline_rounded
                                : Icons.photo_outlined,
                            color: Colors.white,
                            size: 40)),
                  if (isVideo)
                    const Center(
                        child: Icon(Icons.play_circle_fill_rounded,
                            color: Colors.white, size: 38)),
                  Positioned.fill(
                    child: Container(
                      decoration: const BoxDecoration(
                        gradient: LinearGradient(
                            begin: Alignment.topCenter,
                            end: Alignment.bottomCenter,
                            colors: [Colors.transparent, Color(0xCC0F172A)]),
                      ),
                    ),
                  ),
                  Positioned(
                    left: 9,
                    right: 9,
                    bottom: 8,
                    child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                              (item['caption']?.toString().trim().isNotEmpty ??
                                      false)
                                  ? item['caption'].toString()
                                  : album['title']?.toString() ?? 'Gallery',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12)),
                          Text(album['category']?.toString() ?? 'School memory',
                              style: const TextStyle(
                                  color: Colors.white70, fontSize: 10)),
                        ]),
                  ),
                ]),
              ),
            ),
          );
        },
      ),
    );
  }

  Widget _mediaEmpty(String text, IconData icon) => Container(
        height: 96,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(14),
          border: Border.all(color: const Color(0xFFE6EAF0)),
        ),
        child: Row(children: [
          Icon(icon, color: const Color(0xFF94A3B8), size: 30),
          const SizedBox(width: 12),
          Expanded(
            child: Text(text,
                style: const TextStyle(
                    color: Color(0xFF64748B), fontWeight: FontWeight.w600)),
          ),
        ]),
      );

  Widget _albumCard(dynamic raw) {
    final album = Map<String, dynamic>.from(raw as Map);
    final cover = album['coverImageUrl']?.toString();
    final videoCover = album['coverVideoUrl']?.toString();
    return InkWell(
        onTap: () => _open(album),
        borderRadius: BorderRadius.circular(16),
        child: Container(
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(16),
                border: Border.all(color: const Color(0xFFE6EAF0)),
                boxShadow: [
                  BoxShadow(
                      color: Colors.black.withOpacity(.035),
                      blurRadius: 8,
                      offset: const Offset(0, 3))
                ]),
            child:
                Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              Expanded(
                  child: Stack(children: [
                ClipRRect(
                    borderRadius:
                        const BorderRadius.vertical(top: Radius.circular(16)),
                    child: SizedBox(
                        width: double.infinity,
                        child: cover != null && cover.isNotEmpty
                            ? GalleryImage(url: cover, fit: BoxFit.cover,
                                placeholder: _imagePlaceholder())
                            : videoCover?.isNotEmpty == true
                                ? GalleryVideoPreview(url: videoCover!)
                                : _imagePlaceholder())),
                Positioned(
                    top: 9,
                    left: 9,
                    child: _badge(album['category']?.toString() ?? 'Gallery')),
                if ((album['approvalStatus']?.toString() ?? '') == 'PENDING' &&
                    _admin)
                  const Positioned(
                      top: 8,
                      right: 8,
                      child: Icon(Icons.pending_rounded,
                          color: Colors.orange, size: 23))
              ])),
              Padding(
                  padding: const EdgeInsets.fromLTRB(11, 9, 11, 10),
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(album['title']?.toString() ?? '',
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(
                                color: Color(0xFF172033),
                                fontWeight: FontWeight.w800,
                                fontSize: 14)),
                        const SizedBox(height: 4),
                        Text(
                            '${_date(album['eventDate'])} · ${album['mediaCount'] ?? 0} items',
                            style: const TextStyle(
                                color: Color(0xFF64748B), fontSize: 11)),
                        if ((album['createdBy']?['name']?.toString() ?? '')
                            .isNotEmpty)
                          Text('By ${album['createdBy']['name']}',
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  color: Color(0xFF64748B), fontSize: 10))
                      ])),
            ])));
  }

  Widget _albumListTile(dynamic raw) {
    final a = Map<String, dynamic>.from(raw as Map);
    final cover = a['coverImageUrl']?.toString();
    final videoCover = a['coverVideoUrl']?.toString();
    return Card(
        color: Colors.white,
        elevation: 0,
        margin: const EdgeInsets.only(bottom: 10),
        shape: RoundedRectangleBorder(
            borderRadius: BorderRadius.circular(15),
            side: const BorderSide(color: Color(0xFFE6EAF0))),
        child: ListTile(
            onTap: () => _open(a),
            leading: ClipRRect(
                borderRadius: BorderRadius.circular(10),
                child: SizedBox(
                    width: 58,
                    height: 58,
                    child: cover?.isNotEmpty == true
                        ? GalleryImage(url: cover!, fit: BoxFit.cover,
                            placeholder: _imagePlaceholder())
                        : videoCover?.isNotEmpty == true
                            ? GalleryVideoPreview(url: videoCover!)
                            : _imagePlaceholder())),
            title: Text(a['title']?.toString() ?? '',
                style: const TextStyle(fontWeight: FontWeight.w700)),
            subtitle: Text(
                '${a['category']} · ${_date(a['eventDate'])} · ${a['mediaCount'] ?? 0} items'),
            trailing: const Icon(Icons.chevron_right_rounded)));
  }

  Widget _badge(String value) => Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
      decoration: BoxDecoration(
          color: navy.withOpacity(.88),
          borderRadius: BorderRadius.circular(20)),
      child: Text(value,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: const TextStyle(
              color: Colors.white, fontSize: 9, fontWeight: FontWeight.w700)));
  Widget _imagePlaceholder() => Container(
      color: const Color(0xFFE9EEF5),
      child: const Center(
          child:
              Icon(Icons.photo_outlined, color: Color(0xFF94A3B8), size: 36)));
  String _date(dynamic raw) {
    final date = DateTime.tryParse(raw?.toString() ?? '');
    return date == null
        ? 'Date not set'
        : DateFormat('d MMM yyyy').format(date);
  }

  void _open(Map<String, dynamic> album) =>
      context.push('/gallery/${album['id']}?role=${widget.role}');

  Future<void> _chooseDateRange() async {
    final now = DateTime.now();
    final range = await showDateRangePicker(
        context: context,
        firstDate: DateTime(1990),
        lastDate: DateTime(now.year + 2),
        initialDateRange: _fromDate == null || _toDate == null
            ? null
            : DateTimeRange(start: _fromDate!, end: _toDate!),
        builder: (context, child) => Theme(
            data: Theme.of(context)
                .copyWith(colorScheme: const ColorScheme.light(primary: navy)),
            child: child!));
    if (range != null) {
      setState(() {
        _fromDate = range.start;
        _toDate = range.end;
      });
      _load();
    }
  }

  Widget _emptyState() => Container(
      margin: const EdgeInsets.only(top: 16),
      padding: const EdgeInsets.all(28),
      decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(18),
          border: Border.all(color: const Color(0xFFE6EAF0))),
      child: Column(children: [
        const Icon(Icons.photo_library_outlined,
            size: 48, color: Color(0xFF94A3B8)),
        const SizedBox(height: 10),
        const Text('No gallery moments yet',
            style: TextStyle(
                color: Color(0xFF172033),
                fontSize: 16,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 5),
        Text(
            _canUpload
                ? 'Create an album and add the first school memories.'
                : 'Published school photos and videos will appear here.',
            textAlign: TextAlign.center,
            style: const TextStyle(color: Color(0xFF64748B))),
        if (_canUpload) ...[
          const SizedBox(height: 13),
          FilledButton.icon(
              style: FilledButton.styleFrom(
                  backgroundColor: navy, foregroundColor: Colors.white),
              onPressed: () =>
                  context.push('/gallery/upload?role=${widget.role}'),
              icon: const Icon(Icons.add),
              label: const Text('Create album'))
        ]
      ]));
  Widget _errorState() => Center(
      child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: [
            const Icon(Icons.cloud_off_outlined,
                size: 48, color: Color(0xFF64748B)),
            const SizedBox(height: 12),
            Text(_error ?? 'Could not load Gallery.',
                textAlign: TextAlign.center),
            const SizedBox(height: 12),
            FilledButton(
                onPressed: () => _load(),
                style: FilledButton.styleFrom(backgroundColor: navy),
                child: const Text('Retry'))
          ])));

  Future<void> _showPending() async {
    try {
      final response = await _dio.get('/gallery/albums', queryParameters: {
        'page': 1,
        'pageSize': 100,
        'approvalStatus': 'PENDING'
      });
      if (!mounted) return;
      final pending = List<dynamic>.from(response.data['items'] as List? ?? []);
      showModalBottomSheet<void>(
          context: context,
          isScrollControlled: true,
          builder: (ctx) => SafeArea(
              child: SizedBox(
                  height: MediaQuery.sizeOf(ctx).height * .72,
                  child: ListView(padding: const EdgeInsets.all(16), children: [
                    const Text('Albums awaiting review',
                        style: TextStyle(
                            fontSize: 19, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    if (pending.isEmpty)
                      const Text('There are no pending albums.')
                    else
                      ...pending.map((a) => ListTile(
                          title: Text(a['title']?.toString() ?? ''),
                          subtitle: Text(
                              '${a['createdBy']?['name'] ?? 'Teacher'} · ${a['category']}'),
                          trailing: const Icon(Icons.chevron_right),
                          onTap: () {
                            Navigator.pop(ctx);
                            _open(Map<String, dynamic>.from(a as Map));
                          }))
                  ]))));
    } on DioException catch (error) {
      if (mounted)
        ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(DioClient.handleError(error).toString())));
    }
  }
}
