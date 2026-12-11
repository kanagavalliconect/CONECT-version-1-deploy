import 'dart:convert';
import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../features/auth/presentation/providers/auth_provider.dart';
import '../../../../shared/widgets/cached_image.dart';
import '../../data/college_api.dart';

// ─────────────────────────────────────────────────────────────
// MODELS
// ─────────────────────────────────────────────────────────────

class CollegeAdmin {
  final String id;
  final String name;
  final String email;
  final String role;
  final String? avatarUrl;
  final DateTime createdAt;

  CollegeAdmin({
    required this.id,
    required this.name,
    required this.email,
    required this.role,
    this.avatarUrl,
    required this.createdAt,
  });

  factory CollegeAdmin.fromJson(Map<String, dynamic> json) => CollegeAdmin(
        id: json['id']?.toString() ?? '',
        name: json['name']?.toString() ?? '',
        email: json['email']?.toString() ?? '',
        role: json['role']?.toString() ?? 'COLLEGE_ADMIN',
        avatarUrl: json['avatarUrl']?.toString(),
        createdAt: DateTime.parse(json['createdAt'].toString()),
      );
}

class CollegeDetailPage extends ConsumerStatefulWidget {
  final String collegeId;
  const CollegeDetailPage({super.key, required this.collegeId});

  @override
  ConsumerState<CollegeDetailPage> createState() => _CollegeDetailPageState();
}

class _CollegeDetailPageState extends ConsumerState<CollegeDetailPage> {
  bool _loading = true;
  String? _error;
  Map<String, dynamic>? _detail;
  int _tabIndex = 0;

  // Same neutral background + ink palette, primary accent from AppColors.
  static const Color _pageBg = Color(0xFFF2F4F8);
  static const Color _surface = Colors.white;
  static const Color _ink = Color(0xFF172033);
  static const Color _muted = Color(0xFF788397);
  static const Color _line = Color(0xFFE8ECF2);

  static const double _bannerHeight = 180;
  static const double _avatarSize = 92;
  static const double _avatarRing = 4;
  // half of the logo circle sits on the banner, half on the white area
  static const double _avatarOverlap = (_avatarSize + _avatarRing * 2) / 2; // 50

  @override
  void initState() {
    super.initState();
    _load();
  }

  // ══════════════════════════════════════════════════════
  // DATA (unchanged)
  // ══════════════════════════════════════════════════════

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final detail = await CollegeApi.instance.detail(widget.collegeId);
      if (!mounted) return;
      setState(() {
        _detail = detail as Map<String, dynamic>;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  String get _name => _detail?['name']?.toString() ?? 'College';
  String get _status => (_detail?['status']?.toString() ?? 'PENDING').toUpperCase();
  String _value(dynamic value, [String fallback = '—']) {
    final text = value?.toString().trim() ?? '';
    return text.isEmpty ? fallback : text;
  }

  Uint8List? _decodeBase64Image(String? dataUrl) {
    if (dataUrl == null || dataUrl.isEmpty || !dataUrl.startsWith('data:')) return null;
    try {
      final parts = dataUrl.split(',');
      if (parts.length < 2) return null;
      return base64Decode(parts[1]);
    } catch (_) {
      return null;
    }
  }

  // ══════════════════════════════════════════════════════
  // IMAGE HELPERS
  // ══════════════════════════════════════════════════════

  Widget _networkOrBase64Image(
    String? source, {
    required double width,
    required double height,
    BoxFit fit = BoxFit.cover,
    Widget? fallback,
  }) {
    final value = source ?? '';
    if (value.startsWith('http')) {
      return CachedImage(
        value,
        width: width,
        height: height,
        fit: fit,
        errorBuilder: (_, __, ___) => fallback ?? _imageFallback(),
      );
    }
    final bytes = _decodeBase64Image(value);
    if (bytes != null) {
      return Image.memory(bytes, width: width, height: height, fit: fit);
    }
    return fallback ?? _imageFallback();
  }

  Widget _imageFallback() => Container(
        color: const Color(0xFFE8ECF3),
        alignment: Alignment.center,
        child: Icon(Icons.account_balance_rounded, color: AppColors.primary.withOpacity(.65), size: 34),
      );

  Widget _avatar(String? source, {double size = 88, IconData icon = Icons.account_balance_rounded}) {
    return ClipOval(
      child: _networkOrBase64Image(
        source,
        width: size,
        height: size,
        fallback: Container(
          width: size,
          height: size,
          color: const Color(0xFFE8ECF3),
          alignment: Alignment.center,
          child: Icon(icon, size: size * .42, color: AppColors.primary),
        ),
      ),
    );
  }

  Color get _primaryDark => Color.lerp(AppColors.primary, Colors.black, .35)!;

  LinearGradient get _brandGradient => LinearGradient(
        begin: Alignment.topLeft,
        end: Alignment.bottomRight,
        colors: [AppColors.primary, _primaryDark],
      );

  Widget _bannerFallback() {
    return Container(
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [AppColors.primary, AppColors.primary.withOpacity(.72), const Color(0xFF273B65)],
        ),
      ),
      child: Stack(children: [
        Positioned(right: -24, top: -30, child: Icon(Icons.account_balance_rounded, size: 230, color: Colors.white.withOpacity(.08))),
        Positioned(left: -30, bottom: -50, child: Container(height: 150, width: 150, decoration: BoxDecoration(color: Colors.white.withOpacity(.06), shape: BoxShape.circle))),
      ]),
    );
  }

