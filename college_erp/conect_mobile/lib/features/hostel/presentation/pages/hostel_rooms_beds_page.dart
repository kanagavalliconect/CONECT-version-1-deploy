import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';
import '../widgets/hostel_premium_widgets.dart';

class HostelRoomsBedsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  final String hostelId;
  final String hostelName;
  const HostelRoomsBedsPage({
    super.key,
    this.collegeId,
    required this.hostelId,
    required this.hostelName,
  });

  @override
  ConsumerState<HostelRoomsBedsPage> createState() => _HostelRoomsBedsPageState();
}

class _HostelRoomsBedsPageState extends ConsumerState<HostelRoomsBedsPage> {
  final _roomNumCtrl = TextEditingController();
  final _floorCtrl = TextEditingController();
  final _capacityCtrl = TextEditingController();
  bool _creatingRoom = false;

  // View-only state
  final _formKey = GlobalKey();
  final _roomFocus = FocusNode();
  String _query = '';

  @override
  void dispose() {
    _roomNumCtrl.dispose();
    _floorCtrl.dispose();
    _capacityCtrl.dispose();
    _roomFocus.dispose();
    super.dispose();
  }

  Future<void> _createRoom() async {
    if (_roomNumCtrl.text.isEmpty || _floorCtrl.text.isEmpty || _capacityCtrl.text.isEmpty) {
      _snack('All fields required');
      return;
    }
    setState(() => _creatingRoom = true);
    try {
      await ref.read(hostelRoomsProvider(widget.hostelId).notifier).create(
        roomNumber: _roomNumCtrl.text.trim(),
        floor: int.tryParse(_floorCtrl.text.trim()) ?? 0,
        capacity: int.tryParse(_capacityCtrl.text.trim()) ?? 0,
        overrideCollegeId: widget.collegeId,
      );
      if (mounted) {
        _roomNumCtrl.clear();
        _floorCtrl.clear();
        _capacityCtrl.clear();
        _snack('Room created');
      }
    } catch (e) {
      _snack('Error: $e');
    } finally {
      if (mounted) setState(() => _creatingRoom = false);
    }
  }

  Future<void> _createBed(String roomId) async {
    final controller = TextEditingController();
    final result = await showDialog<String>(
      context: context,
      builder: (_) => Dialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        child: SingleChildScrollView(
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
      await ref.read(hostelBedsProvider(roomId).notifier).create(
            bedNumber: result,
            overrideCollegeId: widget.collegeId,
          );
      _snack('Bed added');
    } catch (e) {
      _snack('Error: $e');
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  Text _t(String v, double size,
          [Color c = AppColors.textPrimary, FontWeight w = FontWeight.w600]) =>
      Text(v,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(
              fontSize: size, color: c, fontWeight: w, height: 1.25));

  Color _tint(Color c, [double o = 0.1]) =>
      Color.alphaBlend(c.withOpacity(o), AppColors.surface);

  void _goToForm() {
    final target = _formKey.currentContext;
    if (target != null) {
      Scrollable.ensureVisible(target,
          duration: const Duration(milliseconds: 300));
    }
    _roomFocus.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final roomsAsync = ref.watch(hostelRoomsProvider(widget.hostelId));
    final bottom = MediaQuery.of(context).padding.bottom;

    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(children: [
            _header(),
            Expanded(
              child: Stack(children: [
                Positioned(left: 0, right: 0, bottom: 0, child: _bottomArt()),
                SingleChildScrollView(
                  padding: EdgeInsets.fromLTRB(12, 8, 12, 72 + bottom),
                  child: Center(
                    child: ConstrainedBox(
                      constraints: const BoxConstraints(maxWidth: 600),
                      child: Column(children: [
                        if (roomsAsync.hasValue) ...[
                          _overview(roomsAsync.value!),
                          const SizedBox(height: 12),
                        ],
                        KeyedSubtree(key: _formKey, child: _addRoomForm()),
                        const SizedBox(height: 14),
                        roomsAsync.when(
                          loading: () => const Padding(
                            padding: EdgeInsets.all(32),
                            child: CircularProgressIndicator(
                                color: AppColors.primary),
                          ),
                          error: (e, _) => HErrorState(
                            message:
                                e.toString().replaceAll('Exception: ', ''),
                            onRetry: () => ref
                                .read(hostelRoomsProvider(widget.hostelId)
                                    .notifier)
                                .load(overrideCollegeId: widget.collegeId),
                          ),
                          data: (rooms) => _rooms(rooms),
                        ),
                      ]),
                    ),
                  ),
                ),
              ]),
            ),
          ]),
        ),
      ),
    );
  }

