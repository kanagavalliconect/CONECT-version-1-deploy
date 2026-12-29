import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../../shared/widgets/app_drawer.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../providers/chat_provider.dart';

class ChatListPage extends ConsumerStatefulWidget {
  const ChatListPage({super.key});

  @override
  ConsumerState<ChatListPage> createState() => _ChatListPageState();
}

class _ChatListPageState extends ConsumerState<ChatListPage> {
  final GlobalKey<ScaffoldState> _scaffoldKey = GlobalKey<ScaffoldState>();
  final TextEditingController _searchController = TextEditingController();

  String _selectedRole = 'ALL';
  String _selectedClassId = 'ALL';
  String _searchQuery = '';

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  void _onSearchChanged(String value) {
    setState(() {
      _searchQuery = value.trim().toLowerCase();
    });
  }

  void _selectRole(String role) {
    setState(() {
      _selectedRole = role;
    });
  }

  void _goBack(BuildContext context) {
    if (context.canPop()) {
      context.pop();
      return;
    }

    final role = ref.read(authProvider).user?.role.toUpperCase();
    final destination = switch (role) {
      'ADMIN' || 'COLLEGE_ADMIN' || 'SUPER_ADMIN' => '/admin/home',
      'PARENT' => '/parent/dashboard',
      'TEACHER' || 'COLLEGE_FACULTY' => '/teacher/dashboard',
      'STUDENT' || 'COLLEGE_STUDENT' => '/student/dashboard',
      _ => '/feeds',
    };
    context.go(destination);
  }

  bool _matchesSearch(String name, String role) {
    if (_searchQuery.isEmpty) return true;

    return name.toLowerCase().contains(_searchQuery) ||
        role.toLowerCase().contains(_searchQuery);
  }

  bool _matchesRole(String role) {
    if (_selectedRole == 'ALL') return true;

    return role.toUpperCase() == _selectedRole;
  }

  List<ChatContact> _filterContacts(List<ChatContact> contacts) {
    return contacts.where((contact) {
      return _matchesRole(contact.role) &&
          _matchesSearch(
            '${contact.name} ${contact.children.map((child) => '${child.name} ${child.classLabel}').join(' ')}',
            contact.role,
          ) &&
          (_selectedClassId == 'ALL' ||
              contact.classes.any((item) => item.id == _selectedClassId));
    }).toList();
  }

  List<ChatThread> _filterThreads(
    List<ChatThread> threads,
    List<ChatContact> contacts,
  ) {
    final contactById = {for (final contact in contacts) contact.id: contact};
    return threads.where((thread) {
      return _matchesRole(thread.role) &&
          _matchesSearch(thread.name, thread.role) &&
          (_selectedClassId == 'ALL' ||
              (contactById[thread.partnerId]?.classes.any(
                        (item) => item.id == _selectedClassId,
                      ) ??
                  false));
    }).toList();
  }

  List<String> _availableRoles(List<ChatContact> contacts) {
    final roles = contacts.map((contact) => contact.role.toUpperCase()).toSet();

    final filters = <String>['ALL'];

    // Teacher contacts normally contain students and parents.
    // Admin contacts can additionally contain teachers.
    if (roles.contains('TEACHER')) {
      filters.add('TEACHER');
    }

    if (roles.contains('STUDENT')) {
      filters.add('STUDENT');
    }

    if (roles.contains('PARENT')) {
      filters.add('PARENT');
    }

    return filters;
  }

  String _filterLabel(String role) {
    switch (role) {
      case 'ALL':
        return 'All';
      case 'TEACHER':
        return 'Teachers';
      case 'STUDENT':
        return 'Students';
      case 'PARENT':
        return 'Parents';
      default:
        return role;
    }
  }

  Future<void> _refresh() async {
    await Future.wait([
      ref.refresh(contactsProvider.future),
      ref.refresh(threadsProvider.future),
      ref.refresh(unreadCountProvider.future),
    ]);
  }

