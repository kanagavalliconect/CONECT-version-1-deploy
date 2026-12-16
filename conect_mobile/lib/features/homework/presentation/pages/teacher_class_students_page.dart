import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/homework_providers.dart';
import '../../../../core/theme/app_colors.dart';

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
  static Color get _primary => AppColors.primary;
  static const Color _background = Color(0xFFF7F8FA);
  static const Color _surface = Colors.white;
  static const Color _textPrimary = Color(0xFF202124);
  static const Color _textSecondary = Color(0xFF687386);
  static const Color _border = Color(0xFFE5E7EB);
  static Color get _lightMaroon => AppColors.primary.withValues(alpha: 0.08);

  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final studentsAsync = ref.watch(
      teacherClassStudentsProvider(widget.classRoomId),
    );

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: _primary,
        foregroundColor: Colors.white,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_rounded),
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
            fontWeight: FontWeight.w700,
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
            icon: const Icon(Icons.refresh_rounded),
          ),
        ],
      ),
      body: SafeArea(
        child: studentsAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: _primary),
          ),
          error: (error, stackTrace) => _buildErrorState(error),
          data: _buildStudentsContent,
        ),
      ),
    );
  }

  Widget _buildStudentsContent(Map<String, dynamic> data) {
    final classRoom = data['classRoom'] is Map
        ? Map<String, dynamic>.from(data['classRoom'])
        : <String, dynamic>{};

    final students = (data['students'] as List? ?? [])
        .whereType<Map>()
        .map((item) => Map<String, dynamic>.from(item))
        .toList();

    final academicYear = classRoom['academicYear']?.toString() ?? '';

    final query = _searchQuery.toLowerCase().trim();
    final filteredStudents = students.where((student) {
      final name = student['name']?.toString() ?? '';
      final rollNo = student['rollNo']?.toString() ?? '';
      final email = student['email']?.toString() ?? '';
      return '$name $rollNo $email'.toLowerCase().contains(query);
    }).toList();

    return RefreshIndicator(
      color: _primary,
      onRefresh: () async {
        ref.invalidate(
          teacherClassStudentsProvider(widget.classRoomId),
        );
        await ref.read(
          teacherClassStudentsProvider(widget.classRoomId).future,
        );
      },
      child: ListView.builder(
        physics: const AlwaysScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(16, 20, 16, 32),
        itemCount: 8 + (filteredStudents.isEmpty ? 1 : filteredStudents.length),
        itemBuilder: (context, index) {
          if (index == 0) return _buildClassHeader(classRoom, academicYear);
          if (index == 1) return const SizedBox(height: 18);
          if (index == 2) return _buildSummaryCard(students.length);
          if (index == 3 || index == 5) return const SizedBox(height: 22);
          if (index == 4) return _buildSearchField();
          if (index == 6) {
            return _buildSectionHeader(
              'Students',
              '${filteredStudents.length} of ${students.length}',
            );
          }
          if (index == 7) return const SizedBox(height: 12);
          if (filteredStudents.isEmpty) {
            return students.isEmpty
                ? _buildEmptyState(
                    icon: Icons.people_outline_rounded,
                    title: 'No active students',
                    subtitle: 'There are no active students in this class yet.',
                  )
                : _buildEmptyState(
                    icon: Icons.search_off_rounded,
                    title: 'No matching students',
                    subtitle:
                        'Try searching with another name, roll number or email.',
                  );
          }
          return _buildStudentCard(filteredStudents[index - 8]);
        },
      ),
    );
  }

  Widget _buildClassHeader(
    Map<String, dynamic> classRoom,
    String academicYear,
  ) {
    final className = classRoom['name']?.toString() ?? 'Class';
    final section = classRoom['section']?.toString() ?? '';

    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _lightMaroon,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: const Color(0xFFE2E8F0)),
      ),
      child: Row(
        children: [
          Container(
            height: 54,
            width: 54,
            decoration: BoxDecoration(
              color: _primary,
              borderRadius: BorderRadius.circular(15),
            ),
            child: const Icon(
              Icons.school_rounded,
              color: Colors.white,
              size: 28,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  section.isNotEmpty ? '$className - $section' : className,
                  style: TextStyle(
                    color: _primary,
                    fontSize: 18,
                    fontWeight: FontWeight.w800,
                  ),
                ),
                if (academicYear.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Text(
                    academicYear,
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 12,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
                const SizedBox(height: 5),
                const Text(
                  'Class student directory',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSummaryCard(int studentCount) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            height: 48,
            width: 48,
            decoration: BoxDecoration(
              color: _lightMaroon,
              borderRadius: BorderRadius.circular(14),
            ),
            child: Icon(
              Icons.groups_rounded,
              color: _primary,
              size: 26,
            ),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Total Students',
                  style: TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w500,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  studentCount.toString(),
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 25,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(
              horizontal: 11,
              vertical: 7,
            ),
            decoration: BoxDecoration(
              color: _lightMaroon,
              borderRadius: BorderRadius.circular(20),
            ),
            child: Row(
              children: [
                Icon(
                  Icons.verified_rounded,
                  size: 14,
                  color: _primary,
                ),
                SizedBox(width: 5),
                Text(
                  'Active',
                  style: TextStyle(
                    color: _primary,
                    fontSize: 11,
                    fontWeight: FontWeight.w700,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSearchField() {
    return TextField(
      controller: _searchController,
      onChanged: (value) {
        setState(() => _searchQuery = value);
      },
      style: const TextStyle(
        color: _textPrimary,
        fontSize: 14,
      ),
      decoration: InputDecoration(
        hintText: 'Search name, roll number or email...',
        hintStyle: const TextStyle(
          color: _textSecondary,
          fontSize: 13,
        ),
        prefixIcon: const Icon(
          Icons.search_rounded,
          color: _textSecondary,
        ),
        suffixIcon: _searchQuery.isNotEmpty
            ? IconButton(
                onPressed: () {
                  _searchController.clear();
                  setState(() => _searchQuery = '');
                },
                icon: const Icon(
                  Icons.close_rounded,
                  color: _textSecondary,
                ),
              )
            : null,
        filled: true,
        fillColor: _surface,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 15,
        ),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _border),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: const BorderSide(color: _border),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide: BorderSide(
            color: _primary,
            width: 1.4,
          ),
        ),
      ),
    );
  }

  Widget _buildSectionHeader(String title, String count) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(
          title,
          style: const TextStyle(
            color: _textPrimary,
            fontSize: 17,
            fontWeight: FontWeight.w800,
          ),
        ),
        Text(
          count,
          style: const TextStyle(
            color: _textSecondary,
            fontSize: 12,
            fontWeight: FontWeight.w500,
          ),
        ),
      ],
    );
  }

  Widget _buildStudentCard(Map<String, dynamic> student) {
    final name = student['name']?.toString() ?? 'Unnamed student';
    final rollNo = student['rollNo']?.toString() ?? '';
    final email = student['email']?.toString() ?? '';

    final hasRollNo =
        rollNo.trim().isNotEmpty && rollNo.toLowerCase() != 'null';

    final initial = name.trim().isNotEmpty ? name.trim()[0].toUpperCase() : '?';

    return Container(
      margin: const EdgeInsets.only(bottom: 11),
      padding: const EdgeInsets.all(15),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(15),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          CircleAvatar(
            radius: 24,
            backgroundColor: _lightMaroon,
            child: Text(
              initial,
              style: TextStyle(
                color: _primary,
                fontSize: 17,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          const SizedBox(width: 13),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  name,
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(
                    color: _textPrimary,
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (email.isNotEmpty) ...[
                  const SizedBox(height: 5),
                  Row(
                    children: [
                      const Icon(
                        Icons.email_outlined,
                        size: 13,
                        color: _textSecondary,
                      ),
                      const SizedBox(width: 5),
                      Expanded(
                        child: Text(
                          email,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: _textSecondary,
                            fontSize: 12,
                          ),
                        ),
                      ),
                    ],
                  ),
                ],
                if (hasRollNo) ...[
                  const SizedBox(height: 5),
                  Text(
                    'Roll No: $rollNo',
                    style: const TextStyle(
                      color: _textSecondary,
                      fontSize: 11,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(width: 8),
          Icon(
            Icons.verified_user_outlined,
            color: _primary,
            size: 19,
          ),
        ],
      ),
    );
  }

  Widget _buildEmptyState({
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 38,
      ),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
      ),
      child: Column(
        children: [
          Icon(
            icon,
            size: 48,
            color: _textSecondary,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: _textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildErrorState(Object error) {
    return ListView(
      physics: const AlwaysScrollableScrollPhysics(),
      padding: const EdgeInsets.all(24),
      children: [
        const SizedBox(height: 100),
        Icon(
          Icons.cloud_off_outlined,
          size: 52,
          color: _primary,
        ),
        const SizedBox(height: 16),
        const Text(
          'Unable to load students',
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _textPrimary,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        const SizedBox(height: 8),
        Text(
          error.toString(),
          textAlign: TextAlign.center,
          style: const TextStyle(
            color: _textSecondary,
            fontSize: 13,
          ),
        ),
        const SizedBox(height: 20),
        Center(
          child: FilledButton.icon(
            style: FilledButton.styleFrom(
              backgroundColor: _primary,
              foregroundColor: Colors.white,
              padding: const EdgeInsets.symmetric(
                horizontal: 20,
                vertical: 12,
              ),
            ),
            onPressed: () {
              ref.invalidate(
                teacherClassStudentsProvider(widget.classRoomId),
              );
            },
            icon: const Icon(Icons.refresh_rounded),
            label: const Text('Try Again'),
          ),
        ),
      ],
    );
  }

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
