import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/theme_tokens.dart';

final _classAttendanceProvider = FutureProvider.autoDispose
    .family<Map<String, dynamic>, ({String classRoomId, String date})>(
        (ref, args) async {
  final res = await DioClient.instance.client.get(
    '/admin/attendance/daily',
    queryParameters: {
      'classRoomId': args.classRoomId,
      'date': args.date,
    },
  );
  return res.data as Map<String, dynamic>;
});

class ClassAttendanceDetailPage extends ConsumerStatefulWidget {
  final String classRoomId;
  final String date;
  final String initialFilter;
  const ClassAttendanceDetailPage({
    super.key,
    required this.classRoomId,
    required this.date,
    this.initialFilter = 'ALL',
  });

  @override
  ConsumerState<ClassAttendanceDetailPage> createState() =>
      _ClassAttendanceDetailPageState();
}

class _ClassAttendanceDetailPageState
    extends ConsumerState<ClassAttendanceDetailPage> {
  late String _filter;
  String _search = '';

  @override
  void initState() {
    super.initState();
    _filter = widget.initialFilter;
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final async = ref.watch(_classAttendanceProvider(
      (classRoomId: widget.classRoomId, date: widget.date),
    ));

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        elevation: 0,
        toolbarHeight: 56,
        title: async.when(
          data: (d) => Text(
            '${d['classRoom']?['label'] ?? 'Class'} · ${widget.date}',
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
            style: const TextStyle(
              color: Colors.white,
              fontSize: 16,
              fontWeight: FontWeight.w700,
            ),
          ),
          loading: () => const Text('Loading attendance…',
              style: TextStyle(color: Colors.white)),
          error: (_, __) =>
              const Text('Attendance', style: TextStyle(color: Colors.white)),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh),
            onPressed: () => ref.invalidate(_classAttendanceProvider(
              (classRoomId: widget.classRoomId, date: widget.date),
            )),
          ),
        ],
      ),
      body: async.when(
        loading: () => const Center(child: CircularProgressIndicator()),
        error: (e, _) => Center(child: Text('$e')),
        data: (d) {
          final students = (d['students'] as List?) ?? [];
          final filtered = students.where((s) {
            final rec = s as Map<String, dynamic>;
            final status = rec['status'] as String?;
            if (_filter != 'ALL' && status != _filter) return false;
            if (_search.isEmpty) return true;
            final name = (rec['name'] ?? '').toString().toLowerCase();
            final adm = (rec['admissionNo'] ?? '').toString().toLowerCase();
            return name.contains(_search) || adm.contains(_search);
          }).toList();

          return Column(
            children: [
              _filterBar(t),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 2, 16, 8),
                child: TextField(
                  onChanged: (v) =>
                      setState(() => _search = v.trim().toLowerCase()),
                  textInputAction: TextInputAction.search,
                  decoration: InputDecoration(
                    hintText: 'Search name or admission no',
                    hintStyle: TextStyle(color: t.textMuted, fontSize: 14),
                    prefixIcon: Icon(Icons.search, size: 20, color: t.primary),
                    filled: true,
                    fillColor: t.surface,
                    contentPadding: const EdgeInsets.symmetric(vertical: 13),
                    enabledBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide:
                          BorderSide(color: t.border.withValues(alpha: .75)),
                    ),
                    focusedBorder: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(13),
                      borderSide: BorderSide(color: t.primary, width: 1.3),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 900),
                    child: filtered.isEmpty
                        ? Center(
                            child: Text(
                              _search.isEmpty
                                  ? 'No students in this category'
                                  : 'No students match your search',
                              style: TextStyle(color: t.textMuted),
                            ),
                          )
                        : ListView.separated(
                            padding: const EdgeInsets.fromLTRB(16, 8, 16, 20),
                            itemCount: filtered.length,
                            separatorBuilder: (_, __) =>
                                const SizedBox(height: 9),
                            itemBuilder: (_, i) {
                              final rec = filtered[i] as Map<String, dynamic>;
                              final status = rec['status'] as String?;
                              final tone = _statusColor(status, t);
                              return InkWell(
                                borderRadius: BorderRadius.circular(12),
                                onTap: () => context.push(
                                    '/admin/students/${rec['studentUserId']}'),
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                      horizontal: 13, vertical: 12),
                                  decoration: BoxDecoration(
                                    color: t.surface,
                                    borderRadius: BorderRadius.circular(14),
                                    border: Border.all(
                                        color: Color.lerp(
                                            t.border, t.surface, .2)!),
                                  ),
                                  child: Row(
                                    children: [
                                      CircleAvatar(
                                        radius: 19,
                                        backgroundColor:
                                            tone.withValues(alpha: 0.10),
                                        child: Icon(_statusIcon(status),
                                            color: tone, size: 16),
                                      ),
                                      const SizedBox(width: 12),
                                      Expanded(
                                        child: Column(
                                          crossAxisAlignment:
                                              CrossAxisAlignment.start,
                                          children: [
                                            Text(rec['name'] ?? '',
                                                maxLines: 1,
                                                overflow: TextOverflow.ellipsis,
                                                style: TextStyle(
                                                    fontWeight: FontWeight.w700,
                                                    fontSize: 13,
                                                    color: t.textPrimary)),
                                            Text(
                                              'Roll ${rec['rollNo'] ?? '-'} - Adm ${rec['admissionNo'] ?? '-'}',
                                              maxLines: 1,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                  fontSize: 11,
                                                  color: t.textMuted),
                                            ),
                                          ],
                                        ),
                                      ),
                                      Container(
                                        padding: const EdgeInsets.symmetric(
                                            horizontal: 8, vertical: 3),
                                        decoration: BoxDecoration(
                                          color: tone.withValues(alpha: 0.09),
                                          borderRadius:
                                              BorderRadius.circular(7),
                                        ),
                                        child: Text(
                                          status ?? 'UNMARKED',
                                          maxLines: 1,
                                          style: TextStyle(
                                              color: tone,
                                              fontWeight: FontWeight.w800,
                                              fontSize: 9.5),
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              );
                            },
                          ),
                  ),
                ),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _filterBar(ThemeTokens t) {
    const tabs = ['ALL', 'PRESENT', 'ABSENT', 'LATE', 'LEAVE'];
    return SingleChildScrollView(
      scrollDirection: Axis.horizontal,
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
      child: Row(
        children: tabs.map((tab) {
          final active = _filter == tab;
          return Padding(
            padding: const EdgeInsets.only(right: 8),
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 180),
              curve: Curves.easeOut,
              decoration: BoxDecoration(
                color: active ? t.primary : t.surface,
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: active ? t.primary : t.border),
              ),
              child: InkWell(
                borderRadius: BorderRadius.circular(20),
                onTap: () => setState(() => _filter = tab),
                child: Padding(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 15, vertical: 9),
                  child: Text(tab,
                      style: TextStyle(
                          color: active ? Colors.white : t.textPrimary,
                          fontSize: 11,
                          fontWeight: FontWeight.w700)),
                ),
              ),
            ),
          );
        }).toList(),
      ),
    );
  }

  Color _statusColor(String? s, ThemeTokens t) {
    switch (s) {
      case 'PRESENT':
        return t.success;
      case 'ABSENT':
        return t.danger;
      case 'LATE':
        return t.warning;
      case 'LEAVE':
        return t.accent;
      default:
        return t.textMuted;
    }
  }

  IconData _statusIcon(String? s) {
    switch (s) {
      case 'PRESENT':
        return Icons.check;
      case 'ABSENT':
        return Icons.close;
      case 'LATE':
        return Icons.watch_later_outlined;
      case 'LEAVE':
        return Icons.beach_access_outlined;
      default:
        return Icons.help_outline;
    }
  }
}
