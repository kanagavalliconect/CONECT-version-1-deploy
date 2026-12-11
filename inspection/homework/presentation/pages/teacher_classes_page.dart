import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../providers/homework_providers.dart';

class TeacherClassesPage extends ConsumerStatefulWidget {
  const TeacherClassesPage({super.key});

  @override
  ConsumerState<TeacherClassesPage> createState() => _TeacherClassesPageState();
}

class _TeacherClassesPageState extends ConsumerState<TeacherClassesPage> {
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  String _readText(
    Map<String, dynamic> data,
    List<String> keys, {
    String fallback = '',
  }) {
    for (final key in keys) {
      final value = data[key];

      if (value == null) continue;

      if (value is Map) {
        final nestedName =
            value['name'] ?? value['className'] ?? value['title'];

        if (nestedName != null && nestedName.toString().trim().isNotEmpty) {
          return nestedName.toString();
        }
      } else if (value.toString().trim().isNotEmpty) {
        return value.toString();
      }
    }

    return fallback;
  }

  int _readStudentCount(Map<String, dynamic> data) {
    for (final key in [
      'studentCount',
      'totalStudents',
      'studentsCount',
      'strength',
      'totalStrength',
    ]) {
      final value = data[key];

      if (value is num) return value.toInt();

      if (value != null) {
        final parsed = int.tryParse(value.toString());
        if (parsed != null) return parsed;
      }
    }

    if (data['students'] is List) {
      return (data['students'] as List).length;
    }

    return 0;
  }

