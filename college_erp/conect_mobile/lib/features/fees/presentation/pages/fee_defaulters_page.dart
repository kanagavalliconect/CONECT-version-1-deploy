import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';

import '../../data/fees_repository.dart';

/// Defaulters list + one-tap reminders (all or per student).
class FeeDefaultersPage extends StatefulWidget {
  final String? collegeId;
  const FeeDefaultersPage({super.key, this.collegeId});

  @override
  State<FeeDefaultersPage> createState() => _FeeDefaultersPageState();
}

class _FeeDefaultersPageState extends State<FeeDefaultersPage> {
  final _repo = FeesRepository();
  late Future<List<dynamic>> _future;
  bool _busy = false;

  static const _primary = AppColors.primary;
  static const _bg = Color(0xFFFAF9FC);
  static const _ink = Color(0xFF1F1420);
  static const _muted = Color(0xFF6B6472);
  static const _green = Color(0xFF16834A);
  static const _red = Color(0xFFD64545);

  @override
  void initState() {
    super.initState();
    _future = _repo.getDefaulters(widget.collegeId!);
  }

  Future<void> _reload() async {
    final f = _repo.getDefaulters(widget.collegeId!);
    setState(() => _future = f);
    await f;
  }

  Future<void> _remind({List<String>? studentIds, String? label}) async {
    setState(() => _busy = true);
    try {
      final res = await _repo.sendReminders(
        collegeId: widget.collegeId!,
        studentIds: studentIds,
      );
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(
        backgroundColor: _green,
        content: Text(
            '$label: ${res['sent'] ?? 0} sent, ${res['skipped'] ?? 0} skipped'),
      ));
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          backgroundColor: _red,
          content: Text('$label failed: $e'),
        ));
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        elevation: 0,
        title: const Text('Defaulters'),
        actions: [
          IconButton(
            tooltip: 'Refresh',
            onPressed: _busy ? null : _reload,
            icon: const Icon(Icons.refresh),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.extended(
        backgroundColor: _primary,
        onPressed: _busy ? null : () => _remind(label: 'Reminders'),
        icon: _busy
            ? const SizedBox(
                width: 18,
                height: 18,
                child: CircularProgressIndicator(
                    strokeWidth: 2, color: Colors.white))
            : const Icon(Icons.notifications_active),
        label: const Text('Remind all'),
      ),
      body: SafeArea(
        child: FutureBuilder<List<dynamic>>(
        future: _future,
        builder: (context, snap) {
          if (snap.connectionState != ConnectionState.done) {
            return const Center(child: CircularProgressIndicator());
          }
          if (snap.hasError) {
            return Center(
                child: Text('Failed to load: ${snap.error}',
                    style: const TextStyle(color: _red)));
          }
          final list = snap.data ?? [];
          if (list.isEmpty) {
            return const Center(
                child: Text('No defaulters. All clear!',
                    style: TextStyle(color: _muted)));
          }
          return ListView.separated(
              padding: EdgeInsets.fromLTRB(
                16, 8, 16, 8 + MediaQuery.of(context).padding.bottom,
              ),
            itemCount: list.length,
            separatorBuilder: (_, __) => const SizedBox(height: 8),
            itemBuilder: (context, i) {
              final d = list[i] as Map;
              final overdue = (d['status'] ?? '').toString() == 'OVERDUE';
              return Card(
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(14)),
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 8),
                  leading: CircleAvatar(
                    backgroundColor: _primary.withOpacity(0.12),
                    child: Text(
                      (d['studentName'] ?? '?')
                          .toString()
                          .characters
                          .first
                          .toUpperCase(),
                      style: const TextStyle(color: _primary),
                    ),
                  ),
                  title: Text(d['studentName'] ?? 'Unknown',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: _ink)),
                  subtitle: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                          '${d['admissionNo'] ?? '-'}  •  ${d['feeType'] ?? ''}  •  ${d['academicYear'] ?? ''}',
                          style: const TextStyle(fontSize: 12, color: _muted)),
                      Text('Due: ${(d['dueDate'] ?? '').toString().split('T').first}',
                          style: TextStyle(
                              fontSize: 12,
                              color: overdue ? _red : _muted)),
                    ],
                  ),
                  trailing: Column(
                    mainAxisAlignment: MainAxisAlignment.center,
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text('₹${d['pending'] ?? 0}',
                          style: const TextStyle(
                              fontWeight: FontWeight.w800,
                              color: _primary,
                              fontSize: 15)),
                      TextButton(
                        onPressed: _busy
                            ? null
                            : () => _remind(
                                studentIds: [(d['studentId'] ?? '').toString()],
                                label: 'Reminder'),
                        child: const Text('Remind'),
                      ),
                    ],
                  ),
                ),
              );
            },
          );
        },
      ),
      ),
    );
  }
}
