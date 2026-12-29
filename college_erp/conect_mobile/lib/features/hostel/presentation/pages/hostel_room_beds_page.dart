import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

class HostelRoomBedsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  final String hostelId;
  final String roomId;
  final String roomNumber;
  const HostelRoomBedsPage({
    super.key,
    this.collegeId,
    required this.hostelId,
    required this.roomId,
    required this.roomNumber,
  });

  @override
  ConsumerState<HostelRoomBedsPage> createState() => _HostelRoomBedsPageState();
}

class _HostelRoomBedsPageState extends ConsumerState<HostelRoomBedsPage> {
  Future<void> _createBed() async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: Container(
          padding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: AppColors.primary.withOpacity(0.12),
                child: const Icon(Icons.bed_rounded, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              const Text('Add Bed',
                  style: TextStyle(
                      fontSize: 18,
                      fontWeight: FontWeight.w800,
                      color: AppColors.textPrimary)),
              const SizedBox(height: 16),
              HTextField(
                controller: controller,
                label: 'Bed Number',
                hint: 'e.g. 101A',
              ),
              const SizedBox(height: 20),
              Row(children: [
                Expanded(
                  child: HPrimaryButton(
                    text: 'Cancel',
                    onPressed: () => Navigator.pop(context),
                    color: AppColors.textMuted,
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: HPrimaryButton(
                    text: 'Add',
                    onPressed: () =>
                        Navigator.pop(context, controller.text.trim()),
                  ),
                ),
              ]),
            ],
          ),
        ),
      ),
    );
    if (result == null || result.isEmpty) return;
    try {
      await ref.read(hostelBedsProvider(widget.roomId).notifier).create(
            bedNumber: result,
            overrideCollegeId: widget.collegeId,
          );
      if (mounted) _snack('Bed added');
    } catch (e) {
      if (mounted) _snack('Error: $e');
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  double get _width => math.min(MediaQuery.of(context).size.width, 600.0);

  // Draws on the mockup's 1024 px canvas, then scales to the screen.
  Widget _fit(Widget child) => Center(
        child: SizedBox(
          width: _width,
          child: FittedBox(
            fit: BoxFit.fitWidth,
            child: SizedBox(
              width: 1024,
              child: MediaQuery(
                data: MediaQuery.of(context)
                    .copyWith(textScaler: TextScaler.noScaling),
                child: child,
              ),
            ),
          ),
        ),
      );

  Text _t(String v, double size,
          [Color c = AppColors.textPrimary, FontWeight w = FontWeight.w600]) =>
      Text(v,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: size, color: c, fontWeight: w, height: 1.2));

  Color _tint(Color c, [double o = 0.1]) =>
      Color.alphaBlend(c.withOpacity(o), AppColors.surface);

  BoxDecoration _box(Color color) => BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: AppColors.border),
      );

  @override
  Widget build(BuildContext context) {
    final bedsAsync = ref.watch(hostelBedsProvider(widget.roomId));
    // Shown in the header only; falls back if the list is not available.
    final matches = ref
        .watch(hostelsProvider)
        .value
        ?.where((h) => h.id.toString() == widget.hostelId);
    final hostelName =
        matches == null || matches.isEmpty ? 'Hostel' : matches.first.name;
    final bottom = MediaQuery.of(context).padding.bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: Scaffold(
        backgroundColor: AppColors.background,
        body: Column(children: [
          _fit(_header(hostelName)),
          Expanded(
            child: bedsAsync.when(
              loading: () => const Center(
                  child: CircularProgressIndicator(color: AppColors.primary)),
              error: (e, _) => Center(
                child: HErrorState(
                  message: e.toString().replaceAll('Exception: ', ''),
                  onRetry: () => ref
                      .read(hostelBedsProvider(widget.roomId).notifier)
                      .load(overrideCollegeId: widget.collegeId),
                ),
              ),
              data: (beds) => Stack(children: [
                Positioned(
                    left: 0, right: 0, bottom: 0, child: _fit(_bottomArt())),
                ListView(
                  padding: EdgeInsets.only(bottom: _width * .18 + bottom),
                  children: [
                    _fit(Padding(
                      padding: const EdgeInsets.fromLTRB(33, 16, 30, 24),
                      child: Column(children: [
                        _roomCard(hostelName),
                        const SizedBox(height: 30),
                        _stats(beds),
                        const SizedBox(height: 26),
                        if (beds.isEmpty) _empty(),
                        if (beds.isNotEmpty) _listHeader(beds.length),
                      ]),
                    )),
                    for (final b in beds) _fit(_bedCard(b)),
                  ],
                ),
              ]),
            ),
          ),
        ]),
      ),
    );
  }

  Widget _header(String hostelName) {
    final top = MediaQuery.of(context).padding.top * 1024 / _width;
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        height: top + 140,
        padding: EdgeInsets.fromLTRB(28, top, 28, 20),
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        child: Row(children: [
          IconButton(
            iconSize: 52,
            color: Colors.white,
            icon: const Icon(Icons.arrow_back_rounded),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const SizedBox(width: 45),
          const Icon(Icons.bed_rounded, size: 88, color: Colors.white),
          const SizedBox(width: 32),
          Expanded(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t('Room ${widget.roomNumber} - Beds', 40, Colors.white,
                    FontWeight.w800),
                _t(hostelName, 26, Colors.white),
              ],
            ),
          ),
          IconButton(
            iconSize: 52,
            color: Colors.white,
            style: IconButton.styleFrom(
              backgroundColor: Colors.white12,
              side: const BorderSide(color: Colors.white38, width: 2),
            ),
            icon: const Icon(Icons.add_rounded),
            onPressed: _createBed,
          ),
        ]),
      ),
    );
  }

  Widget _roomCard(String hostelName) {
    Widget info(IconData icon, String label, String value) => Expanded(
          child: Row(children: [
            const SizedBox(width: 34),
            Icon(icon, size: 70, color: AppColors.primary),
            const SizedBox(width: 26),
            Expanded(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _t(label, 24),
                  FittedBox(
                      fit: BoxFit.scaleDown,
                      child: _t(
                          value, 40, AppColors.primary, FontWeight.w800)),
                ],
              ),
            ),
          ]),
        );
    Widget line() => Container(
        width: 2, height: 112, color: AppColors.primary.withOpacity(.3));

    return Container(
      height: 166,
      decoration: _box(_tint(AppColors.primary)),
      child: Row(children: [
        Container(
          width: 270,
          height: double.infinity,
          margin: const EdgeInsets.all(6),
          decoration: BoxDecoration(
            gradient: AppColors.primaryGradient,
            borderRadius: BorderRadius.circular(24),
          ),
          child: const Icon(Icons.meeting_room_rounded,
              size: 104, color: Colors.white),
        ),
        const SizedBox(width: 14),
        line(),
        info(Icons.bed_rounded, 'Room Number', widget.roomNumber),
        line(),
        info(Icons.apartment_rounded, 'Hostel', hostelName),
      ]),
    );
  }

  Widget _stats(List<HostelBed> beds) {
    final occupied = beds.where((b) => b.isOccupied).length;
    Widget stat(int n, String label, IconData icon, Color c) => Expanded(
          child: Container(
            height: 132,
            padding: const EdgeInsets.symmetric(horizontal: 30),
            decoration: _box(_tint(c, .08)),
            child: Row(children: [
              Icon(icon, size: 68, color: c),
              const SizedBox(width: 36),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _t('$n', 46, c, FontWeight.w800),
                    _t(label, 23, AppColors.textMuted),
                  ],
                ),
              ),
            ]),
          ),
        );

    return Row(children: [
      stat(beds.length, 'Total Beds', Icons.bed_rounded, AppColors.primary),
      const SizedBox(width: 38),
      stat(beds.length - occupied, 'Available', Icons.check_circle_rounded,
          AppColors.success),
      const SizedBox(width: 38),
      stat(occupied, 'Occupied', Icons.person_rounded, AppColors.primary),
    ]);
  }

  Widget _listHeader(int count) => Container(
        height: 86,
        padding: const EdgeInsets.symmetric(horizontal: 34),
        decoration: const BoxDecoration(
          gradient: AppColors.primaryGradient,
          borderRadius: BorderRadius.vertical(top: Radius.circular(28)),
        ),
        child: Row(children: [
          const Icon(Icons.view_list_rounded, size: 56, color: Colors.white),
          const SizedBox(width: 24),
          Expanded(
              child: _t('Beds in Room ${widget.roomNumber}', 32, Colors.white,
                  FontWeight.w800)),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 8),
            decoration: BoxDecoration(
                color: _tint(AppColors.primary),
                borderRadius: BorderRadius.circular(30)),
            child: _t('$count ${count == 1 ? 'Bed' : 'Beds'}', 23,
                AppColors.primary, FontWeight.w800),
          ),
        ]),
      );

  Widget _bedCard(HostelBed b) {
    final c = b.isOccupied ? AppColors.primary : AppColors.success;
    final icon =
        b.isOccupied ? Icons.person_rounded : Icons.check_circle_rounded;
    return Container(
      height: 144,
      margin: const EdgeInsets.fromLTRB(38, 0, 34, 14),
      padding: const EdgeInsets.symmetric(horizontal: 20),
      decoration: _box(AppColors.surface),
      child: Row(children: [
        Container(
          width: 160,
          height: 110,
          alignment: Alignment.center,
          padding: const EdgeInsets.all(8),
          decoration: _box(_tint(c)),
          child: FittedBox(
              fit: BoxFit.scaleDown,
              child: _t(b.bedNumber, 38, c, FontWeight.w800)),
        ),
        const SizedBox(width: 32),
        Container(width: 2, height: 106, color: AppColors.border),
        const SizedBox(width: 36),
        Expanded(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 20, vertical: 7),
                decoration: BoxDecoration(
                    color: _tint(c), borderRadius: BorderRadius.circular(30)),
                child: Row(mainAxisSize: MainAxisSize.min, children: [
                  Icon(icon, size: 38, color: c),
                  const SizedBox(width: 12),
                  _t(b.isOccupied ? 'Occupied' : 'Available', 26, c,
                      FontWeight.w800),
                ]),
              ),
              const SizedBox(height: 8),
              if (b.studentName != null)
                _t('Student: ${b.studentName}', 26, AppColors.textMuted)
              else if (!b.isOccupied)
                _t('Vacant Bed', 26, AppColors.textMuted),
            ],
          ),
        ),
        CircleAvatar(
          radius: 45,
          backgroundColor: _tint(c),
          child: Icon(b.isOccupied ? Icons.person_rounded : Icons.bed_rounded,
              size: 54, color: c),
        ),
      ]),
    );
  }

  Widget _empty() => Container(
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 30),
        decoration: _box(AppColors.surface),
        child: Column(children: [
          Badge(
            largeSize: 40,
            backgroundColor: AppColors.primary,
            label: const Icon(Icons.add_rounded, size: 30, color: Colors.white),
            child: CircleAvatar(
              radius: 84,
              backgroundColor: _tint(AppColors.primary),
              child: const Icon(Icons.bed_rounded,
                  size: 112, color: AppColors.primary),
            ),
          ),
          const SizedBox(height: 16),
          _t('No beds yet', 34, AppColors.primary, FontWeight.w800),
          _t('Add your first bed to this room', 29, AppColors.textMuted),
          const SizedBox(height: 18),
          FilledButton.icon(
            onPressed: _createBed,
            style: FilledButton.styleFrom(
              backgroundColor: AppColors.primary,
              foregroundColor: Colors.white,
              minimumSize: const Size(234, 66),
              shape: const StadiumBorder(),
            ),
            icon: const Icon(Icons.add_rounded, size: 40),
            label: _t('Add Bed', 27, Colors.white, FontWeight.w800),
          ),
        ]),
      );

  Widget _bottomArt() => SizedBox(
        height: 180,
        child: Stack(fit: StackFit.expand, children: [
          Align(
            alignment: const Alignment(-.8, -.2),
            child: Row(mainAxisSize: MainAxisSize.min, children: [
              for (final icon in const [
                Icons.park_rounded,
                Icons.apartment_rounded,
                Icons.location_city_rounded,
                Icons.apartment_rounded,
                Icons.park_rounded,
              ])
                Icon(icon,
                    size: 108, color: AppColors.primary.withOpacity(.12)),
            ]),
          ),
          Align(
            alignment: Alignment.bottomCenter,
            child: ClipPath(
              clipper: _FooterClipper(),
              child: const SizedBox(
                width: 1024,
                height: 100,
                child: DecoratedBox(
                    decoration:
                        BoxDecoration(gradient: AppColors.primaryGradient)),
              ),
            ),
          ),
        ]),
      );
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - 22)
    ..quadraticBezierTo(s.width * .45, s.height + 10, s.width * .75, s.height - 8)
    ..quadraticBezierTo(s.width * .9, s.height - 18, s.width, s.height - 48)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _FooterClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 20)
    ..cubicTo(s.width * .3, 110, s.width * .7, 90, s.width, 0)
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}