  @override
  Widget build(BuildContext context) {
    final contactsAsync = ref.watch(contactsProvider);
    final threadsAsync = ref.watch(threadsProvider);
    final unreadAsync = ref.watch(unreadCountProvider);
    final isAdmin = ref.watch(authProvider).user?.role.toUpperCase() == 'ADMIN';

    return Scaffold(
      key: _scaffoldKey,
      drawer: isAdmin ? const AppDrawer() : null,
      backgroundColor: Theme.of(context).scaffoldBackgroundColor,
      appBar: AppBar(
        backgroundColor: Theme.of(context).colorScheme.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(
            Icons.menu,
            color: Colors.white,
          ),
          onPressed: isAdmin
              ? () => _scaffoldKey.currentState?.openDrawer()
              : () => _goBack(context),
        ),
        title: Row(
          children: [
            const Text(
              'Messages',
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.w800,
                fontSize: 18,
              ),
            ),
            const SizedBox(width: 8),
            unreadAsync.when(
              data: (count) => count > 0
                  ? Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 8,
                        vertical: 2,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.danger,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Text(
                        '$count',
                        style: const TextStyle(
                          color: Colors.white,
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    )
                  : const SizedBox.shrink(),
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),
          ],
        ),
        actions: [
          IconButton(
            icon: const Icon(
              Icons.refresh,
              color: Colors.white,
            ),
            onPressed: _refresh,
          ),
        ],
      ),
      body: RefreshIndicator(
        color: Theme.of(context).colorScheme.primary,
        onRefresh: _refresh,
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 20, 16, 40),
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          children: [
            // Header
            Text(
              'Start a conversation',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: Theme.of(context).colorScheme.onSurface,
              ),
            ),
            const SizedBox(height: 4),
            Text(
              'Find and connect with people in your institution',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
              ),
            ),
            const SizedBox(height: 16),

            // Search bar
            _buildSearchBar(),

            const SizedBox(height: 14),

            // Role filters
            contactsAsync.when(
              data: (contacts) {
                final roles = _availableRoles(contacts);

                if (!roles.contains(_selectedRole)) {
                  _selectedRole = 'ALL';
                }

                return _buildRoleFilters(roles);
              },
              loading: () => const SizedBox.shrink(),
              error: (_, __) => const SizedBox.shrink(),
            ),

            const SizedBox(height: 12),
            ref.watch(chatClassesProvider).when(
                  data: (classes) {
                    if (classes.isEmpty) return const SizedBox.shrink();
                    if (_selectedClassId != 'ALL' &&
                        !classes.any((item) => item.id == _selectedClassId)) {
                      _selectedClassId = 'ALL';
                    }
                    return _buildClassFilters(classes);
                  },
                  loading: () => const SizedBox.shrink(),
                  error: (_, __) => const SizedBox.shrink(),
                ),

            const SizedBox(height: 18),

            // Contacts section
            contactsAsync.when(
              loading: () => Center(
                child: Padding(
                  padding: const EdgeInsets.all(24),
                  child: CircularProgressIndicator(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              error: (error, _) => _ErrorSection(
                message: 'Unable to load contacts: $error',
                onRetry: () => ref.invalidate(contactsProvider),
              ),
              data: (contacts) {
                if (contacts.isEmpty) {
                  return _EmptySection(
                    message: 'No eligible contacts found.',
                  );
                }

                final filteredContacts = _filterContacts(contacts);

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionCount(
                      title: 'Contacts',
                      count: filteredContacts.length,
                    ),
                    const SizedBox(height: 10),
                    if (filteredContacts.isEmpty)
                      _EmptySection(
                        message:
                            'No contacts match your search or selected filter.',
                      )
                    else
                      ...filteredContacts.map(
                        (contact) => _ContactTile(
                          contact: contact,
                        ),
                      ),
                  ],
                );
              },
            ),

            const SizedBox(height: 24),
            const Divider(),
            const SizedBox(height: 16),

            // Recent conversations
            threadsAsync.when(
              loading: () => Center(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: CircularProgressIndicator(
                    color: Theme.of(context).colorScheme.primary,
                  ),
                ),
              ),
              error: (error, _) => _ErrorSection(
                message: 'Unable to load conversations: $error',
                onRetry: () => ref.invalidate(threadsProvider),
              ),
              data: (threads) {
                final filteredThreads = _filterThreads(
                  threads,
                  contactsAsync.valueOrNull ?? const [],
                );

                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    _SectionCount(
                      title: 'Recent conversations',
                      count: filteredThreads.length,
                    ),
                    const SizedBox(height: 10),
                    if (filteredThreads.isEmpty)
                      _EmptySection(
                        message: _searchQuery.isNotEmpty ||
                                _selectedRole != 'ALL'
                            ? 'No conversations match your search or filter.'
                            : 'No messages yet. Select a contact above to start.',
                      )
                    else
                      ...filteredThreads.map(
                        (thread) => _ThreadTile(
                          thread: thread,
                        ),
                      ),
                  ],
                );
              },
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildSearchBar() {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: TextField(
        controller: _searchController,
        onChanged: _onSearchChanged,
        textInputAction: TextInputAction.search,
        decoration: InputDecoration(
          hintText: 'Search by name or role...',
          hintStyle: TextStyle(
            fontSize: 13,
            color: AppColors.textMuted,
          ),
          prefixIcon: Icon(
            Icons.search,
            color: Theme.of(context).colorScheme.primary,
          ),
          suffixIcon: _searchQuery.isNotEmpty
              ? IconButton(
                  icon: Icon(
                    Icons.close,
                    color: AppColors.textMuted,
                  ),
                  onPressed: () {
                    _searchController.clear();
                    _onSearchChanged('');
                  },
                )
              : null,
          border: InputBorder.none,
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 15,
          ),
        ),
      ),
    );
  }

  Widget _buildRoleFilters(List<String> roles) {
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      child: Row(
        children: roles.map((role) {
          final selected = _selectedRole == role;

          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: ChoiceChip(
              label: Text(_filterLabel(role)),
              selected: selected,
              onSelected: (_) => _selectRole(role),
              selectedColor: Theme.of(context).colorScheme.primary,
              backgroundColor: Colors.white,
              labelStyle: TextStyle(
                color: selected
                    ? Colors.white
                    : Theme.of(context).colorScheme.onSurface,
                fontWeight: FontWeight.w700,
                fontSize: 12,
              ),
              side: BorderSide(
                color: selected
                    ? Theme.of(context).colorScheme.primary
                    : Theme.of(context).colorScheme.outlineVariant,
              ),
              shape: RoundedRectangleBorder(
                borderRadius: BorderRadius.circular(20),
              ),
              showCheckmark: false,
            ),
          );
        }).toList(),
      ),
    );
  }

  Widget _buildClassFilters(List<ChatClassOption> classes) {
    final options = [
      const ChatClassOption(id: 'ALL', label: 'All classes'),
      ...classes,
    ];
    return DropdownButtonFormField<String>(
      value: _selectedClassId,
      isExpanded: true,
      decoration: InputDecoration(
        labelText: 'Filter by class and section',
        prefixIcon: const Icon(Icons.school_outlined),
        filled: true,
        fillColor: Colors.white,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14)),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(14),
          borderSide:
              BorderSide(color: Theme.of(context).colorScheme.outlineVariant),
        ),
      ),
      items: options
          .map((item) =>
              DropdownMenuItem(value: item.id, child: Text(item.label)))
          .toList(),
      onChanged: (value) => setState(() => _selectedClassId = value ?? 'ALL'),
    );
  }
}

