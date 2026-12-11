import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../shell/presentation/shell_page.dart';

import '../providers/homework_providers.dart';

class TeacherClassesPage extends ConsumerStatefulWidget {
  const TeacherClassesPage({super.key});

  @override
  ConsumerState<TeacherClassesPage> createState() => _TeacherClassesPageState();
}

class _TeacherClassesPageState extends ConsumerState<TeacherClassesPage> {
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
  String _selectedSection = 'All sections';
  String _selectedYear = 'All years';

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

      final matchesSearch =
          query.isEmpty || '$name $section $year'.toLowerCase().contains(query);
      final matchesSection =
          _selectedSection == 'All sections' || section == _selectedSection;
      final matchesYear = _selectedYear == 'All years' || year == _selectedYear;
      return matchesSearch && matchesSection && matchesYear;
    }).toList();
  }

  Future<void> _refresh() async {
    ref.invalidate(teacherClassesProvider);
    await ref.read(teacherClassesProvider.future);
  }

  @override
  Widget build(BuildContext context) {
    final classesAsync = ref.watch(teacherClassesProvider);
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
                GoRouterState.of(headerContext).uri.path == '/teacher/classes';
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
                    '/teacher/classes';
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
          'My Classes',
          style: TextStyle(
            color: t.appBarText,
            fontSize: 18,
            fontWeight: FontWeight.w800,
          ),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh_rounded),
          ),
          const SizedBox(width: 5),
        ],
      ),
      body: SafeArea(
        child: RefreshIndicator(
          color: _primary,
          onRefresh: _refresh,
          child: classesAsync.when(
            loading: () => Center(
              child: CircularProgressIndicator(color: _primary),
            ),
            error: (error, stackTrace) => ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(24),
              children: [
                const SizedBox(height: 100),
                const Icon(
                  Icons.cloud_off_outlined,
                  size: 55,
                  color: Colors.redAccent,
                ),
                const SizedBox(height: 16),
                Text(
                  'Unable to load your classes',
                  textAlign: TextAlign.center,
                  style: TextStyle(
                    color: _text,
                    fontSize: 18,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                  style: TextStyle(color: _muted),
                ),
                const SizedBox(height: 20),
                Center(
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: _primary,
                      foregroundColor: Colors.white,
                    ),
                    onPressed: _refresh,
                    icon: const Icon(Icons.refresh),
                    label: const Text('Try Again'),
                  ),
                ),
              ],
            ),
            data: (classes) {
              final filteredClasses = _filterClasses(classes);
              final sectionOptions = <String>{
                'All sections',
                ...classes
                    .map((item) => _readText(
                        item, ['sectionName', 'section', 'sectionLabel']))
                    .where((value) => value.isNotEmpty)
              }.toList();
              final yearOptions = <String>{
                'All years',
                ...classes
                    .map((item) => _readText(item, ['academicYear', 'year']))
                    .where((value) => value.isNotEmpty)
              }.toList();

              final totalStudents = classes.fold<int>(
                0,
                (total, item) => total + _readStudentCount(item),
              );

              return ListView(
                physics: const AlwaysScrollableScrollPhysics(),
                padding: const EdgeInsets.fromLTRB(16, 18, 16, 35),
                children: [
                  Text(
                    'Class Overview',
                    style: TextStyle(
                      color: _text,
                      fontSize: 19,
                      fontWeight: FontWeight.w800,
                    ),
                  ),
                  const SizedBox(height: 5),
                  Text(
                    'View your assigned classes and students.',
                    style: TextStyle(
                      color: _muted,
                      fontSize: 13,
                    ),
                  ),
                  const SizedBox(height: 19),
                  Row(
                    children: [
                      Expanded(
                        child: _SummaryCard(
                          title: 'Assigned Classes',
                          value: classes.length.toString(),
                          icon: Icons.school_outlined,
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: _SummaryCard(
                          title: 'Total Students',
                          value: totalStudents.toString(),
                          icon: Icons.groups_outlined,
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 24),
                  Text(
                    'Search Classes',
                    style: TextStyle(
                      color: _text,
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                  const SizedBox(height: 9),
                  TextField(
                    controller: _searchController,
                    onChanged: (value) {
                      setState(() {
                        _searchQuery = value;
                      });
                    },
                    style: TextStyle(
                      color: _text,
                      fontSize: 14,
                    ),
                    decoration: InputDecoration(
                      hintText: 'Search class, section or academic year...',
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
                              onPressed: () {
                                _searchController.clear();
                                setState(() {
                                  _searchQuery = '';
                                });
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
                        horizontal: 15,
                        vertical: 15,
                      ),
                      border: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide(color: _border),
                      ),
                      enabledBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide(color: _border),
                      ),
                      focusedBorder: OutlineInputBorder(
                        borderRadius: BorderRadius.circular(13),
                        borderSide: BorderSide(
                          color: _primary,
                          width: 1.5,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  LayoutBuilder(
                    builder: (context, constraints) {
                      final wide = constraints.maxWidth >= 520;
                      final sectionFilter = DropdownButtonFormField<String>(
                        value: _selectedSection,
                        isExpanded: true,
                        decoration: const InputDecoration(
                            labelText: 'Section',
                            border: const OutlineInputBorder()),
                        items: sectionOptions
                            .map((value) => DropdownMenuItem(
                                value: value,
                                child: Text(value,
                                    overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (value) => setState(
                            () => _selectedSection = value ?? 'All sections'),
                      );
                      final yearFilter = DropdownButtonFormField<String>(
                        value: _selectedYear,
                        isExpanded: true,
                        decoration: const InputDecoration(
                            labelText: 'Academic year',
                            border: const OutlineInputBorder()),
                        items: yearOptions
                            .map((value) => DropdownMenuItem(
                                value: value,
                                child: Text(value,
                                    overflow: TextOverflow.ellipsis)))
                            .toList(),
                        onChanged: (value) => setState(
                            () => _selectedYear = value ?? 'All years'),
                      );
                      return wide
                          ? Row(children: [
                              Expanded(child: sectionFilter),
                              const SizedBox(width: 10),
                              Expanded(child: yearFilter)
                            ])
                          : Column(children: [
                              sectionFilter,
                              const SizedBox(height: 8),
                              yearFilter
                            ]);
                    },
                  ),
                  const SizedBox(height: 18),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(
                        'Assigned Classes',
                        style: TextStyle(
                          color: _text,
                          fontSize: 17,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 10,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: _lightMaroon,
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text(
                          '${filteredClasses.length} classes',
                          style: TextStyle(
                            color: _primary,
                            fontSize: 11,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 13),
                  if (classes.isEmpty)
                    _EmptyClasses()
                  else if (filteredClasses.isEmpty)
                    _NoSearchResults()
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

  _SummaryCard({
    required this.title,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: ProviderScope.containerOf(context)
            .read(themeTokensProvider)
            .surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ProviderScope.containerOf(context)
              .read(themeTokensProvider)
              .border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 10,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.all(9),
            decoration: BoxDecoration(
              color: ProviderScope.containerOf(context)
                  .read(themeTokensProvider)
                  .surface,
              borderRadius: BorderRadius.circular(11),
            ),
            child: Icon(
              icon,
              color: ProviderScope.containerOf(context)
                  .read(themeTokensProvider)
                  .primary,
              size: 22,
            ),
          ),
          const SizedBox(height: 13),
          Text(
            value,
            style: TextStyle(
              color: ProviderScope.containerOf(context)
                  .read(themeTokensProvider)
                  .textPrimary,
              fontSize: 22,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 4),
          Text(
            title,
            style: TextStyle(
              color: ProviderScope.containerOf(context)
                  .read(themeTokensProvider)
                  .textSecondary,
              fontSize: 12,
              fontWeight: FontWeight.w500,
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
  final VoidCallback? onTap;

  _ClassCard({
    required this.className,
    required this.section,
    required this.academicYear,
    required this.studentCount,
    required this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: ProviderScope.containerOf(context)
            .read(themeTokensProvider)
            .surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(
          color: ProviderScope.containerOf(context)
              .read(themeTokensProvider)
              .border,
        ),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.025),
            blurRadius: 9,
            offset: const Offset(0, 3),
          ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        child: InkWell(
          onTap: onTap,
          borderRadius: BorderRadius.circular(16),
          child: Padding(
            padding: const EdgeInsets.all(15),
            child: Row(
              children: [
                Container(
                  height: 53,
                  width: 53,
                  decoration: BoxDecoration(
                    color: ProviderScope.containerOf(context)
                        .read(themeTokensProvider)
                        .surface,
                    borderRadius: BorderRadius.circular(14),
                  ),
                  child: Icon(
                    Icons.class_outlined,
                    color: ProviderScope.containerOf(context)
                        .read(themeTokensProvider)
                        .primary,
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
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          color: ProviderScope.containerOf(context)
                              .read(themeTokensProvider)
                              .textPrimary,
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 6),
                      Row(
                        children: [
                          Icon(
                            Icons.calendar_today_outlined,
                            size: 13,
                            color: ProviderScope.containerOf(context)
                                .read(themeTokensProvider)
                                .textSecondary,
                          ),
                          const SizedBox(width: 5),
                          Expanded(
                            child: Text(
                              academicYear,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: TextStyle(
                                color: ProviderScope.containerOf(context)
                                    .read(themeTokensProvider)
                                    .textSecondary,
                                fontSize: 11,
                              ),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 9),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 9,
                          vertical: 5,
                        ),
                        decoration: BoxDecoration(
                          color: const Color(0xFFF7F8FA),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Icon(
                              Icons.people_outline,
                              size: 14,
                              color: ProviderScope.containerOf(context)
                                  .read(themeTokensProvider)
                                  .textSecondary,
                            ),
                            const SizedBox(width: 5),
                            Text(
                              '$studentCount students',
                              style: TextStyle(
                                color: ProviderScope.containerOf(context)
                                    .read(themeTokensProvider)
                                    .textSecondary,
                                fontSize: 11,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 6),
                Icon(
                  Icons.chevron_right_rounded,
                  color: ProviderScope.containerOf(context)
                      .read(themeTokensProvider)
                      .textSecondary,
                  size: 23,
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
  _EmptyClasses();

  @override
  Widget build(BuildContext context) {
    return _ClassEmptyState(
      icon: Icons.school_outlined,
      title: 'No classes assigned yet',
      message: 'Your assigned classes will appear here.',
    );
  }
}

class _NoSearchResults extends StatelessWidget {
  _NoSearchResults();

  @override
  Widget build(BuildContext context) {
    return _ClassEmptyState(
      icon: Icons.search_off_rounded,
      title: 'No matching classes found',
      message: 'Try searching with another class or section name.',
    );
  }
}

class _ClassEmptyState extends StatelessWidget {
  final IconData icon;
  final String title;
  final String message;

  _ClassEmptyState({
    required this.icon,
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 45),
      child: Column(
        children: [
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: ProviderScope.containerOf(context)
                  .read(themeTokensProvider)
                  .surface,
              shape: BoxShape.circle,
            ),
            child: Icon(
              icon,
              size: 38,
              color: ProviderScope.containerOf(context)
                  .read(themeTokensProvider)
                  .primary,
            ),
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: TextStyle(
              color: ProviderScope.containerOf(context)
                  .read(themeTokensProvider)
                  .textPrimary,
              fontSize: 15,
              fontWeight: FontWeight.w800,
            ),
          ),
          const SizedBox(height: 6),
          Text(
            message,
            textAlign: TextAlign.center,
            style: TextStyle(
              color: ProviderScope.containerOf(context)
                  .read(themeTokensProvider)
                  .textSecondary,
              fontSize: 12,
            ),
          ),
        ],
      ),
    );
  }
}
