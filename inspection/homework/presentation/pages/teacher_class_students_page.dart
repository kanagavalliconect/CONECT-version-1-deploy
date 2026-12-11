import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../providers/homework_providers.dart';

class TeacherClassStudentsPage extends ConsumerStatefulWidget {
  final String classRoomId;

  const TeacherClassStudentsPage({
    super.key,
    required this.classRoomId,
  });

  @override
  ConsumerState<TeacherClassStudentsPage> createState() =>
      _TeacherClassStudentsPageState();
}

class _TeacherClassStudentsPageState
    extends ConsumerState<TeacherClassStudentsPage> {
  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    final studentsAsync = ref.watch(
      teacherClassStudentsProvider(widget.classRoomId),
    );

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
              context.go('/teacher/classes');
            }
          },
        ),
        title: Text(
          _buildHeaderTitle(studentsAsync),
          style: const TextStyle(
            color: Colors.white,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: () {
              ref.invalidate(
                teacherClassStudentsProvider(widget.classRoomId),
              );
            },
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: SafeArea(
        child: studentsAsync.when(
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
                size: 52,
                color: t.danger,
              ),
              const SizedBox(height: 16),
              Text(
                'Unable to load students',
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
                  onPressed: () {
                    ref.invalidate(
                      teacherClassStudentsProvider(widget.classRoomId),
                    );
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                ),
              ),
            ],
          ),
          data: (data) {
            final classRoom = data['classRoom'] is Map
                ? Map<String, dynamic>.from(data['classRoom'])
                : <String, dynamic>{};

            final students = (data['students'] as List? ?? [])
                .whereType<Map>()
                .map((item) => Map<String, dynamic>.from(item))
                .toList();

            final className = classRoom['name']?.toString() ?? 'Class';
            final section = classRoom['section']?.toString() ?? '';
            final academicYear = classRoom['academicYear']?.toString() ?? '';

            final filteredStudents = students.where((student) {
              final name = student['name']?.toString() ?? '';
              final rollNo = student['rollNo']?.toString() ?? '';
              final email = student['email']?.toString() ?? '';

              final query = _searchQuery.toLowerCase().trim();

              return '$name $rollNo $email'.toLowerCase().contains(query);
            }).toList();

            return RefreshIndicator(
              color: t.primary,
              onRefresh: () async {
                ref.invalidate(
                  teacherClassStudentsProvider(widget.classRoomId),
                );
                await ref.read(
                  teacherClassStudentsProvider(widget.classRoomId).future,
                );
              },
              child: ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 100),
                children: [
                  // ─── Academic year subtitle (class name is now in the AppBar) ───
                  if (academicYear.isNotEmpty)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 12),
                      child: Text(
                        academicYear,
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ),

                  const SizedBox(height: 6),

                  // ─── Student count card ───
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: t.surface,
                      borderRadius: BorderRadius.circular(16),
                      border: Border.all(color: t.border),
                    ),
                    child: Row(
                      children: [
                        Icon(
                          Icons.groups_outlined,
                          size: 32,
                          color: t.primary,
                        ),
                        const SizedBox(width: 14),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(
                              students.length.toString(),
                              style: TextStyle(
                                color: t.textPrimary,
                                fontSize: 25,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              'Active students',
                              style: TextStyle(
                                color: t.textMuted,
                                fontSize: 12,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),

                  const SizedBox(height: 20),

                  // ─── Search bar ───
                  TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() => _searchQuery = value);
                    },
                    style: TextStyle(color: t.textPrimary),
                    decoration: InputDecoration(
                      hintText: 'Search name, roll number or email...',
                      hintStyle: TextStyle(color: t.textMuted),
                      prefixIcon: Icon(
                        Icons.search,
                        color: t.textMuted,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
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

                  const SizedBox(height: 20),

                  // ─── Section title + count ───
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Students',
                        style: TextStyle(
                          color: t.textPrimary,
                          fontSize: 17,
                          fontWeight: FontWeight.bold,
                        ),
                      ),
                      Text(
                        '${filteredStudents.length} of ${students.length}',
                        style: TextStyle(
                          color: t.textMuted,
                          fontSize: 12,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 12),

                  // ─── Student list ───
                  if (students.isEmpty)
                    _StudentEmptyState(tokens: t)
                  else if (filteredStudents.isEmpty)
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 40),
                      child: Column(
                        children: [
                          Icon(
                            Icons.search_off,
                            size: 45,
                            color: t.textMuted,
                          ),
                          const SizedBox(height: 10),
                          Text(
                            'No matching students found',
                            style: TextStyle(color: t.textMuted),
                          ),
                        ],
                      ),
                    )
                  else
                    ...filteredStudents.map((student) {
                      final name =
                          student['name']?.toString() ?? 'Unnamed student';
                      final rollNo = student['rollNo']?.toString() ?? 'N/A';
                      final email = student['email']?.toString() ?? '';

                      return Container(
                        margin: const EdgeInsets.only(bottom: 10),
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: t.surface,
                          borderRadius: BorderRadius.circular(14),
                          border: Border.all(color: t.border),
                        ),
                        child: Row(
                          children: [
                            CircleAvatar(
                              radius: 23,
                              backgroundColor: t.primary.withOpacity(0.10),
                              child: Text(
                                name.isNotEmpty ? name[0].toUpperCase() : '?',
                                style: TextStyle(
                                  color: t.primary,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    name,
                                    style: TextStyle(
                                      color: t.textPrimary,
                                      fontWeight: FontWeight.w600,
                                      fontSize: 14,
                                    ),
                                  ),
                                  if (email.isNotEmpty) ...[
                                    const SizedBox(height: 4),
                                    Text(
                                      email,
                                      style: TextStyle(
                                        color: t.textMuted,
                                        fontSize: 12,
                                      ),
                                    ),
                                  ],
                                  const SizedBox(height: 4),
                                  Text(
                                    'Roll No: $rollNo',
                                    style: TextStyle(
                                      color: t.textMuted,
                                      fontSize: 12,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Icon(
                              Icons.verified_user_outlined,
                              color: t.primary,
                              size: 19,
                            ),
                          ],
                        ),
                      );
                    }),
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  /// Builds the AppBar title from the loaded classroom data.
  /// Falls back to "Students" while loading.
  String _buildHeaderTitle(AsyncValue<Map<String, dynamic>> async) {
    final data = async.valueOrNull;
    if (data == null) return 'Students';

    final classRoom = data['classRoom'] is Map
        ? Map<String, dynamic>.from(data['classRoom'])
        : <String, dynamic>{};

    final className = classRoom['name']?.toString() ?? 'Class';
    final section = classRoom['section']?.toString() ?? '';

    return section.isNotEmpty ? '$className - $section' : className;
  }
}

class _StudentEmptyState extends StatelessWidget {
  final ThemeTokens tokens;

  const _StudentEmptyState({required this.tokens});

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Column(
        children: [
          Icon(
            Icons.people_outline,
            size: 50,
            color: tokens.textMuted,
          ),
          const SizedBox(height: 12),
          Text(
            'No active students in this class',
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