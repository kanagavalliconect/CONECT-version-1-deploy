import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../attendance/data/attendance_models.dart';
import '../../../attendance/presentation/attendance_providers.dart';

class AttendanceSettingsPage extends ConsumerStatefulWidget {
  final String? collegeId;
  const AttendanceSettingsPage({super.key, this.collegeId});

  @override
  ConsumerState<AttendanceSettingsPage> createState() => _AttendanceSettingsPageState();
}

class _AttendanceSettingsPageState extends ConsumerState<AttendanceSettingsPage> {
  static const _maroon = AppColors.primary;

  bool _loading = true;
  bool _saving = false;

  int _modeIndex = 0; // 0=Daily, 1=Period-wise, 2=Hybrid
  int _periodsPerDay = 7;
  int _minEligibility = 75;
  int _earlyWarning = 80;
  int _graceMins = 10;
  String _lateRule = '3 Lates = 1 Period Absent';
  bool _odAsPresent = true;
  bool _autoSmsAbsence = true;
  String _smsTiming = 'immediate'; // immediate | endOfDay | nextMorning

  static const List<String> _modes = ['Daily', 'Period-wise', 'Hybrid'];
  static const List<String> _lateRules = [
    '1 Late = 1 Period Absent',
    '2 Lates = 1 Period Absent',
    '3 Lates = 1 Period Absent',
    'No conversion',
  ];
  static const List<String> _smsTimings = [
    'Immediate',
    'End of Day',
    'Next Morning',
  ];

  String get _smsTimingLabel {
    switch (_smsTiming) {
      case 'immediate':
        return 'Immediate';
      case 'endofday':
        return 'End of Day';
      case 'nextmorning':
        return 'Next Morning';
      default:
        return _smsTiming;
    }
  }

