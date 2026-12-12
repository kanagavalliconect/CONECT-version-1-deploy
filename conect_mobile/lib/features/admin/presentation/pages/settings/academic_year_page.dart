import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/theme/theme_tokens.dart';
import '../../providers/settings_provider.dart';

class AcademicYearPage extends ConsumerStatefulWidget {
  const AcademicYearPage({super.key});

  @override
  ConsumerState<AcademicYearPage> createState() => _AcademicYearPageState();
}

class _AcademicYearPageState extends ConsumerState<AcademicYearPage> {
  final _academicYear = TextEditingController();
  DateTime? _sessionStart;
  DateTime? _sessionEnd;
  Set<String> _workingDays = {'Mon', 'Tue', 'Wed', 'Thu', 'Fri'};
  bool _loaded = false;
  bool _saving = false;

  static const _allDays = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];

  @override
  void dispose() {
    _academicYear.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    if (_loaded) return;
    final p = await ref.read(institutionProfileProvider.future);
    _academicYear.text = p.academicYear;
    _sessionStart = p.sessionStartDate != null
        ? DateTime.tryParse(p.sessionStartDate!)
        : null;
    _sessionEnd =
        p.sessionEndDate != null ? DateTime.tryParse(p.sessionEndDate!) : null;
    _workingDays = p.workingDays.toSet();
    _loaded = true;
    if (mounted) setState(() {});
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    try {
      await ref.read(settingsRepositoryProvider).updateAcademicYear(
            academicYear: _academicYear.text.trim(),
            sessionStartDate: _sessionStart,
            sessionEndDate: _sessionEnd,
            workingDays: _workingDays.toList(),
          );
      ref.invalidate(institutionProfileProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Academic year updated âœ“')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$e')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _pickStart() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _sessionStart ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) setState(() => _sessionStart = picked);
  }

  Future<void> _pickEnd() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _sessionEnd ?? DateTime.now(),
      firstDate: DateTime(2020),
      lastDate: DateTime(2030),
    );
    if (picked != null) setState(() => _sessionEnd = picked);
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(institutionProfileProvider);

    return Scaffold(
      backgroundColor: t.background,
      body: async.when(
        loading: () =>
            Center(child: CircularProgressIndicator(color: t.primary)),
        error: (e, _) =>
            Center(child: Text('$e', style: TextStyle(color: t.danger))),
        data: (_) {
          _load();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              TextField(
                controller: _academicYear,
                style: TextStyle(color: t.textPrimary),
                decoration:
                    _inputDecoration(t, 'Academic Year (e.g. 2026-2027)'),
              ),
              const SizedBox(height: 12),
              _dateTile(t, 'Session Start', _sessionStart, _pickStart),
              const SizedBox(height: 12),
              _dateTile(t, 'Session End', _sessionEnd, _pickEnd),
              const SizedBox(height: 20),
              Text('Working Days',
                  style: TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w900,
                      color: t.textMuted,
                      letterSpacing: 0.5)),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _allDays.map((d) {
                  final selected = _workingDays.contains(d);
                  return FilterChip(
                    label: Text(d),
                    selected: selected,
                    selectedColor: t.primary,
                    backgroundColor: t.surface,
                    labelStyle: TextStyle(
                        color: selected ? t.textOnPrimary : t.textPrimary,
                        fontWeight: FontWeight.w700,
                        fontSize: 12),
                    onSelected: (sel) {
                      setState(() {
                        if (sel) {
                          _workingDays.add(d);
                        } else {
                          _workingDays.remove(d);
                        }
                      });
                    },
                  );
                }).toList(),
              ),
              const SizedBox(height: 24),
              SizedBox(
                width: double.infinity,
                child: FilledButton.icon(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: t.primary,
                    foregroundColor: t.textOnPrimary,
                    padding: const EdgeInsets.symmetric(vertical: 14),
                  ),
                  icon: _saving
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                            strokeWidth: 2,
                            color: Colors.white,
                          ),
                        )
                      : const Icon(Icons.save),
                  label: Text(_saving ? 'Saving...' : 'Save Academic Year'),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _dateTile(
      ThemeTokens t, String label, DateTime? date, VoidCallback onTap) {
    return InkWell(
      onTap: onTap,
      borderRadius: BorderRadius.circular(12),
      child: Container(
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border, width: 1.2),
        ),
        child: Row(
          children: [
            Icon(Icons.calendar_month, size: 16, color: t.textMuted),
            const SizedBox(width: 10),
            Text(label, style: TextStyle(color: t.textMuted, fontSize: 13)),
            const Spacer(),
            Text(
              date != null
                  ? '${date.day}/${date.month}/${date.year}'
                  : 'Not set',
              style:
                  TextStyle(color: t.textPrimary, fontWeight: FontWeight.w700),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(ThemeTokens t, String label) {
    return InputDecoration(
      labelText: label,
      labelStyle: TextStyle(color: t.textMuted),
      filled: true,
      fillColor: t.surface,
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.border, width: 1.2),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.border, width: 1.2),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: t.primary, width: 1.8),
      ),
    );
  }
}