  List<Map<String, dynamic>> _filterClasses(
    List<Map<String, dynamic>> classes,
  ) {
    if (_searchQuery.trim().isEmpty) return classes;

    final query = _searchQuery.toLowerCase().trim();

    return classes.where((item) {
      final name = _readText(
        item,
        ['className', 'name', 'classRoomName', 'grade'],
      );

      final section = _readText(
        item,
        ['sectionName', 'section', 'sectionLabel'],
      );

      final year = _readText(
        item,
        ['academicYear', 'year'],
      );

      return '$name $section $year'.toLowerCase().contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final classesAsync = ref.watch(teacherClassesProvider);

    return Scaffold(
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded, color: Colors.white),
          onPressed: () {
            if (context.canPop()) {
              context.pop();
            } else {
              context.go('/teacher/dashboard');
            }
          },
        ),
        title: const Text(
          'My Classes',
          style: TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: t.primary,
          onRefresh: () async {
            ref.invalidate(teacherClassesProvider);
            await ref.read(teacherClassesProvider.future);
          },
          child: classesAsync.when(
            loading: () => const Center(
              child: CircularProgressIndicator(),
            ),
            error: (error, stackTrace) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 100),
                Icon(
                  Icons.cloud_off_outlined,
                  size: 55,
                  color: t.danger,
                ),
                const SizedBox(height: 16),
                Text(
                  'Unable to load your classes',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: t.textPrimary,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: t.textMuted),
                ),
                const SizedBox(height: 20),
                Center(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: t.primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: () {
                      ref.invalidate(teacherClassesProvider);
                    },
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try Again'),
                  ),
                ),
              ],
            ),
            data: (classes) {
              final filteredClasses = _filterClasses(classes);

              final totalStudents = classes.fold<int>(
                0,
                (total, item) => total + _readStudentCount(item),
              );

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 100),
                children: [
                  Row(
                    children: [
                      Expanded(
                        child: Text(
                          'View your assigned classes and students',
                          style: TextStyle(
                            color: t.textMuted,
                            fontSize: 13,
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: 'Refresh',
                        onPressed: () {
                          ref.invalidate(teacherClassesProvider);
                        },
                        icon: Icon(
                          Icons.refresh_rounded,
                          color: t.primary,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  // SUMMARY CARDS
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryCard(
                          title: 'Assigned Classes',
                          value: classes.length.toString(),
                          icon: Icons.school_outlined,
                          tokens: t,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SummaryCard(
                          title: 'Total Students',
                          value: totalStudents.toString(),
                          icon: Icons.groups_outlined,
                          tokens: t,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 24),

                  // SEARCH
                  TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    style: TextStyle(color: t.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Search class or section...',
                      hintStyle: TextStyle(color: t.textMuted),
                      prefixIcon: Icon(
                        Icons.search,
                        color: t.textMuted,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
                              },
                              icon: Icon(
                                Icons.close,
                                color: t.textMuted,
                              ),
                            )
                          : null,
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: t.border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: t.border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: t.primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),

                  const SizedBox(height: 22),

                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Assigned Classes',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${filteredClasses.length} classes',
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  if (classes.isEmpty)
                    _EmptyClasses(tokens: t)
                  else if (filteredClasses.isEmpty)
                    _NoSearchResults(tokens: t)
                  else
                    ...filteredClasses.map((item) {
                      final className = _readText(
                        item,
                        [
                          'className',
                          'name',
                          'classRoomName',
                          'grade',
                        ],
                        fallback: 'Class',
                      );

                      final section = _readText(
                        item,
                        [
                          'sectionName',
                          'section',
                          'sectionLabel',
                        ],
                        fallback: 'N/A',
                      );

                      final year = _readText(
                        item,
                        ['academicYear', 'year'],
                        fallback: 'Academic year not available',
                      );

                      final studentCount = _readStudentCount(item);

                      final classRoomId = item['id']?.toString() ?? '';

                      return _ClassCard(
                        className: className,
                        section: section,
                        academicYear: year,
                        studentCount: studentCount,
                        tokens: t,
                        onTap: classRoomId.isEmpty
                            ? null
                            : () {
                                context.push(
                                  '/teacher/classes/$classRoomId/students',
                                );
                              },
                      );
                    }),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _SummaryCard extends StatelessWidget {
  final String title;
  final String value;
  final IconData icon;
  final ThemeTokens tokens;

  const _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
    required this.tokens,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: tokens.surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: tokens.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: tokens.primary, size: 25),
          const SizedBox(height: 12),
          Text(
            value,
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 26,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              color: tokens.textMuted,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClassCard extends StatelessWidget {
  final String className;
  final String section;
  final String academicYear;
  final int studentCount;
  final ThemeTokens tokens;
  final VoidCallback? onTap;

  const _ClassCard({
    required this.className,
    required this.section,
    required this.academicYear,
    required this.studentCount,
    required this.tokens,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Ink(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: tokens.surface,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: tokens.border),
            ),
            child: Row(
              children: [
                Container(
                  height: 52,
                  width: 52,
                  decoration: BoxDecoration(
                    color: tokens.primary.withOpacity(0.10),
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.class_outlined,
                    color: tokens.primary,
                    size: 27,
                  ),
                ),
                const SizedBox(width: 14),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        '$className - $section',
                        style: TextStyle(
                          color: tokens.textPrimary,
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      const SizedBox(height: 5),
                      Text(
                        academicYear,
                        style: TextStyle(
                          color: tokens.textMuted,
                          fontSize: 12,
                        ),
                      ),
                      const SizedBox(height: 8),
                      Row(
                        children: [
                          Icon(
                            Icons.people_outline,
                            size: 16,
                            color: tokens.textMuted,
                          ),
                          const SizedBox(width: 5),
                          Text(
                            '$studentCount students',
                            style: TextStyle(
                              color: tokens.textMuted,
                              fontSize: 12,
                            ),
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                Icon(
                  Icons.chevron_right,
                  color: tokens.textMuted,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _EmptyClasses extends StatelessWidget {
  final ThemeTokens tokens;

  const _EmptyClasses({required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 55),
      child: Column(
        children: [
          Icon(
            Icons.school_outlined,
            size: 55,
            color: tokens.textMuted,
          ),
          const SizedBox(height: 12),
          Text(
            'No classes assigned yet',
            style: TextStyle(
              color: tokens.textPrimary,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            'Your assigned classes will appear here.',
            style: TextStyle(color: tokens.textMuted),
          ),
        ],
      ),
    );
  }
}

class _NoSearchResults extends StatelessWidget {
  final ThemeTokens tokens;

  const _NoSearchResults({required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Column(
        children: [
          Icon(
            Icons.search_off,
            size: 48,
            color: tokens.textMuted,
          ),
          const SizedBox(height: 10),
          Text(
            'No matching classes found',
            style: TextStyle(
              color: tokens.textPrimary,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}