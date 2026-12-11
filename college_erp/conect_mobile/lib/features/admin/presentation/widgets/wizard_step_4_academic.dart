import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../providers/add_institution_provider.dart';
import 'wizard_shared_widgets.dart';

class WizardStep4Academic extends ConsumerStatefulWidget {
  const WizardStep4Academic({super.key});
  @override
  ConsumerState<WizardStep4Academic> createState() =>
      _WizardStep4AcademicState();
}

class _WizardStep4AcademicState
    extends ConsumerState<WizardStep4Academic> {
  late final _year = TextEditingController();
  late final _capacity = TextEditingController();
  late final _staffCapacity = TextEditingController();
  late final _medium = TextEditingController();

  static const _allClasses = [
    'Nursery',
    'LKG',
    'UKG',
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    '10',
    '11',
    '12',
  ];
  static const _allSections = ['A', 'B', 'C', 'D', 'E'];
  static const _allDays = [
    'Mon',
    'Tue',
    'Wed',
    'Thu',
    'Fri',
    'Sat',
    'Sun',
  ];

  @override
  void initState() {
    super.initState();
    final s = ref.read(addInstitutionProvider);
    _year.text = s.academicYear;
    _capacity.text = s.studentCapacity ?? '';
    _staffCapacity.text = s.staffCapacity ?? '';
    _medium.text = s.medium;
  }

  @override
  void dispose() {
    for (final c in [_year, _capacity, _staffCapacity, _medium]) {
      c.dispose();
    }
    super.dispose();
  }

  void _update(AddInstitutionState Function(AddInstitutionState) fn) {
    ref.read(addInstitutionProvider.notifier).update(fn);
  }

  Future<void> _pickDate(bool isStart) async {
    final initial = isStart
        ? (ref.read(addInstitutionProvider).sessionStartDate ??
            DateTime.now())
        : (ref.read(addInstitutionProvider).sessionEndDate ??
            DateTime.now().add(const Duration(days: 365)));

    final picked = await showDatePicker(
      context: context,
      initialDate: initial,
      firstDate: DateTime(2020),
      lastDate: DateTime(2035),
      builder: (context, child) => Theme(
        data: Theme.of(context).copyWith(
          colorScheme: const ColorScheme.light(
            primary: AppColors.primary,
          ),
        ),
        child: child!,
      ),
    );

    if (picked != null) {
      _update((s) => isStart
          ? s.copyWith(sessionStartDate: picked)
          : s.copyWith(sessionEndDate: picked));
    }
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(addInstitutionProvider);

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const WizardSectionTitle(
          title: 'Academic Information',
          subtitle: 'Configure the academic structure for this school',
        ),

        // Academic Year
        WizardField(
          controller: _year,
          label: 'Academic Year',
          hint: 'e.g. 2026-2027',
          icon: Icons.calendar_month_outlined,
          onChanged: (v) =>
              _update((s) => s.copyWith(academicYear: v)),
        ),

        // Medium
        WizardField(
          controller: _medium,
          label: 'Medium of Instruction',
          hint: 'e.g. English',
          icon: Icons.translate_rounded,
          onChanged: (v) => _update((s) => s.copyWith(medium: v)),
        ),

        // Classes offered
        const WizardFieldLabel('Classes Offered'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _allClasses.map((cls) {
            final isSel = s.classesOffered.contains(cls);
            return _ChipToggle(
              label: cls,
              selected: isSel,
              onTap: () {
                HapticFeedback.selectionClick();
                final newList = [...s.classesOffered];
                if (isSel) {
                  newList.remove(cls);
                } else {
                  newList.add(cls);
                }
                _update(
                  (s) => s.copyWith(classesOffered: newList),
                );
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // Sections
        const WizardFieldLabel('Sections'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _allSections.map((sec) {
            final isSel = s.sections.contains(sec);
            return _ChipToggle(
              label: sec,
              selected: isSel,
              onTap: () {
                HapticFeedback.selectionClick();
                final newList = [...s.sections];
                if (isSel) {
                  newList.remove(sec);
                } else {
                  newList.add(sec);
                }
                _update((s) => s.copyWith(sections: newList));
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // Working days
        const WizardFieldLabel('Working Days'),
        const SizedBox(height: 8),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: _allDays.map((day) {
            final isSel = s.workingDays.contains(day);
            return _ChipToggle(
              label: day,
              selected: isSel,
              onTap: () {
                HapticFeedback.selectionClick();
                final newList = [...s.workingDays];
                if (isSel) {
                  newList.remove(day);
                } else {
                  newList.add(day);
                }
                _update(
                  (s) => s.copyWith(workingDays: newList),
                );
              },
            );
          }).toList(),
        ),
        const SizedBox(height: 16),

        // Capacities
        Row(
          children: [
            Expanded(
              child: WizardField(
                controller: _capacity,
                label: 'Student Capacity',
                hint: 'e.g. 800',
                icon: Icons.groups_rounded,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: (v) => _update(
                  (s) => s.copyWith(studentCapacity: v),
                ),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: WizardField(
                controller: _staffCapacity,
                label: 'Staff Capacity',
                hint: 'e.g. 60',
                icon: Icons.badge_outlined,
                keyboardType: TextInputType.number,
                inputFormatters: [
                  FilteringTextInputFormatter.digitsOnly,
                ],
                onChanged: (v) => _update(
                  (s) => s.copyWith(staffCapacity: v),
                ),
              ),
            ),
          ],
        ),

        // Session dates
        Row(
          children: [
            Expanded(
              child: _DatePickerField(
                label: 'Session Start',
                date: s.sessionStartDate,
                onTap: () => _pickDate(true),
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: _DatePickerField(
                label: 'Session End',
                date: s.sessionEndDate,
                onTap: () => _pickDate(false),
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _ChipToggle extends StatelessWidget {
  final String label;
  final bool selected;
  final VoidCallback onTap;

  const _ChipToggle({
    required this.label,
    required this.selected,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 180),
        padding: const EdgeInsets.symmetric(
          horizontal: 14,
          vertical: 8,
        ),
        decoration: BoxDecoration(
          color: selected ? AppColors.primary : Colors.white,
          borderRadius: BorderRadius.circular(20),
          border: Border.all(
            color: selected ? AppColors.primary : AppColors.border,
            width: 1.2,
          ),
        ),
        child: Text(
          label,
          style: TextStyle(
            fontSize: 12,
            fontWeight: FontWeight.w700,
            color: selected ? Colors.white : AppColors.textPrimary,
          ),
        ),
      ),
    );
  }
}

class _DatePickerField extends StatelessWidget {
  final String label;
  final DateTime? date;
  final VoidCallback onTap;

  const _DatePickerField({
    required this.label,
    required this.date,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          WizardFieldLabel(label),
          const SizedBox(height: 6),
          GestureDetector(
            onTap: onTap,
            child: Container(
              padding: const EdgeInsets.symmetric(
                horizontal: 16,
                vertical: 14,
              ),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: AppColors.border),
              ),
              child: Row(
                children: [
                  const Icon(
                    Icons.calendar_today_outlined,
                    size: 18,
                    color: AppColors.textMuted,
                  ),
                  const SizedBox(width: 10),
                  Text(
                    date == null
                        ? 'Select date'
                        : '${date!.day}/${date!.month}/${date!.year}',
                    style: TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w600,
                      color: date == null
                          ? AppColors.textMuted
                          : AppColors.textPrimary,
                    ),
                  ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}