  Widget _header() {
    return ClipPath(
      clipper: _WaveClipper(),
      child: Container(
        decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
        padding: EdgeInsets.fromLTRB(
            4, MediaQuery.of(context).padding.top + 8, 12, 22),
        child: Row(children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
            onPressed: () => Navigator.of(context).maybePop(),
          ),
          const Icon(Icons.apartment_rounded, size: 34, color: Colors.white),
          const SizedBox(width: 10),
          Container(width: 1, height: 34, color: Colors.white38),
          const SizedBox(width: 10),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t(widget.hostelName, 18, Colors.white, FontWeight.w800),
                _t('Rooms & Beds', 12, Colors.white),
              ],
            ),
          ),
          const SizedBox(width: 8),
          _button('Add Room', Icons.add_rounded, _goToForm,
              color: Colors.white12, border: Colors.white38),
        ]),
      ),
    );
  }

  Widget _button(String label, IconData icon, VoidCallback? onTap,
      {Color color = AppColors.primary,
      Color text = Colors.white,
      Color? border}) {
    final radius = BorderRadius.circular(12);
    return Material(
      color: color,
      shape: RoundedRectangleBorder(
          borderRadius: radius, side: BorderSide(color: border ?? color)),
      child: InkWell(
        borderRadius: radius,
        onTap: onTap,
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          child: Row(
              mainAxisSize: MainAxisSize.min,
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(icon, size: 18, color: text),
                const SizedBox(width: 6),
                _t(label, 13, text, FontWeight.w800),
              ]),
        ),
      ),
    );
  }

  Widget _panel(Widget child) => Container(
        width: double.infinity,
        clipBehavior: Clip.antiAlias,
        decoration: BoxDecoration(
          color: AppColors.surface,
          borderRadius: BorderRadius.circular(16),
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withOpacity(.10),
                blurRadius: 12,
                offset: const Offset(0, 4)),
          ],
        ),
        child: child,
      );

  Widget _tab(String title, IconData icon, double width) => ClipPath(
        clipper: _TabClipper(),
        child: Container(
          width: width,
          height: 40,
          padding: const EdgeInsets.only(left: 14),
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          child: Row(children: [
            Icon(icon, size: 20, color: Colors.white),
            const SizedBox(width: 10),
            _t(title, 14, Colors.white, FontWeight.w800),
          ]),
        ),
      );

  Widget _pill(String label, IconData icon, Color color) => Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
            color: _tint(color, .14),
            borderRadius: BorderRadius.circular(20)),
        child: Row(mainAxisSize: MainAxisSize.min, children: [
          Icon(icon, size: 15, color: color),
          const SizedBox(width: 5),
          Flexible(child: _t(label, 11, color, FontWeight.w800)),
        ]),
      );

  Widget _overview(List<HostelRoom> rooms) {
    final beds = rooms.fold<int>(0, (sum, r) => sum + r.capacity);
    final occupied = rooms.fold<int>(0, (sum, r) => sum + r.occupiedBeds);
    final rate = beds > 0 ? occupied / beds * 100 : 0.0;
    final status = beds == 0
        ? 'No beds recorded'
        : rate >= 75
            ? 'High occupancy'
            : rate >= 40
                ? 'Moderate occupancy'
                : 'Low occupancy';

    Widget stat(int n, String label, IconData icon) => Expanded(
          child: Row(children: [
            CircleAvatar(
              radius: 18,
              backgroundColor: _tint(AppColors.primary),
              child: Icon(icon, size: 20, color: AppColors.primary),
            ),
            const SizedBox(width: 6),
            Expanded(
              child: FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _t('$n', 18, AppColors.primary, FontWeight.w800),
                    _t(label, 11),
                  ],
                ),
              ),
            ),
          ]),
        );

    return _panel(Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      _tab('Rooms Overview', Icons.bar_chart_rounded, 200),
      Padding(
        padding: const EdgeInsets.all(12),
        child: Column(children: [
          Row(children: [
            stat(rooms.length, 'Total Rooms', Icons.door_front_door_rounded),
            stat(beds, 'Total Beds', Icons.bed_rounded),
            stat(occupied, 'Occupied Beds', Icons.groups_rounded),
          ]),
          const SizedBox(height: 12),
          Row(children: [
            Expanded(
              child: LinearProgressIndicator(
                value: (rate / 100).clamp(0.0, 1.0).toDouble(),
                minHeight: 10,
                borderRadius: BorderRadius.circular(5),
                color: AppColors.primary,
                backgroundColor: AppColors.border,
              ),
            ),
            const SizedBox(width: 10),
            _t('${rate.toStringAsFixed(1)}%', 13, AppColors.primary,
                FontWeight.w800),
          ]),
          const SizedBox(height: 8),
          _pill(status, Icons.check_circle_rounded, AppColors.primary),
        ]),
      ),
    ]));
  }

  InputDecoration _input(String hint, IconData icon) {
    OutlineInputBorder border(Color c) => OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: BorderSide(color: c),
        );
    return InputDecoration(
      hintText: hint,
      hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
      prefixIcon: Icon(icon, size: 18, color: AppColors.textMuted),
      prefixIconConstraints: const BoxConstraints(minWidth: 32),
      isDense: true,
      filled: true,
      fillColor: AppColors.surface,
      contentPadding: const EdgeInsets.symmetric(vertical: 11),
      border: border(AppColors.border),
      enabledBorder: border(AppColors.border),
      focusedBorder: border(AppColors.primary),
    );
  }

  Widget _field(String label, String hint, IconData icon,
          TextEditingController controller,
          {bool number = false, FocusNode? focus}) =>
      Expanded(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _t(label, 12, AppColors.textPrimary, FontWeight.w700),
          const SizedBox(height: 4),
          TextField(
            controller: controller,
            focusNode: focus,
            keyboardType: number ? TextInputType.number : TextInputType.text,
            style: const TextStyle(fontSize: 14),
            decoration: _input(hint, icon),
          ),
        ]),
      );

  Widget _addRoomForm() => _panel(
        Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          _tab('Add Room', Icons.add_circle_rounded, 260),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(children: [
              Row(children: [
                _field('Room Number', 'e.g. 101', Icons.bed_rounded,
                    _roomNumCtrl,
                    focus: _roomFocus),
                const SizedBox(width: 8),
                _field('Floor', 'e.g. 1', Icons.layers_rounded, _floorCtrl,
                    number: true),
                const SizedBox(width: 8),
                _field('Capacity', 'e.g. 4', Icons.groups_rounded,
                    _capacityCtrl,
                    number: true),
              ]),
              const SizedBox(height: 12),
              SizedBox(
                width: double.infinity,
                child: _button(
                    _creatingRoom ? 'Creating...' : 'Create Room',
                    Icons.add_rounded,
                    _creatingRoom ? null : _createRoom),
              ),
            ]),
          ),
        ]),
      );

  Widget _rooms(List<HostelRoom> rooms) {
    if (rooms.isEmpty) {
      return HEmptyState(
        icon: Icons.meeting_room_rounded,
        title: 'No rooms yet',
        message: 'Add your first room to get started',
        action: HPrimaryButton(
          text: 'Add Room',
          onPressed: _goToForm,
          icon: Icons.add_rounded,
        ),
      );
    }
    final q = _query.trim().toLowerCase();
    final shown = rooms
        .where((r) => '${r.roomNumber}'.toLowerCase().contains(q))
        .toList();

    return Column(children: [
      Row(children: [
        _tab('Rooms (${rooms.length})', Icons.bed_rounded, 170),
        const SizedBox(width: 8),
        Expanded(
          child: TextFormField(
            initialValue: _query,
            onChanged: (v) => setState(() => _query = v),
            style: const TextStyle(fontSize: 14),
            decoration: _input('Search rooms...', Icons.search_rounded),
          ),
        ),
      ]),
      const SizedBox(height: 10),
      for (final r in shown) _roomCard(r),
      if (shown.isEmpty) _t('No matching rooms', 13, AppColors.textMuted),
    ]);
  }

  Widget _roomCard(HostelRoom r) {
    final free = math.max(0, r.capacity - r.occupiedBeds);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: _panel(Padding(
        padding: const EdgeInsets.all(12),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Container(
              width: 84,
              height: 88,
              decoration: BoxDecoration(
                gradient: AppColors.primaryGradient,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Icon(Icons.meeting_room_rounded,
                  size: 46, color: Colors.white),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(children: [
                      Expanded(
                          child: _t('Room ${r.roomNumber}', 16,
                              AppColors.primary, FontWeight.w800)),
                      _pill(hStatusLabel(r.status), Icons.info_rounded,
                          hStatusColor(r.status)),
                    ]),
                    const SizedBox(height: 4),
                    _t('Floor: ${r.floor}', 12),
                    const SizedBox(height: 8),
                    Wrap(spacing: 6, runSpacing: 6, children: [
                      _pill('${r.occupiedBeds} Occupied', Icons.bed_rounded,
                          AppColors.primary),
                      _pill('$free Available', Icons.bed_rounded,
                          AppColors.success),
                    ]),
                  ]),
            ),
          ]),
          const SizedBox(height: 10),
          Row(children: [
            Expanded(
              child: _button(
                  'View Beds',
                  Icons.bed_rounded,
                  () => context.push(
                      '/college/${widget.collegeId ?? ''}/hostel/${widget.hostelId}/room/${r.id}/beds'),
                  color: AppColors.surface,
                  text: AppColors.primary,
                  border: AppColors.primary),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: _button(
                  'Add Bed', Icons.add_rounded, () => _createBed(r.id)),
            ),
          ]),
          if (r.beds.isNotEmpty) ...[
            const SizedBox(height: 10),
            Wrap(
                spacing: 6,
                runSpacing: 6,
                children: r.beds.map(_bedChip).toList()),
          ],
        ]),
      )),
    );
  }

  Widget _bedChip(HostelBed b) => _pill(
        b.studentName == null
            ? b.bedNumber
            : '${b.bedNumber}  ${b.studentName}',
        b.isOccupied ? Icons.person_rounded : Icons.check_circle_rounded,
        b.isOccupied ? AppColors.primary : AppColors.success,
      );

  Widget _bottomArt() {
    final inset = MediaQuery.of(context).padding.bottom;
    return IgnorePointer(
      child: Column(mainAxisSize: MainAxisSize.min, children: [
        Row(mainAxisAlignment: MainAxisAlignment.center, children: [
          for (final icon in const [
            Icons.park_rounded,
            Icons.apartment_rounded,
            Icons.location_city_rounded,
            Icons.apartment_rounded,
            Icons.park_rounded,
          ])
            Icon(icon, size: 36, color: AppColors.primary.withOpacity(.12)),
        ]),
        ClipPath(
          clipper: _FooterClipper(),
          child: Container(
            height: 34 + inset,
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
          ),
        ),
      ]),
    );
  }
}

class _WaveClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(0, s.height - 8)
    ..quadraticBezierTo(s.width * .45, s.height + 4, s.width * .75, s.height - 3)
    ..quadraticBezierTo(s.width * .9, s.height - 7, s.width, s.height - 18)
    ..lineTo(s.width, 0)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _FooterClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..moveTo(0, 8)
    ..cubicTo(s.width * .3, 40, s.width * .7, 34, s.width, 0)
    ..lineTo(s.width, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}

class _TabClipper extends CustomClipper<Path> {
  @override
  Path getClip(Size s) => Path()
    ..lineTo(s.width, 0)
    ..quadraticBezierTo(s.width - 14, s.height, s.width - 40, s.height)
    ..lineTo(0, s.height)
    ..close();

  @override
  bool shouldReclip(covariant CustomClipper<Path> oldClipper) => false;
}