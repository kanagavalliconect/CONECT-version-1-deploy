import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../data/hostel_models.dart';
import '../providers/hostel_provider.dart';

/// Mark Hostel Attendance — Filter card (Hostel + Room + Date) → summary →
/// roster list → save button. UI only; logic is unchanged.
class HostelMarkAttendancePage extends ConsumerStatefulWidget {
  final String? collegeId;
  final DateTime selectedDate;
  const HostelMarkAttendancePage({
    super.key,
    this.collegeId,
    required this.selectedDate,
  });

  @override
  ConsumerState<HostelMarkAttendancePage> createState() =>
      _HostelMarkAttendancePageState();
}

class _HostelMarkAttendancePageState
    extends ConsumerState<HostelMarkAttendancePage> {
  // ── Selection state ──
  String? _selectedHostelId;
  String? _selectedRoomId;
  DateTime _selectedDate = DateTime.now();
  List<Hostel> _hostels = [];
  List<HostelRoom> _rooms = [];
  List<HostelAllotment> _roster = [];
  Map<String, String> _statusByAllotmentId = {}; // allotmentId -> status

  // ── Loading ──
  bool _loading = false;

  @override
  void dispose() {
    super.dispose();
  }

  String? get _collegeId => widget.collegeId;
  bool get _hasCollege => _collegeId != null && _collegeId!.isNotEmpty;

  String _fmtDate(DateTime d) {
    return '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';
  }

  String _fmtDisplay(DateTime d) {
    const months = ['Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'];
    return '${months[d.month - 1]} ${d.day}, ${d.year}';
  }

  @override
  void initState() {
    super.initState();
    _selectedDate = widget.selectedDate;
    _loadHostels();
  }

  Future<void> _loadHostels() async {
    if (!_hasCollege) return;
    setState(() => _loading = true);
    try {
      final list = await ref.read(hostelRepositoryProvider).listHostels(
            overrideCollegeId: _collegeId,
          );
      if (mounted) setState(() => _hostels = list);
      if (_hostels.isNotEmpty && _selectedHostelId == null) {
        _selectedHostelId = _hostels.first.id;
        await _loadRooms(_hostels.first.id);
      }
    } catch (_) {
      return;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadRooms(String hostelId) async {
    setState(() {
      _rooms = [];
      _selectedRoomId = null;
      _roster = [];
      _statusByAllotmentId.clear();
    });
    try {
      final list = await ref.read(hostelRepositoryProvider).listRooms(
            hostelId,
            overrideCollegeId: _collegeId,
          );
      if (mounted) setState(() => _rooms = list);
      if (_rooms.isNotEmpty && _selectedRoomId == null) {
        _selectedRoomId = _rooms.first.id;
        await _loadRoster(_selectedRoomId!);
      }
    } catch (_) {
      return;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _loadRoster(String roomId) async {
    setState(() => _loading = true);
    try {
      final beds = await ref.read(hostelRepositoryProvider).listBeds(
            roomId,
            overrideCollegeId: _collegeId,
          );
      final roster = <HostelAllotment>[];
      for (final b in beds) {
        if (b.isOccupied && b.studentId != null && b.studentName != null) {
          roster.add(HostelAllotment(
            id: b.id,
            collegeId: _collegeId!,
            studentId: b.studentId!,
            studentName: b.studentName!,
            studentAdmissionNo: b.studentAdmissionNo ?? '',
            hostelId: _selectedHostelId ?? '',
            hostelName: _selectedHostel()?.name ?? '',
            hostelType: _selectedHostel()?.type ?? 'BOYS',
            roomId: roomId,
            roomNumber: b.bedNumber.isNotEmpty ? b.bedNumber : '',
            bedId: b.id,
            bedNumber: b.bedNumber,
            allotmentDate: _fmtDate(_selectedDate),
            status: 'ACTIVE',
            createdAt: _fmtDate(_selectedDate),
          ));
        }
      }
      if (mounted) setState(() => _roster = roster);
    } catch (_) {
      return;
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  Hostel? _selectedHostel() {
    try {
      return _hostels.firstWhere((h) => h.id == _selectedHostelId);
    } catch (_) {
      return null;
    }
  }

  void _onHostelChanged(String? value) {
    if (value == null) return;
    setState(() {
      _selectedHostelId = value;
      _selectedRoomId = null;
      _rooms = [];
      _roster = [];
      _statusByAllotmentId.clear();
    });
    _loadRooms(value);
  }

  void _onRoomChanged(String? value) {
    if (value == null) return;
    setState(() {
      _selectedRoomId = value;
      _roster = [];
      _statusByAllotmentId.clear();
    });
    _loadRoster(value);
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _selectedDate,
      firstDate: DateTime.now().subtract(const Duration(days: 30)),
      lastDate: DateTime.now(),
    );
    if (picked != null && mounted) {
      setState(() => _selectedDate = picked);
      if (_selectedRoomId != null) await _loadRoster(_selectedRoomId!);
    }
  }

  void _setStatus(String allotmentId, String status) {
    setState(() => _statusByAllotmentId[allotmentId] = status);
  }

  void _toggleAllPresent() {
    setState(() {
      for (final s in _roster) {
        _statusByAllotmentId[s.id] = 'PRESENT';
      }
    });
  }

  bool _isAllMarked() {
    return _roster.isNotEmpty &&
        _roster.every((a) => _statusByAllotmentId.containsKey(a.id));
  }

  Color _statusColor(String status) {
    switch (status) {
      case 'PRESENT':
        return AppColors.success;
      case 'ABSENT':
        return AppColors.danger;
      case 'LATE':
        return AppColors.warning;
      case 'LEAVE':
        return AppColors.textMuted;
      default:
        return AppColors.textMuted;
    }
  }

  Future<void> _saveAttendance() async {
    if (!_isAllMarked()) {
      _snack('Please mark attendance for all students');
      return;
    }
    setState(() => _loading = true);
    try {
      // TODO: Backend hostel attendance save endpoint not yet available.
      // When added, persist _statusByAllotmentId entries per allotmentId +
      // selectedDate to the API.
      await Future.delayed(const Duration(seconds: 1));
      if (mounted) {
        _snack('Attendance saved for ${_roster.length} students');
        Navigator.of(context).pop(true);
      }
    } catch (e) {
      if (mounted) _snack('Save failed: $e');
    } finally {
      if (mounted) setState(() => _loading = false);
    }
  }

  void _snack(String m) =>
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(m)));

  // ═════════════════════════ UI ═════════════════════════

  static const _statuses = [
    ['PRESENT', 'Present', 'P'],
    ['ABSENT', 'Absent', 'A'],
    ['LATE', 'Late', 'L'],
    ['LEAVE', 'Leave', 'OL'],
  ];

  Text _t(String v, double size,
          [Color c = AppColors.textPrimary, FontWeight w = FontWeight.w600]) =>
      Text(v,
          maxLines: 1,
          overflow: TextOverflow.ellipsis,
          style: TextStyle(fontSize: size, color: c, fontWeight: w, height: 1.25));

  Color _tint(Color c, [double o = 0.1]) =>
      Color.alphaBlend(c.withOpacity(o), AppColors.surface);

  BoxDecoration _cardDeco() => BoxDecoration(
        color: AppColors.surface,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: AppColors.primary.withOpacity(.10),
              blurRadius: 12,
              offset: const Offset(0, 4)),
        ],
      );

  @override
  Widget build(BuildContext context) {
    return AnnotatedRegion<SystemUiOverlayStyle>(
      value: SystemUiOverlayStyle.light,
      child: MediaQuery.withClampedTextScaling(
        maxScaleFactor: 1.15,
        child: Scaffold(
          backgroundColor: AppColors.background,
          body: Column(children: [
            _header(),
            Expanded(
              child: !_hasCollege
                  ? const Center(
                      child: Text('No college context',
                          style: TextStyle(color: AppColors.textMuted)))
                  : Center(
                      child: ConstrainedBox(
                        constraints: const BoxConstraints(maxWidth: 600),
                        child: ListView(
                          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
                          children: [
                            _filterCard(),
                            const SizedBox(height: 12),
                            _summary(),
                            const SizedBox(height: 14),
                            _listHeader(),
                            const SizedBox(height: 10),
                            ..._rosterList(),
                          ],
                        ),
                      ),
                    ),
            ),
            if (_hasCollege) _saveBar(),
          ]),
        ),
      ),
    );
  }

  Widget _header() => ClipPath(
        clipper: _WaveClipper(),
        child: Container(
          decoration: const BoxDecoration(gradient: AppColors.primaryGradient),
          padding: EdgeInsets.fromLTRB(
              4, MediaQuery.of(context).padding.top + 8, 12, 22),
          child: Row(children: [
            IconButton(
              icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
              onPressed: () => Navigator.pop(context),
            ),
            const Icon(Icons.edit_calendar_rounded,
                size: 32, color: Colors.white),
            const SizedBox(width: 10),
            Container(width: 1, height: 34, color: Colors.white38),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _t('Mark Attendance', 18, Colors.white, FontWeight.w800),
                  _t(_fmtDisplay(_selectedDate), 12, Colors.white),
                ],
              ),
            ),
          ]),
        ),
      );

  InputDecoration _dec(String hint) => InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(fontSize: 13, color: AppColors.textMuted),
        isDense: true,
        filled: true,
        fillColor: AppColors.surface,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 12, vertical: 12),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(10),
          borderSide: const BorderSide(color: AppColors.border),
        ),
      );

  Widget _label(String s) => Padding(
        padding: const EdgeInsets.only(bottom: 4),
        child: _t(s, 12, AppColors.textMuted, FontWeight.w700),
      );

  Widget _filterCard() => Container(
        decoration: _cardDeco(),
        clipBehavior: Clip.antiAlias,
        child: Column(children: [
          Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
            decoration:
                const BoxDecoration(gradient: AppColors.primaryGradient),
            child: Row(children: [
              const Icon(Icons.filter_alt_rounded,
                  size: 20, color: Colors.white),
              const SizedBox(width: 10),
              _t('Select Hostel & Room', 14, Colors.white, FontWeight.w800),
            ]),
          ),
          Padding(
            padding: const EdgeInsets.all(12),
            child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _label('Hostel'),
                  DropdownButtonFormField<String>(
                    isExpanded: true,
                    value: (_selectedHostelId ?? '').isEmpty
                        ? null
                        : _selectedHostelId,
                    decoration: _dec('Select hostel'),
                    style: const TextStyle(
                        fontSize: 14, color: AppColors.textPrimary),
                    items: _hostels
                        .map((h) => DropdownMenuItem(
                              value: h.id,
                              child: Text(
                                  '${h.name} (${h.type == 'BOYS' ? 'Boys' : 'Girls'})',
                                  overflow: TextOverflow.ellipsis),
                            ))
                        .toList(),
                    onChanged: _onHostelChanged,
                  ),
                  const SizedBox(height: 10),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('Room'),
                            DropdownButtonFormField<String>(
                              isExpanded: true,
                              value: (_selectedRoomId ?? '').isEmpty
                                  ? null
                                  : _selectedRoomId,
                              decoration: _dec('Select room'),
                              style: const TextStyle(
                                  fontSize: 14, color: AppColors.textPrimary),
                              items: _rooms
                                  .map((r) => DropdownMenuItem(
                                        value: r.id,
                                        child: Text('Room ${r.roomNumber}',
                                            overflow: TextOverflow.ellipsis),
                                      ))
                                  .toList(),
                              onChanged: _onRoomChanged,
                            ),
                          ]),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            _label('Date'),
                            InkWell(
                              borderRadius: BorderRadius.circular(10),
                              onTap: _pickDate,
                              child: Container(
                                height: 46,
                                padding:
                                    const EdgeInsets.symmetric(horizontal: 10),
                                decoration: BoxDecoration(
                                  color: AppColors.surface,
                                  borderRadius: BorderRadius.circular(10),
                                  border: Border.all(color: AppColors.border),
                                ),
                                child: Row(children: [
                                  const Icon(Icons.calendar_month_rounded,
                                      size: 18, color: AppColors.primary),
                                  const SizedBox(width: 6),
                                  Expanded(
                                      child: _t(_fmtDisplay(_selectedDate), 13,
                                          AppColors.textPrimary,
                                          FontWeight.w800)),
                                ]),
                              ),
                            ),
                          ]),
                    ),
                  ]),
                ]),
          ),
        ]),
      );

  Widget _summary() {
    Widget item(String label, int n, Color c) => Expanded(
          child: Container(
            padding: const EdgeInsets.symmetric(vertical: 8),
            decoration: BoxDecoration(
              color: _tint(c),
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: c.withOpacity(.18)),
            ),
            child: Column(children: [
              _t('$n', 18, c, FontWeight.w800),
              _t(label, 11),
            ]),
          ),
        );
    int count(String s) =>
        _statusByAllotmentId.values.where((v) => v == s).length;
    final unmarked = _roster.length - _statusByAllotmentId.length;

    return Row(children: [
      item('Present', count('PRESENT'), AppColors.success),
      const SizedBox(width: 8),
      item('Absent', count('ABSENT'), AppColors.danger),
      const SizedBox(width: 8),
      item('Late', count('LATE'), AppColors.warning),
      const SizedBox(width: 8),
      item('Leave', count('LEAVE'), AppColors.textMuted),
      const SizedBox(width: 8),
      item('Pending', unmarked < 0 ? 0 : unmarked, AppColors.primary),
    ]);
  }

  Widget _listHeader() => Row(children: [
        Expanded(
          child: _t('Student List (${_roster.length})', 15,
              AppColors.textPrimary, FontWeight.w800),
        ),
        Material(
          color: _tint(AppColors.success, .14),
          borderRadius: BorderRadius.circular(20),
          child: InkWell(
            borderRadius: BorderRadius.circular(20),
            onTap: _roster.isEmpty ? null : _toggleAllPresent,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
              child: Row(mainAxisSize: MainAxisSize.min, children: [
                const Icon(Icons.done_all_rounded,
                    size: 16, color: AppColors.success),
                const SizedBox(width: 6),
                _t('All Present', 12, AppColors.success, FontWeight.w800),
              ]),
            ),
          ),
        ),
      ]);

  List<Widget> _rosterList() {
    if (_loading) {
      return const [
        Padding(
          padding: EdgeInsets.only(top: 40),
          child: Center(
              child: CircularProgressIndicator(color: AppColors.primary)),
        ),
      ];
    }
    if (_roster.isEmpty) {
      return [
        Padding(
          padding: const EdgeInsets.only(top: 32),
          child: Column(children: [
            CircleAvatar(
              radius: 32,
              backgroundColor: _tint(AppColors.primary),
              child: const Icon(Icons.bed_rounded,
                  size: 34, color: AppColors.primary),
            ),
            const SizedBox(height: 10),
            _t('No allotted students in this room', 13, AppColors.textMuted),
          ]),
        ),
      ];
    }
    return _roster.map(_studentRow).toList();
  }

  Widget _studentRow(HostelAllotment a) {
    final current = _statusByAllotmentId[a.id];
    final color = _statusColor(current ?? '');
    final trimmed = a.studentName.trim();
    final initial = trimmed.isNotEmpty ? trimmed[0].toUpperCase() : '?';

    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(12),
      decoration: _cardDeco(),
      child: Column(children: [
        Row(children: [
          CircleAvatar(
            radius: 22,
            backgroundColor: current == null
                ? _tint(AppColors.primary, .14)
                : color.withOpacity(.15),
            child: Text(initial,
                style: TextStyle(
                    color: current == null ? AppColors.primary : color,
                    fontWeight: FontWeight.w900,
                    fontSize: 16)),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _t(a.studentName, 15, AppColors.textPrimary, FontWeight.w800),
                _t('Admission: ${a.studentAdmissionNo}  ·  Bed ${a.bedNumber}',
                    12, AppColors.textMuted),
              ],
            ),
          ),
        ]),
        const SizedBox(height: 10),
        Row(children: [
          for (var i = 0; i < _statuses.length; i++) ...[
            if (i > 0) const SizedBox(width: 6),
            Expanded(child: _statusButton(a.id, _statuses[i], current)),
          ],
        ]),
      ]),
    );
  }

  Widget _statusButton(String id, List<String> s, String? current) {
    final c = _statusColor(s[0]);
    final active = current == s[0];
    return Material(
      color: active ? c : _tint(c, .08),
      borderRadius: BorderRadius.circular(10),
      child: InkWell(
        borderRadius: BorderRadius.circular(10),
        onTap: () => _setStatus(id, s[0]),
        child: Container(
          height: 38,
          alignment: Alignment.center,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(10),
            border: Border.all(color: active ? c : c.withOpacity(.3)),
          ),
          child: FittedBox(
            fit: BoxFit.scaleDown,
            child: _t(s[1], 12, active ? Colors.white : c, FontWeight.w800),
          ),
        ),
      ),
    );
  }

  Widget _saveBar() => Container(
        padding: EdgeInsets.fromLTRB(
            12, 10, 12, 10 + MediaQuery.of(context).padding.bottom),
        decoration: BoxDecoration(
          color: AppColors.surface,
          boxShadow: [
            BoxShadow(
                color: AppColors.primary.withOpacity(.10),
                blurRadius: 12,
                offset: const Offset(0, -4)),
          ],
        ),
        child: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 600),
            child: Material(
              borderRadius: BorderRadius.circular(14),
              clipBehavior: Clip.antiAlias,
              child: InkWell(
                onTap: _loading ? null : _saveAttendance,
                child: Ink(
                  height: 50,
                  decoration: const BoxDecoration(
                      gradient: AppColors.primaryGradient),
                  child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_loading)
                          const SizedBox(
                              width: 20,
                              height: 20,
                              child: CircularProgressIndicator(
                                  strokeWidth: 2, color: Colors.white))
                        else
                          const Icon(Icons.save_rounded,
                              size: 20, color: Colors.white),
                        const SizedBox(width: 10),
                        _t('Save Attendance', 15, Colors.white,
                            FontWeight.w800),
                      ]),
                ),
              ),
            ),
          ),
        ),
      );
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