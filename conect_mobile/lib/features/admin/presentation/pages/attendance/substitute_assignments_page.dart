import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../../core/theme/theme_tokens.dart';
import '../../../../teacher_attendance/data/repositories/substitute_attendance_repository.dart';
import '../../providers/students_provider.dart' show classesProvider;

class SubstituteAssignmentsPage extends ConsumerStatefulWidget {
  const SubstituteAssignmentsPage({super.key});

  @override
  ConsumerState<SubstituteAssignmentsPage> createState() =>
      _SubstituteAssignmentsPageState();
}

class _SubstituteAssignmentsPageState
    extends ConsumerState<SubstituteAssignmentsPage> {
  final _repository = SubstituteAttendanceRepository();
  DateTime _date = DateTime.now();
  String? _classRoomId;
  String? _substituteId;
  Future<Map<String, dynamic>>? _availableFuture;
  List<Map<String, dynamic>> _assignments = [];
  bool _loadingAssignments = true;
  bool _saving = false;

  String get _dateKey => '${_date.year.toString().padLeft(4, '0')}-'
      '${_date.month.toString().padLeft(2, '0')}-'
      '${_date.day.toString().padLeft(2, '0')}';

  @override
  void initState() {
    super.initState();
    _loadAssignments();
  }

  Future<void> _loadAssignments() async {
    setState(() => _loadingAssignments = true);
    try {
      final data = await _repository.adminAssignments(_dateKey);
      if (!mounted) return;
      setState(() {
        _assignments = (data['assignments'] as List? ?? [])
            .whereType<Map>()
            .map((item) => Map<String, dynamic>.from(item))
            .toList();
      });
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _loadingAssignments = false);
    }
  }

  Future<void> _pickDate() async {
    final selected = await showDatePicker(
      context: context,
      initialDate: _date,
      firstDate: DateTime(2024),
      lastDate: DateTime.now().add(const Duration(days: 180)),
    );
    if (selected == null || !mounted) return;
    setState(() {
      _date = selected;
      _classRoomId = null;
      _substituteId = null;
      _availableFuture = null;
    });
    await _loadAssignments();
  }

  void _selectClass(String? id) {
    setState(() {
      _classRoomId = id;
      _substituteId = null;
      _availableFuture = id == null
          ? null
          : _repository.availableTeachers(classRoomId: id, date: _dateKey);
    });
  }

  Future<void> _assign() async {
    if (_classRoomId == null || _substituteId == null) return;
    setState(() => _saving = true);
    try {
      await _repository.assign(
        classRoomId: _classRoomId!,
        substituteTeacherProfileId: _substituteId!,
        date: _dateKey,
      );
      if (!mounted) return;
      setState(() {
        _classRoomId = null;
        _substituteId = null;
        _availableFuture = null;
      });
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
            content: Text('Substitute assigned and notifications sent')),
      );
      await _loadAssignments();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context)
            .showSnackBar(SnackBar(content: Text('$error')));
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final classes = ref.watch(classesProvider);
    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        title: const Text('Substitute teachers'),
        backgroundColor: t.primary,
        foregroundColor: t.textOnPrimary,
      ),
      body: RefreshIndicator(
        onRefresh: _loadAssignments,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            Card(
              color: t.surface,
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Assign class coverage',
                        style: TextStyle(
                            color: t.textPrimary,
                            fontSize: 17,
                            fontWeight: FontWeight.w800)),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: _pickDate,
                      icon: const Icon(Icons.calendar_month_outlined),
                      label: Text(_dateKey),
                    ),
                    const SizedBox(height: 10),
                    classes.when(
                      loading: () => const LinearProgressIndicator(),
                      error: (error, _) =>
                          Text('Unable to load classes: $error'),
                      data: (items) => DropdownButtonFormField<String>(
                        initialValue: _classRoomId,
                        decoration: const InputDecoration(labelText: 'Class'),
                        items: items
                            .where((item) => item.classTeacherId != null)
                            .map((item) => DropdownMenuItem(
                                  value: item.id,
                                  child: Text(item.label),
                                ))
                            .toList(),
                        onChanged: _selectClass,
                      ),
                    ),
                    if (_availableFuture != null) ...[
                      const SizedBox(height: 10),
                      FutureBuilder<Map<String, dynamic>>(
                        future: _availableFuture,
                        builder: (context, snapshot) {
                          if (snapshot.connectionState ==
                              ConnectionState.waiting) {
                            return const LinearProgressIndicator();
                          }
                          if (snapshot.hasError) {
                            return Padding(
                              padding: const EdgeInsets.symmetric(vertical: 8),
                              child: Text('${snapshot.error}',
                                  style: TextStyle(color: t.danger)),
                            );
                          }
                          final data = snapshot.data ?? {};
                          final original =
                              data['originalTeacher'] as Map? ?? {};
                          final teachers = (data['teachers'] as List? ?? [])
                              .whereType<Map>()
                              .map((item) => Map<String, dynamic>.from(item))
                              .toList();
                          return Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                  'Absent class teacher: ${original['name'] ?? 'Unknown'}',
                                  style: TextStyle(color: t.textMuted)),
                              const SizedBox(height: 8),
                              if (teachers.isEmpty)
                                Text('No available teachers for this date',
                                    style: TextStyle(color: t.textMuted))
                              else
                                DropdownButtonFormField<String>(
                                  initialValue: _substituteId,
                                  decoration: const InputDecoration(
                                      labelText: 'Available substitute'),
                                  items: teachers
                                      .map((teacher) => DropdownMenuItem(
                                            value: teacher['id'].toString(),
                                            child: Text(
                                                teacher['name'].toString()),
                                          ))
                                      .toList(),
                                  onChanged: (value) =>
                                      setState(() => _substituteId = value),
                                ),
                            ],
                          );
                        },
                      ),
                    ],
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: FilledButton.icon(
                        onPressed: _saving ||
                                _classRoomId == null ||
                                _substituteId == null
                            ? null
                            : _assign,
                        icon: _saving
                            ? const SizedBox.square(
                                dimension: 18,
                                child:
                                    CircularProgressIndicator(strokeWidth: 2),
                              )
                            : const Icon(Icons.person_add_alt_1),
                        label: const Text('Assign substitute'),
                        style: FilledButton.styleFrom(
                            backgroundColor: t.primary,
                            foregroundColor: t.textOnPrimary),
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      'The class teacher must be marked Absent or Leave first. Their regular class assignment is left unchanged.',
                      style: TextStyle(color: t.textMuted, fontSize: 12),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 16),
            Text('Assignments for $_dateKey',
                style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 17,
                    fontWeight: FontWeight.w800)),
            const SizedBox(height: 8),
            if (_loadingAssignments)
              const Center(
                  child: Padding(
                padding: EdgeInsets.all(24),
                child: CircularProgressIndicator(),
              ))
            else if (_assignments.isEmpty)
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 24),
                child: Center(
                  child: Text('No substitute assignments for this date',
                      style: TextStyle(color: t.textMuted)),
                ),
              )
            else
              ..._assignments.map((item) {
                final classroom = item['classRoom'] as Map? ?? {};
                final original = item['originalTeacher'] as Map? ?? {};
                final substitute = item['substituteTeacher'] as Map? ?? {};
                final status = item['status']?.toString() ?? 'ASSIGNED';
                return Card(
                  color: t.surface,
                  child: ListTile(
                    leading: Icon(Icons.swap_horiz, color: t.primary),
                    title: Text(
                        '${classroom['name'] ?? ''} - ${classroom['section'] ?? ''}',
                        style: TextStyle(
                            color: t.textPrimary, fontWeight: FontWeight.w700)),
                    subtitle: Text(
                        '${original['name'] ?? 'Original teacher'} → ${substitute['name'] ?? 'Substitute'}\n${item['markedStudents'] ?? 0}/${item['totalStudents'] ?? 0} students marked',
                        style: TextStyle(color: t.textMuted)),
                    isThreeLine: true,
                    trailing: Chip(label: Text(status)),
                  ),
                );
              }),
          ],
        ),
      ),
    );
  }
}