class _SectionCount extends StatelessWidget {
  final String title;
  final int count;

  const _SectionCount({
    required this.title,
    required this.count,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Text(
          title,
          style: TextStyle(
            fontSize: 16,
            fontWeight: FontWeight.w800,
            color: Theme.of(context).colorScheme.onSurface,
          ),
        ),
        const SizedBox(width: 8),
        Container(
          padding: const EdgeInsets.symmetric(
            horizontal: 8,
            vertical: 3,
          ),
          decoration: BoxDecoration(
            color: Theme.of(context).colorScheme.primary.withOpacity(0.10),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Text(
            '$count',
            style: TextStyle(
              fontSize: 11,
              fontWeight: FontWeight.w800,
              color: Theme.of(context).colorScheme.primary,
            ),
          ),
        ),
      ],
    );
  }
}

class _EmptySection extends StatelessWidget {
  final String message;

  const _EmptySection({
    required this.message,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Center(
        child: Text(
          message,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: AppColors.textMuted,
            fontSize: 13,
          ),
        ),
      ),
    );
  }
}

class _ContactTile extends StatelessWidget {
  final ChatContact contact;

  const _ContactTile({
    required this.contact,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: Theme.of(context).colorScheme.outlineVariant),
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 4,
          ),
          leading: CircleAvatar(
            radius: 23,
            backgroundColor:
                Theme.of(context).colorScheme.primary.withOpacity(0.12),
            backgroundImage:
                contact.avatarUrl != null && contact.avatarUrl!.isNotEmpty
                    ? NetworkImage(contact.avatarUrl!)
                    : null,
            child: contact.avatarUrl == null || contact.avatarUrl!.isEmpty
                ? Text(
                    contact.name.isNotEmpty
                        ? contact.name[0].toUpperCase()
                        : '?',
                    style: TextStyle(
                      color: Theme.of(context).colorScheme.primary,
                      fontWeight: FontWeight.w800,
                    ),
                  )
                : null,
          ),
          title: Text(
            contact.name,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          subtitle: Text(
            contact.role.toUpperCase() == 'PARENT' &&
                    contact.children.isNotEmpty
                ? '${_roleLabel(contact.role)} · ${contact.children.map((child) => '${child.name} (${child.classLabel})').join(', ')}'
                : '${_roleLabel(contact.role)}${contact.classes.isNotEmpty ? ' · ${contact.classes.map((item) => item.label).join(', ')}' : ''}',
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: Theme.of(context).colorScheme.primary,
              fontWeight: FontWeight.w600,
            ),
          ),
          trailing: Icon(
            Icons.chat_bubble_outline,
            color: Theme.of(context).colorScheme.primary,
            size: 20,
          ),
          onTap: () {
            context.push(
              '/chat/${contact.id}?name=${Uri.encodeComponent(contact.name)}&details=${Uri.encodeComponent(contact.role.toUpperCase() == 'PARENT' ? contact.children.map((child) => '${child.name} (${child.classLabel})').join(', ') : contact.classes.map((item) => item.label).join(', '))}',
            );
          },
        ),
      ),
    );
  }
}