  // ══════════════════════════════════════════════════════
  // BUILD
  // ══════════════════════════════════════════════════════

  @override
  Widget build(BuildContext context) {
    if (_loading || _error != null) {
      return Scaffold(
        backgroundColor: _pageBg,
        appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
          backgroundColor: AppColors.primary,
          surfaceTintColor: Colors.transparent,
          elevation: 0,
          leading: IconButton(icon: const Icon(Icons.arrow_back_rounded, color: _ink), onPressed: () => context.pop()),
          title: const Text('College', style: TextStyle(color: _ink, fontWeight: FontWeight.w800, fontSize: 16)),
        ),
        body: _buildStateBody(),
      );
    }

    return Scaffold(
      backgroundColor: _pageBg,
      body: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 720),
          child: CustomScrollView(
            slivers: [
              _sliverBanner(),
              SliverToBoxAdapter(child: _profileHeader()),
              SliverPersistentHeader(
                pinned: true,
                delegate: _TabsDelegate(height: 52, child: _tabBar()),
              ),
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 36),
                  child: _tabIndex == 0 ? _overviewTab() : _managementTab(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildStateBody() {
    if (_loading) {
      return Center(child: CircularProgressIndicator(color: AppColors.primary));
    }
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(28),
        child: Column(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            Container(
              height: 76,
              width: 76,
              decoration: BoxDecoration(color: AppColors.danger.withOpacity(.10), shape: BoxShape.circle),
              child: const Icon(Icons.cloud_off_rounded, size: 36, color: AppColors.danger),
            ),
            const SizedBox(height: 16),
            Text(_error!, textAlign: TextAlign.center, style: const TextStyle(color: _muted, height: 1.4)),
            const SizedBox(height: 18),
            FilledButton.icon(
              style: FilledButton.styleFrom(
                backgroundColor: AppColors.primary,
                shape: const StadiumBorder(),
                padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
              ),
              onPressed: _load,
              icon: const Icon(Icons.refresh_rounded, size: 18),
              label: const Text('Try again'),
            ),
          ],
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════
  // COLLAPSING BANNER + LOGO
  // ══════════════════════════════════════════════════════

  Widget _circleBtn(IconData icon, String tip, VoidCallback onTap) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
      child: Material(
        color: Colors.black.withOpacity(.42),
        shape: const CircleBorder(),
        child: InkWell(
          customBorder: const CircleBorder(),
          onTap: onTap,
          child: Tooltip(
            message: tip,
            child: SizedBox(width: 38, height: 38, child: Icon(icon, size: 19, color: Colors.white)),
          ),
        ),
      ),
    );
  }

  Widget _sliverBanner() {
    final banner = _value(_detail?['bannerUrl'], '');
    final logo = _value(_detail?['logoUrl'], '');

    return SliverAppBar(
        foregroundColor: AppColors.textOnPrimary,
      pinned: true,
      expandedHeight: _bannerHeight + _avatarOverlap,
      backgroundColor: AppColors.primary,
      surfaceTintColor: Colors.transparent,
      elevation: 0,
      scrolledUnderElevation: 0,
      leadingWidth: 56,
      leading: _circleBtn(Icons.arrow_back_rounded, 'Back', () => context.pop()),
      actions: [
        _circleBtn(
          Icons.tune_rounded,
          'Manage Modules',
          () => context.push('/admin/colleges/${widget.collegeId}/modules').then((_) => _load()),
        ),
        _circleBtn(Icons.refresh_rounded, 'Refresh', _load),
        const SizedBox(width: 8),
      ],
      flexibleSpace: LayoutBuilder(builder: (ctx, c) {
        final top = MediaQuery.of(ctx).padding.top;
        final maxH = _bannerHeight + _avatarOverlap + top;
        final minH = kToolbarHeight + top;
        final t = ((maxH - c.maxHeight) / (maxH - minH)).clamp(0.0, 1.0);
        // banner leaves room at the bottom for the lower half of the logo
        final bannerBottom = _avatarOverlap * (1 - t);

        return Container(
          color: _surface,
          child: Stack(children: [
            // Banner (fills the full width, cropped with cover)
            Positioned(
              top: 0,
              left: 0,
              right: 0,
              bottom: bannerBottom,
              child: Opacity(
                opacity: 1 - t,
                child: ClipRect(
                  child: Stack(fit: StackFit.expand, children: [
                    _networkOrBase64Image(
                      banner,
                      width: double.infinity,
                      height: double.infinity,
                      fallback: _bannerFallback(),
                    ),
                    DecoratedBox(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topCenter,
                          end: Alignment.bottomCenter,
                          colors: [Colors.black.withOpacity(.30), Colors.transparent, Colors.black.withOpacity(.08)],
                        ),
                      ),
                    ),
                  ]),
                ),
              ),
            ),

            // Logo: half on the banner, half on the white area
            Positioned(
              left: 16,
              bottom: 0,
              child: Opacity(
                opacity: (1 - t * 2).clamp(0.0, 1.0),
                child: Container(
                  padding: const EdgeInsets.all(_avatarRing),
                  decoration: BoxDecoration(
                    color: _surface,
                    shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: Colors.black.withOpacity(.14), blurRadius: 16, offset: const Offset(0, 5))],
                  ),
                  child: _avatar(logo, size: _avatarSize),
                ),
              ),
            ),

            // Title that appears when collapsed
            Positioned(
              left: 64,
              right: 112,
              bottom: 0,
              height: kToolbarHeight,
              child: Align(
                alignment: Alignment.centerLeft,
                child: Opacity(
                  opacity: t,
                  child: Text(
                    _name,
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _ink, fontWeight: FontWeight.w900, fontSize: 16),
                  ),
                ),
              ),
            ),
          ]),
        );
      }),
    );
  }

  // ══════════════════════════════════════════════════════
  // PROFILE HEADER (X / Instagram style)
  // ══════════════════════════════════════════════════════

  Widget _stat(String value, String label) {
    return Text.rich(TextSpan(children: [
      TextSpan(text: value, style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w900, color: _ink)),
      TextSpan(text: ' $label', style: const TextStyle(fontSize: 13.5, color: _muted, fontWeight: FontWeight.w500)),
    ]));
  }

  Widget _metaItem(IconData icon, String text, {bool link = false}) {
    return Row(mainAxisSize: MainAxisSize.min, children: [
      Icon(icon, size: 16, color: _muted),
      const SizedBox(width: 5),
      Flexible(
        child: Text(
          text,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: 13, color: link ? AppColors.primary : _muted, fontWeight: link ? FontWeight.w700 : FontWeight.w500),
        ),
      ),
    ]);
  }

  Widget _profileHeader() {
    final d = _detail ?? {};
    final modules = ((d['modules'] as List?) ?? []).where((m) => m is Map && m['enabled'] == true).length;
    final users = _value(d['_count'] is Map ? d['_count']['users'] : 0, '0');
    final active = _status == 'ACTIVE';
    final code = _value(d['code'], '');
    final handle = code.isEmpty ? '@college' : '@${code.toLowerCase().replaceAll(RegExp(r'\s+'), '')}';
    final desc = _value(d['description'], '');
    final city = _value(d['city'], '');
    final state = _value(d['state'], '');
    final location = [city, state].where((e) => e.isNotEmpty).join(', ');
    final website = _value(d['website'], '').replaceFirst(RegExp(r'^https?://'), '');
    final est = _value(d['establishedYear'], '');
    final affiliated = _value(d['affiliatedUniversity'], '');

    return Container(
      color: _surface,
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 16),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            // Row sits right under the logo's lower half; button is right-aligned
            SizedBox(
              height: 58,
              child: Align(
                alignment: Alignment.centerRight,
                child: FilledButton.icon(
                  onPressed: () => context.push('/admin/colleges/${widget.collegeId}/modules').then((_) => _load()),
                  icon: const Icon(Icons.dashboard_customize_rounded, size: 16),
                  label: const Text('Manage'),
                  style: FilledButton.styleFrom(
                    backgroundColor: AppColors.primary,
                    shape: const StadiumBorder(),
                    padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 11),
                    textStyle: const TextStyle(fontSize: 13, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
            ),

            // Name + verified badge
            Row(children: [
              Flexible(
                child: Text(
                  _name,
                  style: const TextStyle(fontSize: 22, height: 1.15, fontWeight: FontWeight.w900, color: _ink, letterSpacing: -.3),
                ),
              ),
              if (active) ...[
                const SizedBox(width: 6),
                Icon(Icons.verified_rounded, size: 20, color: AppColors.primary),
              ],
            ]),
            const SizedBox(height: 3),
            Row(children: [
              Text(handle, style: const TextStyle(fontSize: 13.5, color: _muted, fontWeight: FontWeight.w500)),
              const SizedBox(width: 8),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: active ? const Color(0xFFE7F8EF) : const Color(0xFFFFF3DF),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Container(width: 6, height: 6, decoration: BoxDecoration(color: active ? const Color(0xFF159957) : const Color(0xFFDA8A18), shape: BoxShape.circle)),
                  const SizedBox(width: 5),
                  Text(_status, style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, color: active ? const Color(0xFF137A49) : const Color(0xFF9B650F))),
                ]),
              ),
            ]),

            if (desc.isNotEmpty) ...[
              const SizedBox(height: 12),
              Text(desc, style: const TextStyle(fontSize: 14, height: 1.5, color: Color(0xFF2B3548))),
            ],

            const SizedBox(height: 12),
            Wrap(spacing: 16, runSpacing: 6, children: [
              _metaItem(Icons.business_rounded, _value(d['type'], 'Institution')),
              if (location.isNotEmpty) _metaItem(Icons.location_on_outlined, location),
              if (website.isNotEmpty) _metaItem(Icons.link_rounded, website, link: true),
              if (est.isNotEmpty) _metaItem(Icons.calendar_today_outlined, 'Established $est'),
              if (affiliated.isNotEmpty) _metaItem(Icons.account_balance_outlined, affiliated),
            ]),

            const SizedBox(height: 14),
            Wrap(spacing: 20, runSpacing: 6, children: [
              _stat(users, 'Users'),
              _stat('$modules', 'Modules'),
              _stat(_value(d['subscriptionPlan'], '—'), 'Plan'),
            ]),
            const SizedBox(height: 18),
          ]),
        ),

        // Story highlights (Instagram style)
        _highlights(),
        const SizedBox(height: 16),
      ]),
    );
  }

  // ── Story highlights
  Widget _highlightItem(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 74,
        margin: const EdgeInsets.only(right: 12),
        child: Column(children: [
          Container(
            padding: const EdgeInsets.all(2.5),
            decoration: BoxDecoration(shape: BoxShape.circle, gradient: _brandGradient),
            child: Container(
              padding: const EdgeInsets.all(3),
              decoration: const BoxDecoration(shape: BoxShape.circle, color: _surface),
              child: Container(
                height: 56,
                width: 56,
                decoration: BoxDecoration(shape: BoxShape.circle, color: AppColors.primary.withOpacity(.09)),
                child: Icon(icon, size: 24, color: AppColors.primary),
              ),
            ),
          ),
          const SizedBox(height: 7),
          Text(label, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 11, fontWeight: FontWeight.w700, color: _ink)),
        ]),
      ),
    );
  }

  Widget _highlights() {
    final d = _detail ?? {};
    return SizedBox(
      height: 96,
      child: ListView(
        scrollDirection: Axis.horizontal,
        padding: const EdgeInsets.symmetric(horizontal: 16),
        children: [
          _highlightItem(Icons.verified_rounded, 'Accredited', () => _showHighlight('Accreditation', Icons.verified_rounded, [
                _row('University', _value(d['affiliatedUniversity'])),
                _row('Accreditation', _value(d['accreditation'])),
                _row('Established', _value(d['establishedYear'])),
                _row('Type', _value(d['type'])),
              ])),
          _highlightItem(Icons.calendar_month_rounded, 'Academic', () => _showHighlight('Academic year', Icons.calendar_month_rounded, [
                _row('Academic year', _value(d['academicYear'])),
                _row('Semester system', _value(d['semesterSystem'])),
              ])),
          _highlightItem(Icons.menu_book_rounded, 'Programs', () => _showHighlight('Programs', Icons.menu_book_rounded, [
                _chipsRow('Departments', d['departments']),
                _chipsRow('Courses', d['courses']),
                _chipsRow('UG programs', d['ugPrograms']),
                _chipsRow('PG programs', d['pgPrograms']),
                _chipsRow('PhD programs', d['phdPrograms']),
              ])),
          _highlightItem(Icons.location_on_rounded, 'Campus', () => _showHighlight('Campus location', Icons.location_on_rounded, [
                _row('Address', _value(d['addressLine1'])),
                _row('Area', _value(d['addressLine2'])),
                _row('City', _value(d['city'])),
                _row('District', _value(d['district'])),
                _row('State', _value(d['state'])),
                _row('Pincode', _value(d['pincode'])),
              ])),
          _highlightItem(Icons.contact_phone_rounded, 'Contact', () => _showHighlight('Contact', Icons.contact_phone_rounded, [
                _row('Website', _value(d['website'])),
                _row('Email', _value(d['email'])),
                _row('Phone', _value(d['phone'])),
                _row('Alt phone', _value(d['altPhone'])),
              ])),
        ],
      ),
    );
  }

  void _showHighlight(String title, IconData icon, List<Widget> rows) {
    showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (ctx) => ConstrainedBox(
        constraints: BoxConstraints(maxHeight: MediaQuery.of(ctx).size.height * .78),
        child: Container(
          margin: const EdgeInsets.fromLTRB(10, 0, 10, 10),
          padding: const EdgeInsets.fromLTRB(20, 12, 20, 8),
          decoration: BoxDecoration(color: _surface, borderRadius: BorderRadius.circular(28)),
          child: SafeArea(
            top: false,
            child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
              Center(child: Container(height: 4, width: 42, decoration: BoxDecoration(color: Colors.grey.shade300, borderRadius: BorderRadius.circular(4)))),
              const SizedBox(height: 18),
              Row(children: [
                Container(
                  height: 44,
                  width: 44,
                  decoration: BoxDecoration(borderRadius: BorderRadius.circular(14), gradient: _brandGradient),
                  child: Icon(icon, color: Colors.white, size: 22),
                ),
                const SizedBox(width: 12),
                Expanded(child: Text(title, style: const TextStyle(fontSize: 18, fontWeight: FontWeight.w900, color: _ink))),
                IconButton(onPressed: () => Navigator.pop(ctx), icon: const Icon(Icons.close_rounded, color: _muted)),
              ]),
              const SizedBox(height: 16),
              Flexible(child: SingleChildScrollView(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: rows))),
              const SizedBox(height: 8),
            ]),
          ),
        ),
      ),
    );
  }

  // ══════════════════════════════════════════════════════
  // TABS (sticky)
  // ══════════════════════════════════════════════════════

  Widget _tabBar() {
    const labels = ['Overview', 'People'];
    const icons = [Icons.grid_view_rounded, Icons.groups_rounded];
    return Container(
      decoration: const BoxDecoration(color: _surface, border: Border(bottom: BorderSide(color: _line), top: BorderSide(color: _line))),
      child: Row(
        children: List.generate(labels.length, (i) {
          final active = _tabIndex == i;
          return Expanded(
            child: InkWell(
              onTap: () => setState(() => _tabIndex = i),
              child: Stack(alignment: Alignment.bottomCenter, children: [
                Center(
                  child: Row(mainAxisAlignment: MainAxisAlignment.center, children: [
                    Icon(icons[i], size: 18, color: active ? _ink : _muted),
                    const SizedBox(width: 7),
                    Text(labels[i], style: TextStyle(fontSize: 14, fontWeight: active ? FontWeight.w900 : FontWeight.w600, color: active ? _ink : _muted)),
                  ]),
                ),
                AnimatedContainer(
                  duration: const Duration(milliseconds: 200),
                  height: 4,
                  width: active ? 56 : 0,
                  decoration: BoxDecoration(color: AppColors.primary, borderRadius: const BorderRadius.vertical(top: Radius.circular(4))),
                ),
              ]),
            ),
          );
        }),
      ),
    );
  }

  // ══════════════════════════════════════════════════════
  // SHARED CARD PIECES
  // ══════════════════════════════════════════════════════

  Widget _sectionTitle(String title, {String? subtitle}) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12, top: 4),
      child: Row(children: [
        Container(width: 4, height: subtitle == null ? 18 : 32, decoration: BoxDecoration(color: AppColors.primary, borderRadius: BorderRadius.circular(4))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(title, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w900, color: _ink, letterSpacing: -.2)),
            if (subtitle != null) ...[
              const SizedBox(height: 2),
              Text(subtitle, style: const TextStyle(fontSize: 11.5, color: _muted)),
            ],
          ]),
        ),
      ]),
    );
  }

  Widget _infoCard(String title, List<Widget> rows, {IconData icon = Icons.info_outline_rounded}) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line),
        boxShadow: [BoxShadow(color: const Color(0xFF26334D).withOpacity(.05), blurRadius: 20, offset: const Offset(0, 8))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Row(children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(borderRadius: BorderRadius.circular(11), gradient: _brandGradient),
            child: Icon(icon, size: 17, color: Colors.white),
          ),
          const SizedBox(width: 11),
          Text(title, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w900, color: _ink)),
        ]),
        const SizedBox(height: 16),
        ...rows,
      ]),
    );
  }

  Widget _row(String label, String value) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 11),
      decoration: const BoxDecoration(border: Border(bottom: BorderSide(color: Color(0xFFF0F2F7)))),
      child: Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
        SizedBox(width: 112, child: Text(label, style: const TextStyle(fontSize: 12, color: _muted, fontWeight: FontWeight.w600))),
        Expanded(child: Text(value, style: const TextStyle(fontSize: 13, color: _ink, fontWeight: FontWeight.w700, height: 1.3))),
      ]),
    );
  }

  Widget _chipsRow(String label, dynamic list) {
    final items = (list as List?)?.map((e) => e.toString().trim()).where((e) => e.isNotEmpty).toList() ?? <String>[];
    return Padding(
      padding: const EdgeInsets.only(bottom: 16),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(label, style: const TextStyle(fontSize: 12, color: _muted, fontWeight: FontWeight.w700)),
        const SizedBox(height: 8),
        if (items.isEmpty)
          const Text('—', style: TextStyle(color: _ink, fontWeight: FontWeight.w700))
        else
          Wrap(
            spacing: 7,
            runSpacing: 7,
            children: items
                .map((e) => Container(
                      padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 7),
                      decoration: BoxDecoration(
                        color: AppColors.primary.withOpacity(.08),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(e, style: TextStyle(fontSize: 11.5, fontWeight: FontWeight.w800, color: AppColors.primary)),
                    ))
                .toList(),
          ),
      ]),
    );
  }

  // ══════════════════════════════════════════════════════
  // OVERVIEW TAB
  // ══════════════════════════════════════════════════════

  Widget _factTile(IconData icon, String value, String label, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: _line),
        boxShadow: [BoxShadow(color: const Color(0xFF26334D).withOpacity(.04), blurRadius: 14, offset: const Offset(0, 6))],
      ),
      child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Container(
          padding: const EdgeInsets.all(8),
          decoration: BoxDecoration(color: AppColors.primary.withOpacity(.09), borderRadius: BorderRadius.circular(11)),
          child: Icon(icon, size: 18, color: AppColors.primary),
        ),
        const SizedBox(height: 12),
        Text(value, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w900, color: _ink)),
        const SizedBox(height: 2),
        Text(label, style: const TextStyle(fontSize: 11.5, color: _muted, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _quickFacts() {
    final d = _detail ?? {};
    return LayoutBuilder(builder: (context, box) {
      final w = (box.maxWidth - 12) / 2;
      return Wrap(spacing: 12, runSpacing: 12, children: [
        _factTile(Icons.history_edu_rounded, _value(d['establishedYear']), 'Established', w),
        _factTile(Icons.verified_rounded, _value(d['accreditation']), 'Accreditation', w),
        _factTile(Icons.calendar_month_rounded, _value(d['academicYear']), 'Academic year', w),
        _factTile(Icons.sync_alt_rounded, _value(d['semesterSystem']), 'Semester system', w),
      ]);
    });
  }

  Widget _overviewTab() {
    final d = _detail ?? {};
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('At a glance', subtitle: 'Essential college facts'),
        _quickFacts(),
        const SizedBox(height: 22),
        _sectionTitle('About the institution', subtitle: 'Details and contact'),
        _infoCard('College information', [
          _row('University', _value(d['affiliatedUniversity'])),
          _row('Accreditation', _value(d['accreditation'])),
          _row('Established', _value(d['establishedYear'])),
          _row('Website', _value(d['website'])),
          _row('Email', _value(d['email'])),
          _row('Phone', _value(d['phone'])),
        ], icon: Icons.school_outlined),
        _infoCard('Campus location', [
          _row('Address', _value(d['addressLine1'])),
          _row('Area', _value(d['addressLine2'])),
          _row('City', _value(d['city'])),
          _row('District', _value(d['district'])),
          _row('State', _value(d['state'])),
          _row('Pincode', _value(d['pincode'])),
        ], icon: Icons.location_on_outlined),
        _infoCard('Academic details', [
          _row('Academic year', _value(d['academicYear'])),
          _row('Semester system', _value(d['semesterSystem'])),
          const SizedBox(height: 14),
          _chipsRow('Departments', d['departments']),
          _chipsRow('Courses', d['courses']),
          _chipsRow('UG programs', d['ugPrograms']),
          _chipsRow('PG programs', d['pgPrograms']),
          _chipsRow('PhD programs', d['phdPrograms']),
        ], icon: Icons.menu_book_rounded),
      ],
    );
  }

  // ══════════════════════════════════════════════════════
  // PEOPLE TAB
  // ══════════════════════════════════════════════════════

  Widget _leaderCard(String name, String role, String? photo) {
    return Container(
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(22),
        border: Border.all(color: _line),
        boxShadow: [BoxShadow(color: const Color(0xFF26334D).withOpacity(.05), blurRadius: 18, offset: const Offset(0, 8))],
      ),
      child: Column(children: [
        SizedBox(
          height: 92,
          child: Stack(children: [
            Container(
              height: 58,
              decoration: BoxDecoration(
                gradient: _brandGradient,
                borderRadius: const BorderRadius.vertical(top: Radius.circular(22)),
              ),
            ),
            Positioned.fill(
              top: 20,
              child: Align(
                alignment: Alignment.topCenter,
                child: Container(
                  padding: const EdgeInsets.all(3),
                  decoration: const BoxDecoration(color: _surface, shape: BoxShape.circle),
                  child: _avatar(photo, size: 66, icon: Icons.person_rounded),
                ),
              ),
            ),
          ]),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(10, 2, 10, 16),
          child: Column(children: [
            Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 13.5, fontWeight: FontWeight.w900, color: _ink)),
            const SizedBox(height: 7),
            Container(
              padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 4),
              decoration: BoxDecoration(color: AppColors.primary.withOpacity(.09), borderRadius: BorderRadius.circular(20)),
              child: Text(role.toUpperCase(), style: TextStyle(fontSize: 9.5, fontWeight: FontWeight.w900, letterSpacing: .5, color: AppColors.primary)),
            ),
          ]),
        ),
      ]),
    );
  }

  Widget _emptyState(IconData icon, String text) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 18),
      child: Center(
        child: Column(children: [
          Icon(icon, size: 30, color: Colors.grey.shade400),
          const SizedBox(height: 8),
          Text(text, style: const TextStyle(color: _muted, fontSize: 12.5, fontWeight: FontWeight.w600)),
        ]),
      ),
    );
  }

  Widget _gridPerson(String name, String role, String? photo, double width) {
    return Container(
      width: width,
      padding: const EdgeInsets.fromLTRB(8, 14, 8, 12),
      decoration: BoxDecoration(color: _pageBg, borderRadius: BorderRadius.circular(18)),
      child: Column(children: [
        Container(
          padding: const EdgeInsets.all(2.5),
          decoration: BoxDecoration(shape: BoxShape.circle, gradient: _brandGradient),
          child: Container(
            padding: const EdgeInsets.all(2.5),
            decoration: const BoxDecoration(color: _surface, shape: BoxShape.circle),
            child: _avatar(photo, size: 56, icon: Icons.person_rounded),
          ),
        ),
        const SizedBox(height: 9),
        Text(name, textAlign: TextAlign.center, maxLines: 2, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: _ink)),
        const SizedBox(height: 2),
        Text(role, textAlign: TextAlign.center, maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 10, color: _muted, fontWeight: FontWeight.w600)),
      ]),
    );
  }

  Widget _personTile({
    required String name,
    required String role,
    required String? photo,
    bool last = false,
  }) {
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 12),
      decoration: BoxDecoration(border: last ? null : const Border(bottom: BorderSide(color: Color(0xFFF0F2F7)))),
      child: Row(children: [
        _avatar(photo, size: 46, icon: Icons.person_rounded),
        const SizedBox(width: 12),
        Expanded(
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Text(name, style: const TextStyle(fontSize: 14, fontWeight: FontWeight.w800, color: _ink)),
            const SizedBox(height: 2),
            Text(role, style: const TextStyle(fontSize: 12, color: _muted, fontWeight: FontWeight.w500)),
          ]),
        ),
        Icon(Icons.verified_user_outlined, color: AppColors.primary.withOpacity(.65), size: 18),
      ]),
    );
  }

  Widget _managementTab() {
    final d = _detail ?? {};
    final boardMembers = d['boardMembers'] as List? ?? [];
    final hods = d['hods'] as List? ?? [];
    final user = ref.watch(authProvider).user;
    final isSuperAdmin = user?.role == 'SUPER_ADMIN';

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Campus leadership', subtitle: 'The people guiding the institution'),
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Expanded(child: _leaderCard(_value(d['chairmanName'], 'Chairman not added'), 'Chairman', _value(d['chairmanPhotoUrl'], ''))),
          const SizedBox(width: 12),
          Expanded(child: _leaderCard(_value(d['principalName'], 'Principal not added'), 'Principal', _value(d['principalPhotoUrl'], ''))),
        ]),
        const SizedBox(height: 22),
        _sectionTitle('Board members', subtitle: '${boardMembers.length} members'),
        _infoCard('Governing body', [
          if (boardMembers.isEmpty)
            _emptyState(Icons.groups_2_outlined, 'No board members added yet.')
          else
            LayoutBuilder(builder: (context, box) {
              final cols = box.maxWidth > 520 ? 4 : 3;
              const gap = 10.0;
              final w = (box.maxWidth - gap * (cols - 1)) / cols;
              return Wrap(
                spacing: gap,
                runSpacing: gap,
                children: boardMembers
                    .map((m) => _gridPerson(
                          _value(m['name'], 'Unnamed member'),
                          'Board member',
                          _value(m['photoUrl'], ''),
                          w,
                        ))
                    .toList(),
              );
            }),
        ], icon: Icons.groups_2_outlined),
        const SizedBox(height: 8),
        _sectionTitle('Heads of departments', subtitle: '${hods.length} departments'),
        _infoCard('Department heads', [
          if (hods.isEmpty)
            _emptyState(Icons.account_tree_outlined, 'No HODs added yet.')
          else
            ...List.generate(hods.length, (i) {
              final hod = hods[i];
              return _personTile(
                name: _value(hod['name'], 'Unnamed HOD'),
                role: _value(hod['department'], 'Department not specified'),
                photo: _value(hod['photoUrl'], ''),
                last: i == hods.length - 1,
              );
            }),
        ], icon: Icons.account_tree_outlined),
        const SizedBox(height: 22),
        _sectionTitle('College admins', subtitle: 'System administrators for this college'),
        _infoCard('Administrators', [
          Consumer(
            builder: (context, ref, _) {
              final adminsFuture = CollegeApi.instance.adminsFor(widget.collegeId);
              return FutureBuilder<List<Map<String, dynamic>>>(
                future: adminsFuture,
                builder: (context, snapshot) {
                  if (snapshot.connectionState == ConnectionState.waiting) {
                    return _emptyState(Icons.hourglass_empty, 'Loading admins...');
                  }
                  if (snapshot.hasError) {
                    return _emptyState(Icons.error_outline, 'Failed to load admins: ${snapshot.error}');
                  }
                  final admins = snapshot.data ?? [];
                  if (admins.isEmpty) {
                    return _emptyState(Icons.admin_panel_settings_outlined, 'No admins found for this college');
                  }
                  return Column(
                    children: admins.map((adminMap) {
                      final admin = CollegeAdmin.fromJson(adminMap);
                      final roleColor = switch (admin.role) {
                        'COLLEGE_ADMIN' => AppColors.primary,
                        'COLLEGE_FACULTY' => AppColors.accent,
                        'COLLEGE_STUDENT' => AppColors.success,
                        _ => AppColors.textMuted,
                      };
                      return Container(
                        margin: const EdgeInsets.only(bottom: 8),
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: _pageBg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _line),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 20,
                              backgroundColor: roleColor.withOpacity(0.15),
                              backgroundImage: admin.avatarUrl != null
                                  ? NetworkImage(admin.avatarUrl!)
                                  : null,
                              child: admin.avatarUrl == null
                                  ? Text(
                                      admin.name.isNotEmpty ? admin.name[0].toUpperCase() : '?',
                                      style: TextStyle(
                                        color: roleColor,
                                        fontWeight: FontWeight.w800,
                                        fontSize: 14,
                                      ),
                                    )
                                  : null,
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    admin.name,
                                    style: const TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w800,
                                      color: _ink,
                                    ),
                                  ),
                                  const SizedBox(height: 2),
                                  Text(
                                    admin.email,
                                    style: const TextStyle(
                                      fontSize: 11,
                                      color: _muted,
                                    ),
                                  ),
                                  const SizedBox(height: 4),
                                  Container(
                                    padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                                    decoration: BoxDecoration(
                                      color: roleColor.withOpacity(0.12),
                                      borderRadius: BorderRadius.circular(8),
                                    ),
                                    child: Text(
                                      admin.role.replaceAll('_', ' '),
                                      style: TextStyle(
                                        fontSize: 9,
                                        fontWeight: FontWeight.w700,
                                        color: roleColor,
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            if (isSuperAdmin)
                              TextButton.icon(
                                onPressed: () => _showResetPasswordDialog(admin),
                                icon: const Icon(Icons.lock_reset, size: 16),
                                label: const Text('Reset Password'),
                                style: TextButton.styleFrom(
                                  foregroundColor: AppColors.danger,
                                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 6),
                                  minimumSize: const Size(0, 32),
                                ),
                              ),
                          ],
                        ),
                      );
                    }).toList(),
                  );
                },
              );
            },
          ),
        ], icon: Icons.admin_panel_settings_outlined),
      ],
    );
  }

  Future<void> _showResetPasswordDialog(CollegeAdmin admin) async {
    final TextEditingController passwordController = TextEditingController();
    final TextEditingController confirmController = TextEditingController();
    bool obscurePassword = true;
    bool isLoading = false;

    await showDialog(
      context: context,
      builder: (dialogContext) => StatefulBuilder(
        builder: (context, setState) => AlertDialog(
          title: Text('Reset Password for ${admin.name}'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Admin: ${admin.email}', style: const TextStyle(color: _muted, fontSize: 12)),
              const SizedBox(height: 16),
              TextField(
                controller: passwordController,
                obscureText: obscurePassword,
                decoration: InputDecoration(
                  labelText: 'New Password',
                  hintText: 'Min 6 characters',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(obscurePassword ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => obscurePassword = !obscurePassword),
                  ),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: confirmController,
                obscureText: obscurePassword,
                decoration: InputDecoration(
                  labelText: 'Confirm Password',
                  prefixIcon: const Icon(Icons.lock_outline),
                  suffixIcon: IconButton(
                    icon: Icon(obscurePassword ? Icons.visibility : Icons.visibility_off),
                    onPressed: () => setState(() => obscurePassword = !obscurePassword),
                  ),
                ),
              ),
              if (passwordController.text.isNotEmpty || confirmController.text.isNotEmpty)
                Padding(
                  padding: const EdgeInsets.only(top: 8),
                  child: Text(
                    passwordController.text == confirmController.text
                        ? 'Passwords match ✓'
                        : 'Passwords do not match ✗',
                    style: TextStyle(
                      fontSize: 11,
                      color: passwordController.text == confirmController.text
                          ? AppColors.success
                          : AppColors.danger,
                    ),
                  ),
                ),
            ],
          ),
          actions: [
            TextButton(
              onPressed: isLoading ? null : () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style: FilledButton.styleFrom(backgroundColor: AppColors.danger),
              onPressed: isLoading || passwordController.text.length < 6 || passwordController.text != confirmController.text
                  ? null
                  : () async {
                      setState(() => isLoading = true);
                      try {
                        await CollegeApi.instance.resetAdminPassword(
                          widget.collegeId,
                          adminId: admin.id,
                          newPassword: passwordController.text,
                        );
                        if (mounted) {
                          Navigator.pop(context);
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Password reset for ${admin.name}'),
                              backgroundColor: AppColors.success,
                            ),
                          );
                        }
                      } catch (e) {
                        if (mounted) {
                          ScaffoldMessenger.of(context).showSnackBar(
                            SnackBar(
                              content: Text('Failed: $e'),
                              backgroundColor: AppColors.danger,
                            ),
                          );
                        }
                      } finally {
                        if (mounted) setState(() => isLoading = false);
                      }
                    },
              child: isLoading
                  ? const SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                  : const Text('Reset Password'),
            ),
          ],
        ),
      ),
    );
  }
}

// Sticky tab bar delegate
class _TabsDelegate extends SliverPersistentHeaderDelegate {
  final Widget child;
  final double height;
  _TabsDelegate({required this.child, required this.height});

  @override
  double get minExtent => height;
  @override
  double get maxExtent => height;

  @override
  Widget build(BuildContext context, double shrinkOffset, bool overlapsContent) => child;

  @override
  bool shouldRebuild(covariant _TabsDelegate oldDelegate) => true;
}