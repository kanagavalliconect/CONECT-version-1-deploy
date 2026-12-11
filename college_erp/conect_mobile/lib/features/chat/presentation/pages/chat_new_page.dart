import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/chat_provider.dart';
import 'chat_detail_page.dart';

/// Start a conversation.
/// - Teacher: pick Department → Class (from assigned classes), then a student.
/// - Student: pick from their teachers.
/// No free-text search. Backed by `GET /chat/classes` and `GET /chat/partners`.
class NewChatPage extends ConsumerStatefulWidget {
  const NewChatPage({super.key});

  @override
  ConsumerState<NewChatPage> createState() => _NewChatPageState();
}

class _NewChatPageState extends ConsumerState<NewChatPage> {
  String? _dept;
  String? _classKey;

  bool _isTeacher(String? role) =>
      role == 'COLLEGE_FACULTY' || role == 'TEACHER';

  bool _isParent(String? role) => role == 'PARENT';

  Future<void> _open(String partnerId, String name) async {
    await Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => ChatDetailPage(partnerId: partnerId, partnerName: name),
      ),
    );
    ref.invalidate(threadsProvider);
    ref.invalidate(unreadCountProvider);
  }

  @override
  Widget build(BuildContext context) {
    final role = ref.watch(authProvider).user?.role;
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        title: const Text('New Message',
            style: TextStyle(fontWeight: FontWeight.w800, fontSize: 18)),
      ),
      body: _isTeacher(role) ? _teacherBody() : _studentBody(),
    );
  }

  // ── Teacher: department + class filter → students ──────────────────────
  Widget _teacherBody() {
    final classesAsync = ref.watch(classesProvider);
    final communityPartnersAsync = ref.watch(partnersProvider);
    return classesAsync.when(
      loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary)),
      error: (e, _) => _errorState(e),
      data: (classes) {
        if (classes.isEmpty) {
          return _empty('No assigned classes',
              'You have no classes assigned yet.');
        }
        final departments = classes
            .map((c) => c.department)
            .where((d) => d.isNotEmpty)
            .toSet()
            .toList();
        final dept = (_dept != null && departments.contains(_dept))
            ? _dept!
            : (departments.isNotEmpty ? departments.first : '');
        final classesInDept =
            classes.where((c) => c.department == dept).toList();
        final classKey = (_classKey != null &&
                classesInDept.any((c) => c.key == _classKey))
            ? _classKey!
            : (classesInDept.isNotEmpty ? classesInDept.first.key : '');
        ChatClassroom? selected;
        for (final c in classesInDept) {
          if (c.key == classKey) {
            selected = c;
            break;
          }
        }

        final students = selected?.students ?? const <ChatStudent>[];

        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          children: [
            _filterCard(departments, dept, classesInDept, classKey, selected),
            const SizedBox(height: 16),
            Row(
              children: [
                const Icon(Icons.groups_rounded,
                    size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                Text('Students (${students.length})',
                    style: const TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
              ],
            ),
            const SizedBox(height: 10),
            if (students.isEmpty)
              _empty('No students', 'No students are enrolled in this class.')
            else
              ...students.expand(
                (s) => [
                  _studentTile(
                    s.id,
                    s.name,
                    s.hasAccount ? 'Student' : 'No login yet',
                    enabled: s.hasAccount,
                  ),
                  for (final p in s.parents)
                    _studentTile(
                      p.id,
                      p.name,
                      'Parent of ${s.name}',
                      enabled: true,
                      isParent: true,
                    ),
                ],
              ),
            const SizedBox(height: 22),
            Row(
              children: [
                const Icon(Icons.public_rounded,
                    size: 18, color: AppColors.primary),
                const SizedBox(width: 8),
                const Text('School community',
                    style: TextStyle(
                        fontSize: 15.5,
                        fontWeight: FontWeight.w800,
                        color: AppColors.textPrimary)),
              ],
            ),
            const SizedBox(height: 10),
            communityPartnersAsync.when(
              loading: () => const Padding(
                padding: EdgeInsets.all(12),
                child: Center(child: CircularProgressIndicator()),
              ),
              error: (_, __) => const Text('Unable to load School members.'),
              data: (partners) {
                final schoolMembers = partners
                    .where((partner) => partner.id.startsWith('SCHOOL:'))
                    .toList();
                if (schoolMembers.isEmpty) {
                  return _empty('No School members',
                      'There are no School accounts available to message.');
                }
                return Column(
                  children: schoolMembers
                      .map((partner) => _studentTile(
                            partner.id,
                            partner.name,
                            'School · ${partner.role}',
                          ))
                      .toList(),
                );
              },
            ),
          ],
        );
      },
    );
  }

  Widget _filterCard(
    List<String> departments,
    String dept,
    List<ChatClassroom> classesInDept,
    String classKey,
    ChatClassroom? selected,
  ) {
    return Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: AppColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          _dropdown(
            label: 'Department',
            value: dept,
            items: departments,
            icon: Icons.account_balance_rounded,
            onChanged: (v) => setState(() {
              _dept = v;
              _classKey = null;
            }),
          ),
          const SizedBox(height: 12),
          _dropdown(
            label: 'Class',
            value: classKey,
            items: classesInDept.map((c) => c.key).toList(),
            labels: {for (final c in classesInDept) c.key: c.label},
            icon: Icons.class_rounded,
            onChanged: (v) => setState(() => _classKey = v),
          ),
          if (selected != null && selected.courseCode.isNotEmpty) ...[
            const SizedBox(height: 10),
            Text('Code: ${selected.courseCode}',
                style: const TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    color: AppColors.textMuted)),
          ],
        ],
      ),
    );
  }

  Widget _dropdown({
    required String label,
    required String value,
    required List<String> items,
    required IconData icon,
    required ValueChanged<String?> onChanged,
    Map<String, String>? labels,
  }) {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(label,
            style: const TextStyle(
                fontSize: 11.5,
                fontWeight: FontWeight.w700,
                color: AppColors.textMuted)),
        const SizedBox(height: 6),
        Container(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          decoration: BoxDecoration(
            color: AppColors.surfaceAlt,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: AppColors.border),
          ),
          child: DropdownButtonHideUnderline(
            child: DropdownButton<String>(
              value: items.contains(value) ? value : null,
              isExpanded: true,
              icon: const Icon(Icons.expand_more_rounded,
                  color: AppColors.primary),
              items: [
                for (final it in items)
                  DropdownMenuItem<String>(
                    value: it,
                    child: Row(
                      children: [
                        Icon(icon, size: 16, color: AppColors.primary),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(labels?[it] ?? it,
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 13.5,
                                  fontWeight: FontWeight.w700,
                                  color: AppColors.textPrimary)),
                        ),
                      ],
                    ),
                  ),
              ],
              onChanged: onChanged,
            ),
          ),
        ),
      ],
    );
  }

  // ── Student / Parent: teachers list ────────────────────────────────────
  Widget _studentBody() {
    final role = ref.watch(authProvider).user?.role;
    final partnersAsync = ref.watch(partnersProvider);
    return partnersAsync.when(
      loading: () => const Center(
          child: CircularProgressIndicator(color: AppColors.primary)),
      error: (e, _) => _errorState(e),
      data: (partners) {
        if (partners.isEmpty) {
          return _empty(
            'No contacts yet',
            _isParent(role)
                ? "Your child's teachers appear here once they are assigned to a class."
                : 'Your teachers appear once you share a class.',
          );
        }
        return ListView.separated(
          padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
          itemCount: partners.length,
          separatorBuilder: (_, __) => const SizedBox(height: 8),
          itemBuilder: (_, i) => _studentTile(
            partners[i].id,
            partners[i].name,
            _roleLabel(partners[i].role),
          ),
        );
      },
    );
  }

  Widget _studentTile(String id, String name, String subtitle,
      {bool enabled = true, bool isParent = false}) {
    final accent = isParent
        ? AppColors.purple
        : (enabled ? AppColors.primary : AppColors.textMuted);
    return Material(
      color: enabled ? Colors.white : AppColors.surfaceAlt,
      borderRadius: BorderRadius.circular(16),
      child: InkWell(
        borderRadius: BorderRadius.circular(16),
        onTap: enabled
            ? () => _open(id, name)
            : () {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                        'This student has no login account yet. Ask the admin to create one.'),
                  ),
                );
              },
        child: Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(16),
            border: Border.all(color: AppColors.border),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 24,
                backgroundColor: accent.withOpacity(0.12),
                child: Icon(
                  isParent ? Icons.family_restroom_rounded : Icons.person_rounded,
                  color: accent,
                  size: 20,
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.w700,
                          fontSize: 14.5,
                          color: enabled
                              ? AppColors.textPrimary
                              : AppColors.textMuted,
                        )),
                    const SizedBox(height: 2),
                    Text(subtitle,
                        style: TextStyle(
                          fontSize: 11.5,
                          color: enabled
                              ? accent
                              : AppColors.textMuted,
                          fontWeight: FontWeight.w600,
                        )),
                  ],
                ),
              ),
              Icon(
                  enabled
                      ? Icons.chevron_right_rounded
                      : Icons.lock_outline_rounded,
                  color: AppColors.textMuted),
            ],
          ),
        ),
      ),
    );
  }

  String _roleLabel(String role) => switch (role.toUpperCase()) {
        'TEACHER' => 'Teacher',
        'ADMIN' => 'Admin',
        'PARENT' => 'Parent',
        _ => 'Student',
      };

  Widget _errorState(Object e) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.error_outline,
                  color: AppColors.danger, size: 42),
              const SizedBox(height: 12),
              Text('$e', textAlign: TextAlign.center),
              const SizedBox(height: 16),
              FilledButton(
                onPressed: () {
                  if (_isTeacher(ref.read(authProvider).user?.role)) {
                    ref.invalidate(classesProvider);
                  } else {
                    ref.invalidate(partnersProvider);
                  }
                },
                child: const Text('Retry'),
              ),
            ],
          ),
        ),
      );

  Widget _empty(String title, String subtitle) => Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(24),
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.08),
                  shape: BoxShape.circle,
                ),
                child: const Icon(Icons.people_outline_rounded,
                    size: 46, color: AppColors.primary),
              ),
              const SizedBox(height: 16),
              Text(title,
                  style: const TextStyle(
                      fontSize: 16, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              Text(subtitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                      fontSize: 13, color: AppColors.textMuted)),
            ],
          ),
        ),
      );
}