class _ThreadTile extends StatelessWidget {
  final ChatThread thread;

  const _ThreadTile({
    required this.thread,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      margin: const EdgeInsets.only(bottom: 9),
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(14),
        border: Border.all(
          color: thread.unread > 0
              ? Theme.of(context).colorScheme.primary.withOpacity(0.3)
              : Theme.of(context).colorScheme.outlineVariant,
        ),
      ),
      child: Material(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        clipBehavior: Clip.antiAlias,
        child: ListTile(
          contentPadding: const EdgeInsets.symmetric(
            horizontal: 14,
            vertical: 4,
          ),
          leading: CircleAvatar(
            radius: 23,
            backgroundColor:
                Theme.of(context).colorScheme.primary.withOpacity(0.12),
            child: Text(
              thread.name.isNotEmpty ? thread.name[0].toUpperCase() : '?',
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
          title: Text(
            thread.name,
            style: TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w700,
              color: Theme.of(context).colorScheme.onSurface,
            ),
          ),
          subtitle: Text(
            [
              thread.role.toUpperCase() == 'PARENT' &&
                      thread.children.isNotEmpty
                  ? thread.children
                      .map((child) => '${child.name} (${child.classLabel})')
                      .join(', ')
                  : _roleLabel(thread.role),
              if (thread.lastMessage.isNotEmpty) thread.lastMessage,
            ].join(' · '),
            maxLines: 2,
            overflow: TextOverflow.ellipsis,
            style: TextStyle(
              fontSize: 12,
              color: AppColors.textMuted,
            ),
          ),
          trailing: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                _timeAgo(thread.lastMessageAt),
                style: TextStyle(
                  fontSize: 10,
                  color: AppColors.textMuted,
                ),
              ),
              if (thread.unread > 0) ...[
                const SizedBox(height: 5),
                CircleAvatar(
                  radius: 9,
                  backgroundColor: Theme.of(context).colorScheme.primary,
                  child: Text(
                    '${thread.unread}',
                    style: const TextStyle(
                      fontSize: 10,
                      color: Colors.white,
                    ),
                  ),
                ),
              ],
            ],
          ),
          onTap: () {
            context.push(
              '/chat/${thread.partnerId}?name=${Uri.encodeComponent(thread.name)}&details=${Uri.encodeComponent(thread.role.toUpperCase() == 'PARENT' ? thread.children.map((child) => '${child.name} (${child.classLabel})').join(', ') : thread.classes.map((item) => item.label).join(', '))}',
            );
          },
        ),
      ),
    );
  }
}

class _ErrorSection extends StatelessWidget {
  final String message;
  final VoidCallback onRetry;

  const _ErrorSection({
    required this.message,
    required this.onRetry,
  });

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 20),
      child: Column(
        children: [
          Text(
            message,
            textAlign: TextAlign.center,
            style: const TextStyle(
              color: AppColors.danger,
            ),
          ),
          const SizedBox(height: 8),
          TextButton(
            onPressed: onRetry,
            child: const Text('Retry'),
          ),
        ],
      ),
    );
  }
}

String _roleLabel(String role) {
  switch (role.toUpperCase()) {
    case 'TEACHER':
      return 'Teacher';
    case 'ADMIN':
      return 'Admin';
    case 'PARENT':
      return 'Parent';
    case 'STUDENT':
      return 'Student';
    default:
      return role;
  }
}

String _timeAgo(DateTime dt) {
  final diff = DateTime.now().difference(dt);

  if (diff.inSeconds < 60) return 'now';
  if (diff.inMinutes < 60) return '${diff.inMinutes}m';
  if (diff.inHours < 24) return '${diff.inHours}h';
  if (diff.inDays < 7) return '${diff.inDays}d';

  return DateFormat('MMM dd').format(dt);
}
