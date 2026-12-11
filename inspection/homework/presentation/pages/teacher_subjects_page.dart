
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../providers/homework_providers.dart';

class TeacherSubjectsPage extends ConsumerStatefulWidget {
  const TeacherSubjectsPage({super.key});

  @override
  ConsumerState<TeacherSubjectsPage> createState() =>
      _TeacherSubjectsPageState();
}

class _TeacherSubjectsPageState
    extends ConsumerState<TeacherSubjectsPage> {
  final TextEditingController _searchController =
      TextEditingController();

  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> _refresh() async {
    await ref.refresh(teacherSubjectsProvider.future);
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
    if (_searchQuery.trim().isEmpty) return subjects;

    final query = _searchQuery.toLowerCase();

    return subjects.where((subject) {
      final name = (subject['name'] ?? '').toString().toLowerCase();
      final classes = subject['classes'];

      final classText = classes is List
          ? classes.map((item) {
              if (item is! Map) return item.toString();

              return [
                item['name'] ?? '',
                item['section'] ?? '',
                item['academicYear'] ?? '',
              ].join(' ');
            }).join(' ').toLowerCase()
          : '';

      return name.contains(query) || classText.contains(query);
    }).toList();
  }

  @override
  Widget build(BuildContext context) {
    final subjectState = ref.watch(teacherSubjectsProvider);
    final theme = Theme.of(context);
    final colors = theme.colorScheme;

    return Scaffold(
      appBar: AppBar(
        title: const Text('My Subjects'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _refresh,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      body: subjectState.when(
        loading: () => const Center(
          child: CircularProgressIndicator(),
        ),
        error: (error, stackTrace) => Center(
          child: Padding(
            padding: const EdgeInsets.all(24),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline,
                  size: 48,
                  color: Colors.red,
                ),
                const SizedBox(height: 12),
                const Text(
                  'Unable to load your subjects',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
                const SizedBox(height: 8),
                Text(
                  error.toString(),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 16),
                FilledButton.icon(
                  onPressed: _refresh,
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try again'),
                ),
              ],
            ),
          ),
        ),
        data: (data) {
          final subjects = _getSubjects(data);
          final filtered = _filteredSubjects(subjects);

          return RefreshIndicator(
            onRefresh: _refresh,
            child: ListView(
              padding: const EdgeInsets.all(16),
              physics: const AlwaysScrollableScrollPhysics(),
              children: [
                Container(
                  padding: const EdgeInsets.all(18),
                  decoration: BoxDecoration(
                    color: colors.primaryContainer,
                    borderRadius: BorderRadius.circular(18),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        Icons.menu_book_rounded,
                        size: 38,
                        color: colors.onPrimaryContainer,
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Text(
                              'Assigned Subjects',
                              style: TextStyle(
                                color: colors.onPrimaryContainer,
                                fontSize: 14,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              '${subjects.length}',
                              style: TextStyle(
                                color: colors.onPrimaryContainer,
                                fontSize: 28,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 20),
                TextField(
                  controller: _searchController,
                  onChanged: (value) {
                    setState(() => _searchQuery = value);
                  },
                  decoration: InputDecoration(
                    hintText: 'Search subjects or classes',
                    prefixIcon: const Icon(Icons.search),
                    suffixIcon: _searchQuery.isNotEmpty
                        ? IconButton(
                            onPressed: () {
                              _searchController.clear();
                              setState(() => _searchQuery = '');
                            },
                            icon: const Icon(Icons.clear),
                          )
                        : null,
                    border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                ),
                const SizedBox(height: 18),
                if (subjects.isEmpty)
                  const _SubjectsEmptyState(
                    title: 'No subjects assigned',
                    message:
                        'Your assigned subjects will appear here once they are added by your institution.',
                  )
                else if (filtered.isEmpty)
                  const _SubjectsEmptyState(
                    title: 'No matching subjects',
                    message: 'Try searching with another subject or class name.',
                  )
                else ...[
                  Text(
                    'Your Subjects',
                    style: theme.textTheme.titleMedium?.copyWith(
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                  const SizedBox(height: 12),
                  ...filtered.map((subject) {
                    final name =
                        (subject['name'] ?? 'Unnamed subject').toString();

                    final classes = subject['classes'] is List
                        ? (subject['classes'] as List)
                            .whereType<Map>()
                            .map((item) =>
                                Map<String, dynamic>.from(item))
                            .toList()
                        : <Map<String, dynamic>>[];

                    return Card(
                      margin: const EdgeInsets.only(bottom: 12),
                      elevation: 1,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Padding(
                        padding: const EdgeInsets.all(16),
                        child: Column(
                          crossAxisAlignment:
                              CrossAxisAlignment.start,
                          children: [
                            Row(
                              children: [
                                CircleAvatar(
                                  backgroundColor:
                                      colors.primaryContainer,
                                  child: Icon(
                                    Icons.book_rounded,
                                    color: colors.primary,
                                  ),
                                ),
                                const SizedBox(width: 12),
                                Expanded(
                                  child: Text(
                                    name,
                                    style: theme.textTheme.titleMedium
                                        ?.copyWith(
                                      fontWeight: FontWeight.bold,
                                    ),
                                  ),
                                ),
                                const Icon(
                                  Icons.verified_outlined,
                                  color: Colors.green,
                                ),
                              ],
                            ),
                            const SizedBox(height: 16),
                            Row(
                              children: [
                                const Icon(
                                  Icons.groups_outlined,
                                  size: 19,
                                ),
                                const SizedBox(width: 8),
                                Text(
                                  'Assigned Classes (${classes.length})',
                                  style: const TextStyle(
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 10),
                            if (classes.isEmpty)
                              const Text(
                                'No classes assigned yet.',
                                style: TextStyle(
                                  color: Colors.grey,
                                ),
                              )
                            else
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: classes.map((classItem) {
                                  final className =
                                      (classItem['name'] ?? '').toString();
                                  final section =
                                      (classItem['section'] ?? '').toString();
                                  final academicYear =
                                      (classItem['academicYear'] ?? '')
                                          .toString();

                                  final label = [
                                    className,
                                    if (section.isNotEmpty) section,
                                  ].where((value) => value.isNotEmpty).join(' - ');

                                  return Chip(
                                    avatar: const Icon(
                                      Icons.class_outlined,
                                      size: 16,
                                    ),
                                    label: Text(
                                      [
                                        if (label.isNotEmpty) label,
                                        if (academicYear.isNotEmpty)
                                          academicYear,
                                      ].join(' • '),
                                    ),
                                  );
                                }).toList(),
                              ),
                          ],
                        ),
                      ),
                    );
                  }),
                ],
              ],
            ),
          );
        },
      ),
    );
  }
}

class _SubjectsEmptyState extends StatelessWidget {
  final String title;
  final String message;

  const _SubjectsEmptyState({
    required this.title,
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 50),
      child: Column(
        children: [
          Icon(
            Icons.menu_book_outlined,
            size: 58,
            color: Theme.of(context).colorScheme.outline,
          ),
          const SizedBox(height: 14),
          Text(
            title,
            style: const TextStyle(
              fontSize: 17,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(color: Colors.grey),
          ),
        ],
      ),
    );
  }
}
