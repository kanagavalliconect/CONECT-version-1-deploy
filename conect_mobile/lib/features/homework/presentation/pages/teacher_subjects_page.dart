import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../shell/presentation/shell_page.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/homework_providers.dart';

class TeacherSubjectsPage extends ConsumerStatefulWidget {
  const TeacherSubjectsPage({super.key});

  @override
  ConsumerState<TeacherSubjectsPage> createState() =>
      _TeacherSubjectsPageState();
}

class _TeacherSubjectsPageState extends ConsumerState<TeacherSubjectsPage> {
  Color get _primary => ref.read(themeTokensProvider).primary;

  Color get _background => ref.read(themeTokensProvider).background;
  Color get _surface => ref.read(themeTokensProvider).surface;

  Color get _text => ref.read(themeTokensProvider).textPrimary;

  Color get _muted => ref.read(themeTokensProvider).textSecondary;

  Color get _border => ref.read(themeTokensProvider).border;

  Color get _lightMaroon => Color.alphaBlend(
      ref.read(themeTokensProvider).primary.withOpacity(0.06),
      ref.read(themeTokensProvider).surface);

  final TextEditingController _searchController = TextEditingController();

  String _searchQuery = '';
  String _selectedClass = 'All classes';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    ref.invalidate(teacherSubjectsProvider);
    await ref.read(teacherSubjectsProvider.future);
  }

  List<Map<String, dynamic>> _getSubjects(
    Map<String, dynamic> data,
  ) {
    final assignments = data['subjectAssignments'];

    if (assignments is List) {
      return assignments
          .whereType<Map>()
          .map((item) => Map<String, dynamic>.from(item))
          .toList();
    }

    final subjects = data['subjects'];

    if (subjects is List) {
      return subjects.map((item) {
        return <String, dynamic>{
          'name': item.toString(),
          'classes': <dynamic>[],
        };
      }).toList();
    }

    return [];
  }

  List<Map<String, dynamic>> _filteredSubjects(
    List<Map<String, dynamic>> subjects,
  ) {
    final query = _searchQuery.toLowerCase().trim();

    return subjects.where((subject) {
      final name = (subject['name'] ?? '').toString().toLowerCase();
      final classes = subject['classes'];

      final classText = classes is List
          ? classes
              .map((item) {
                if (item is! Map) return item.toString();

                return [
                  item['name'] ?? item['className'] ?? '',
                  item['section'] ?? '',
                  item['academicYear'] ?? '',
                ].join(' ');
              })
              .join(' ')
              .toLowerCase()
          : '';

      final matchesSearch =
          query.isEmpty || name.contains(query) || classText.contains(query);
      final matchesClass = _selectedClass == 'All classes' ||
          classText.contains(_selectedClass.toLowerCase());
      return matchesSearch && matchesClass;
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final subjectState = ref.watch(teacherSubjectsProvider);
    final t = ref.watch(themeTokensProvider);

    return Scaffold(
      backgroundColor: _background,
      appBar: AppBar(
        backgroundColor: t.header,
        foregroundColor: t.appBarText,
        elevation: 0,
        leading: Builder(
          builder: (headerContext) {
            final shell = ShellPage.shellScaffoldKey.currentState;
            final isPageRoot =
                GoRouterState.of(headerContext).uri.path == '/teacher/subjects';
            final showDrawer = isPageRoot && (shell?.hasDrawer ?? false);
            return IconButton(
              tooltip: showDrawer ? 'Open navigation menu' : 'Back',
              icon: Icon(
                showDrawer ? Icons.menu_rounded : Icons.arrow_back_rounded,
                color: Colors.white,
              ),
              onPressed: () {
                final currentShell = ShellPage.shellScaffoldKey.currentState;
                final isPageRoot = GoRouterState.of(headerContext).uri.path ==
                    '/teacher/subjects';
                if (isPageRoot && (currentShell?.hasDrawer ?? false)) {
                  currentShell!.openDrawer();
                } else if (GoRouter.of(headerContext).canPop()) {
                  GoRouter.of(headerContext).pop();
                } else {
                  GoRouter.of(headerContext).go('/teacher/dashboard');
                }
              },
            );
          },
        ),
        title: Text(
          'My Subjects',
          style: TextStyle(
            color: t.appBarText,
            fontSize: 18,
            fontWeight: FontWeight.w700,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 6),
        ],
      ),
      body: SafeArea(
        child: subjectState.when(
          loading: () => Center(
            child: CircularProgressIndicator(color: _primary),
          ),
          error: (error, stackTrace) => Center(
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  Container(
                    padding: const EdgeInsets.all(18),
                    decoration: BoxDecoration(
                      color: _lightMaroon,
                      borderRadius: BorderRadius.circular(18),
                    ),
                    child: Icon(
                      Icons.menu_book_outlined,
                      size: 42,
                      color: _primary,
                    ),
                  ),
                  const SizedBox(height: 18),
                  Text(
                    'Unable to load your subjects',
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _text,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Text(
                    error.toString(),
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      color: _muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 20),
                  FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                      padding: const EdgeInsets.symmetric(
                        horizontal: 22,
                        vertical: 13,
                      ),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(12),
                      ),
                    ),
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh_rounded),
                    label: const Text('Try again'),
                  ),
                ],
              ),
            ),
          ),
          data: (data) {
            final subjects = _getSubjects(data);
            final filtered = _filteredSubjects(subjects);
            final classOptions = <String>{'All classes'};
            for (final subject in subjects) {
              final assigned = subject['classes'];
              if (assigned is List) {
                for (final item in assigned) {
                  if (item is Map) {
                    final label = [
                      item['name'] ?? item['className'] ?? '',
                      item['section'] ?? '',
                      item['academicYear'] ?? ''
                    ]
                        .where((part) => part.toString().trim().isNotEmpty)
                        .join(' ')
                        .trim();
                    if (label.isNotEmpty) classOptions.add(label);
                  }
                }
              }
            }

            return RefreshIndicator(
              color: _primary,
              onRefresh: _refresh,
              child: ListView(
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 28),
                physics: const AlwaysScrollableScrollPhysics(),
                children: [
                  _buildSummary(subjects.length),
                  const SizedBox(height: 24),
                  Text(
                    'Find Your Subjects',
                    style: TextStyle(
                      color: _text,
                      fontSize: 17,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'Search by subject name or assigned class.',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 14),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() => _searchQuery = value);
                    },
                    style: TextStyle(
                      color: _text,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search subjects or classes',
                      hintStyle: TextStyle(
                        color: _muted,
                        fontSize: 13,
                      ),
                      prefixIcon: Icon(
                        Icons.search_rounded,
                        color: _muted,
                      ),
                      suffixIcon: _searchQuery.isNotEmpty
                          ? IconButton(
                              tooltip: 'Clear search',
                              onPressed: () {
                                _searchController.clear();
                                setState(() => _searchQuery = '');
                              },
                              icon: Icon(
                                Icons.close_rounded,
                                color: _muted,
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
                        borderSide: BorderSide(color: _border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(color: _border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(14),
                        borderSide: BorderSide(
                          color: _primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<String>(
                    value: _selectedClass,
                    isExpanded: true,
                    decoration: InputDecoration(
                      labelText: 'Filter by class',
                      filled: true,
                      fillColor: t.surface,
                      border: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: t.border)),
                      enabledBorder: OutlineInputBorder(
                          borderRadius: BorderRadius.circular(12),
                          borderSide: BorderSide(color: t.border)),
                    ),
                    items: classOptions
                        .map((value) => DropdownMenuItem(
                            value: value,
                            child:
                                Text(value, overflow: TextOverflow.ellipsis)))
                        .toList(),
                    onChanged: (value) =>
                        setState(() => _selectedClass = value ?? 'All classes'),
                  ),
                  const SizedBox(height: 22),
                  if (subjects.isEmpty)
                    _SubjectsEmptyState(
                      title: 'No subjects assigned',
                      message:
                          'Your assigned subjects will appear here once they are added by your institution.',
                    )
                  else if (filtered.isEmpty)
                    _SubjectsEmptyState(
                      title: 'No matching subjects',
                      message:
                          'Try searching with another subject or class name.',
                    )
                  else ...[
                    Row(
                      children: [
                        Expanded(
                          child: Text(
                            'Your Subjects',
                            style: TextStyle(
                              color: _text,
                              fontSize: 18,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 11,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            color: _lightMaroon,
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            '${filtered.length} subjects',
                            style: TextStyle(
                              color: _primary,
                              fontSize: 12,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    ...filtered.map((subject) {
                      final name =
                          (subject['name'] ?? 'Unnamed subject').toString();

                      final classes = subject['classes'] is List
                          ? (subject['classes'] as List)
                              .whereType<Map>()
                              .map(
                                (item) => Map<String, dynamic>.from(item),
                              )
                              .toList()
                          : <Map<String, dynamic>>[];

                      return _buildSubjectCard(
                        name: name,
                        classes: classes,
                      );
                    }),
                  ],
                ],
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildSummary(int count) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: _primary,
        borderRadius: BorderRadius.circular(20),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(14),
                ),
                child: const Icon(
                  Icons.menu_book_rounded,
                  color: Colors.white,
                  size: 28,
                ),
              ),
              const Spacer(),
              Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 11,
                  vertical: 6,
                ),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.13),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: const Text(
                  'TEACHER OVERVIEW',
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 10,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.6,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 20),
          const Text(
            'Your Teaching Subjects',
            style: const TextStyle(
              color: Colors.white70,
              fontSize: 13,
            ),
          ),
          const SizedBox(height: 5),
          Text(
            '$count Assigned ${count == 1 ? 'Subject' : 'Subjects'}',
            style: const TextStyle(
              color: Colors.white,
              fontSize: 25,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 16),
          Container(
            height: 1,
            color: Colors.white.withOpacity(0.18),
          ),
          const SizedBox(height: 13),
          const Row(
            children: [
              const Icon(
                Icons.info_outline_rounded,
                color: Colors.white70,
                size: 17,
              ),
              const SizedBox(width: 8),
              const Expanded(
                child: const Text(
                  'View your assigned subjects and classes.',
                  style: const TextStyle(
                    color: Colors.white70,
                    fontSize: 12,
                  ),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildSubjectCard({
    required String name,
    required List<Map<String, dynamic>> classes,
  }) {
    return Container(
      margin: const EdgeInsets.only(bottom: 14),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(17),
        border: Border.all(color: _border),
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    color: _lightMaroon,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.menu_book_rounded,
                    color: _primary,
                    size: 24,
                  ),
                ),
                const SizedBox(width: 13),
                Expanded(
                  child: Text(
                    name,
                    style: TextStyle(
                      color: _text,
                      fontSize: 16,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Icon(
                  Icons.verified_outlined,
                  color: _primary,
                  size: 22,
                ),
              ],
            ),
            const SizedBox(height: 17),
            Divider(color: _border, height: 1),
            const SizedBox(height: 15),
            Row(
              children: [
                Icon(
                  Icons.groups_outlined,
                  size: 19,
                  color: _primary,
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    'Assigned Classes',
                    style: TextStyle(
                      color: _text,
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
                Text(
                  '${classes.length}',
                  style: TextStyle(
                    color: _primary,
                    fontSize: 13,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 12),
            if (classes.isEmpty)
              Text(
                'No classes assigned yet.',
                style: TextStyle(
                  color: _muted,
                  fontSize: 13,
                ),
              )
            else
              Wrap(
                spacing: 8,
                runSpacing: 9,
                children: classes.map((classItem) {
                  final className = (classItem['name'] ?? '').toString();
                  final section = (classItem['section'] ?? '').toString();
                  final academicYear =
                      (classItem['academicYear'] ?? '').toString();

                  final label = [
                    className,
                    if (section.isNotEmpty) section,
                  ].where((value) => value.isNotEmpty).join(' - ');

                  final details = [
                    if (label.isNotEmpty) label,
                    if (academicYear.isNotEmpty) academicYear,
                  ].join(' • ');

                  return Container(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 11,
                      vertical: 9,
                    ),
                    decoration: BoxDecoration(
                      color: _lightMaroon,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(
                        color: _primary.withOpacity(0.13),
                      ),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(
                          Icons.class_outlined,
                          size: 15,
                          color: _primary,
                        ),
                        const SizedBox(width: 6),
                        Flexible(
                          child: Text(
                            details.isEmpty ? 'Class' : details,
                            style: TextStyle(
                              color: _primary,
                              fontSize: 11,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  );
                }).toList(),
              ),
          ],
        ),
      ),
    );
  }
}

class _SubjectsEmptyState extends StatelessWidget {
  final String title;
  final String message;

  _SubjectsEmptyState({
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.symmetric(
        horizontal: 24,
        vertical: 38,
      ),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(
          color: const Color(0xFFE5E7EB),
        ),
      ),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: AppColors.primary.withValues(alpha: 0.08),
              borderRadius: BorderRadius.circular(18),
            ),
            child: Icon(
              Icons.menu_book_outlined,
              size: 38,
              color: AppColors.primary,
            ),
          ),
          const SizedBox(height: 17),
          Text(
            title,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: const Color(0xFF202124),
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: const Color(0xFF687386),
              fontSize: 13,
              height: 1.5,
            ),
          ),
        ],
      ),
    );
  }
}