  String get _college =>
      widget.collegeId ?? ref.read(authProvider).user?.collegeId ?? '';

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    final cid = _college;
    if (cid.isEmpty) {
      setState(() => _loading = false);
      _toast('No college context', AppColors.danger);
      return;
    }
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final s = await repo.getSettings(cid);
      if (!mounted) return;
      setState(() {
        _modeIndex = _modeIndexFor(s.mode);
        _periodsPerDay = s.periodsPerDay;
        _minEligibility = s.minEligibility;
        _earlyWarning = s.earlyWarning;
        _graceMins = s.graceMins;
        _lateRule = s.lateRule;
        _odAsPresent = s.odAsPresent;
        _autoSmsAbsence = s.autoSmsAbsence;
        _smsTiming = s.smsTiming ?? 'immediate';
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _loading = false);
      _toast('Failed: $e', AppColors.danger);
    }
  }

  int _modeIndexFor(String mode) {
    switch (mode.toUpperCase()) {
      case 'PERIOD':
        return 1;
      case 'HYBRID':
        return 2;
      default:
        return 0;
    }
  }

  String _modeString() {
    switch (_modeIndex) {
      case 1:
        return 'PERIOD';
      case 2:
        return 'HYBRID';
      default:
        return 'DAILY';
    }
  }

  Future<void> _saveAll() async {
    final cid = _college;
    if (cid.isEmpty) {
      _toast('No college context', AppColors.danger);
      return;
    }
    setState(() => _saving = true);
    try {
      final repo = ref.read(attendanceRepositoryProvider);
      final settings = AttendanceSettingsModel(
        mode: _modeString(),
        periodsPerDay: _periodsPerDay,
        minEligibility: _minEligibility,
        earlyWarning: _earlyWarning,
        graceMins: _graceMins,
        lateRule: _lateRule,
        odAsPresent: _odAsPresent,
        autoSmsAbsence: _autoSmsAbsence,
        smsTiming: _smsTiming,
      );
      await repo.saveSettings(collegeId: cid, settings: settings);
      _toast('Attendance settings saved successfully!', const Color(0xFF2E9E5B));
    } catch (e) {
      _toast('Failed: $e', AppColors.danger);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  void _toast(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating, margin: const EdgeInsets.all(16)),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F4F5),
      body: SafeArea(
        child: _loading
            ? const Center(child: CircularProgressIndicator())
            : Stack(
                children: [
                  Column(
                    children: [
                      _appBar(),
                      Expanded(
                        child: ListView(
                          padding: EdgeInsets.fromLTRB(
                            16, 16, 16, 16 + MediaQuery.of(context).padding.bottom,
                          ),
                          children: [
                            _cardMode(),
                            const SizedBox(height: 14),
                            _cardEligibility(),
                            const SizedBox(height: 14),
                            _cardLateGrace(),
                            const SizedBox(height: 14),
                            _cardPermissions(),
                          ],
                        ),
                      ),
                    ],
                  ),
                  _saveButton(),
                ],
              ),
      ),
    );
  }

  Widget _appBar() {
    return Container(
      padding: EdgeInsets.only(top: MediaQuery.of(context).padding.top + 8, bottom: 12),
      decoration: const BoxDecoration(color: _maroon),
      child: Row(
        children: [
          IconButton(
            icon: const Icon(Icons.arrow_back_ios_rounded, color: Colors.white, size: 18),
            onPressed: () => Navigator.pop(context),
          ),
          const Expanded(
            child: Text('Attendance Settings', textAlign: TextAlign.center,
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 18, letterSpacing: -0.3)),
          ),
          const SizedBox(width: 40),
        ],
      ),
    );
  }

  Widget _card({required String title, required Widget child}) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        boxShadow: [BoxShadow(color: _maroon.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, 4))],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15, color: Color(0xFF1F2937), letterSpacing: -0.2)),
          const SizedBox(height: 14),
          child,
        ],
      ),
    );
  }

  Widget _cardMode() {
    return _card(
      title: 'Attendance Mode',
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(4),
            decoration: BoxDecoration(color: const Color(0xFFF6F4F5), borderRadius: BorderRadius.circular(10)),
            child: Row(
              children: _modes.asMap().entries.map((e) {
                final active = _modeIndex == e.key;
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _modeIndex = e.key),
                    child: Container(
                      padding: const EdgeInsets.symmetric(vertical: 9),
                      margin: const EdgeInsets.symmetric(horizontal: 2),
                      decoration: BoxDecoration(
                        color: active ? _maroon : Colors.transparent,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(e.value, textAlign: TextAlign.center,
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: active ? Colors.white : const Color(0xFF6B7280))),
                    ),
                  ),
                );
              }).toList(),
            ),
          ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(color: const Color(0xFFF6F4F5), borderRadius: BorderRadius.circular(10)),
            child: Row(
              children: [
                Text('Periods / Day: $_periodsPerDay', style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: Color(0xFF1F2937))),
                const Spacer(),
                _stepperBtn(Icons.remove_rounded, () { if (_periodsPerDay > 1) setState(() => _periodsPerDay--); }),
                const SizedBox(width: 8),
                _stepperBtn(Icons.add_rounded, () { if (_periodsPerDay < 12) setState(() => _periodsPerDay++); }),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _stepperBtn(IconData icon, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        width: 30,
        height: 30,
        decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle,
            boxShadow: [BoxShadow(color: _maroon.withOpacity(0.10), blurRadius: 6, offset: const Offset(0, 2))]),
        child: Icon(icon, size: 16, color: _maroon),
      ),
    );
  }

  Widget _cardEligibility() {
    return _card(
      title: 'Minimum Eligibility',
      child: Column(
        children: [
          _settingRow(
            label: 'Minimum Exam Eligibility',
            pillText: '$_minEligibility%',
            pillBg: const Color(0xFFF3E8EC),
            pillFg: _maroon,
            onTap: () => _editPercent('Minimum Exam Eligibility', _minEligibility, (v) => setState(() => _minEligibility = v)),
          ),
          const Divider(height: 16, color: Color(0xFFF3F4F6)),
          _settingRow(
            label: 'Early Shortage Warning',
            pillText: '< $_earlyWarning%',
            pillBg: const Color(0xFFFEF3C7),
            pillFg: const Color(0xFFD97706),
            onTap: () => _editPercent('Early Shortage Warning', _earlyWarning, (v) => setState(() => _earlyWarning = v)),
          ),
        ],
      ),
    );
  }

  Widget _cardLateGrace() {
    return _card(
      title: 'Late & Grace Time',
      child: Column(
        children: [
          _settingRow(
            label: 'Student Grace Period',
            pillText: '$_graceMins mins',
            pillBg: const Color(0xFFF3F4F6),
            pillFg: const Color(0xFF24151B),
            onTap: _editGrace,
          ),
          const Divider(height: 16, color: Color(0xFFF3F4F6)),
          _settingRow(
            label: 'Late Conversion Rule',
            pillText: _lateRule,
            pillBg: const Color(0xFFF3F4F6),
            pillFg: const Color(0xFF24151B),
            onTap: _editLateRule,
          ),
        ],
      ),
    );
  }

  Widget _cardPermissions() {
    return _card(
      title: 'Permissions & Alerts',
      child: Column(
        children: [
          _toggleRow(label: 'Count On-Duty (OD) as Present', value: _odAsPresent, onChanged: (v) => setState(() => _odAsPresent = v)),
          const Divider(height: 16, color: Color(0xFFF3F4F6)),
          _toggleRow(label: 'Auto-SMS Parent on Daily Student Absence', value: _autoSmsAbsence, onChanged: (v) => setState(() => _autoSmsAbsence = v)),
          const Divider(height: 16, color: Color(0xFFF3F4F6)),
          _settingRow(
            label: 'Parent SMS Timing',
            pillText: _smsTimingLabel,
            pillBg: const Color(0xFFF3F4F6),
            pillFg: const Color(0xFF24151B),
            onTap: _editSmsTiming,
          ),
        ],
      ),
    );
  }

  void _editSmsTiming() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Parent SMS Timing', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF1F2937))),
              ),
              ..._smsTimings.map(
                (opt) => ListTile(
                  title: Text(opt, style: const TextStyle(fontSize: 14, color: Color(0xFF1F2937))),
                  trailing: _smsTiming == opt.toLowerCase().replaceAll(' ', '') ? const Icon(Icons.check_circle_rounded, color: _maroon) : null,
                  onTap: () {
                    setState(() => _smsTiming = opt.toLowerCase().replaceAll(' ', ''));
                    Navigator.pop(ctx);
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }

  Widget _toggleRow({required String label, required bool value, required ValueChanged<bool> onChanged}) {
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF374151), height: 1.4))),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: () => onChanged(!value),
          child: AnimatedContainer(
            duration: const Duration(milliseconds: 200),
            width: 52,
            height: 30,
            padding: const EdgeInsets.symmetric(horizontal: 3, vertical: 3),
            decoration: BoxDecoration(color: value ? _maroon : const Color(0xFFD1D5DB), borderRadius: BorderRadius.circular(15)),
            child: AnimatedAlign(
              duration: const Duration(milliseconds: 200),
              alignment: value ? Alignment.centerRight : Alignment.centerLeft,
              child: Container(
                width: 24,
                height: 24,
                decoration: BoxDecoration(color: Colors.white, shape: BoxShape.circle,
                    boxShadow: [BoxShadow(color: const Color(0xFF000000).withOpacity(0.1), blurRadius: 3, offset: const Offset(0, 1))]),
              ),
            ),
          ),
        ),
      ],
    );
  }

  Widget _settingRow({required String label, required String pillText, required Color pillBg, required Color pillFg, required VoidCallback onTap}) {
    return Row(
      children: [
        Expanded(child: Text(label, style: const TextStyle(fontSize: 12.5, fontWeight: FontWeight.w600, color: Color(0xFF374151)))),
        const SizedBox(width: 10),
        GestureDetector(
          onTap: onTap,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
            decoration: BoxDecoration(color: pillBg, borderRadius: BorderRadius.circular(10)),
            child: Text(pillText, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: pillFg)),
          ),
        ),
      ],
    );
  }

  Widget _saveButton() {
    return Align(
      alignment: Alignment.bottomCenter,
      child: Container(
        padding: EdgeInsets.fromLTRB(16, 10, 16, 10 + MediaQuery.of(context).padding.bottom),
        decoration: BoxDecoration(
          color: const Color(0xFFF6F4F5).withOpacity(0.95),
          boxShadow: [BoxShadow(color: _maroon.withOpacity(0.06), blurRadius: 14, offset: const Offset(0, -4))],
        ),
        child: SizedBox(
          width: double.infinity,
          height: 50,
          child: ElevatedButton(
            onPressed: _saving ? null : _saveAll,
            style: ElevatedButton.styleFrom(
              backgroundColor: _maroon,
              elevation: 0,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            ),
            child: _saving
                ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                : const Text('Save All Settings', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w800, fontSize: 15, letterSpacing: 0.2)),
          ),
        ),
      ),
    );
  }

  void _editPercent(String label, int current, ValueChanged<int> onSave) {
    final controller = TextEditingController(text: current.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: Text(label, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _maroon)),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: '%', border: OutlineInputBorder(), hintText: 'Enter percentage'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Color(0xFF9C8A90)))),
          ElevatedButton(
            onPressed: () {
              onSave(int.tryParse(controller.text.trim()) ?? current);
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: _maroon, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const Text('Save', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _editGrace() {
    final controller = TextEditingController(text: _graceMins.toString());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text('Student Grace Period', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: _maroon)),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'mins', border: OutlineInputBorder(), hintText: 'Enter minutes'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel', style: TextStyle(color: Color(0xFF9C8A90)))),
          ElevatedButton(
            onPressed: () {
              setState(() => _graceMins = int.tryParse(controller.text.trim()) ?? _graceMins);
              Navigator.pop(ctx);
            },
            style: ElevatedButton.styleFrom(backgroundColor: _maroon, elevation: 0, shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(10))),
            child: const Text('Save', style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700)),
          ),
        ],
      ),
    );
  }

  void _editLateRule() {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.white,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (ctx) {
        return SafeArea(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Padding(
                padding: EdgeInsets.all(16),
                child: Text('Late Conversion Rule', style: TextStyle(fontWeight: FontWeight.w800, fontSize: 16, color: Color(0xFF1F2937))),
              ),
              ..._lateRules.map(
                (opt) => ListTile(
                  title: Text(opt, style: const TextStyle(fontSize: 14, color: Color(0xFF1F2937))),
                  trailing: _lateRule == opt ? const Icon(Icons.check_circle_rounded, color: _maroon) : null,
                  onTap: () {
                    setState(() => _lateRule = opt);
                    Navigator.pop(ctx);
                  },
                ),
              ),
              const SizedBox(height: 8),
            ],
          ),
        );
      },
    );
  }
}
