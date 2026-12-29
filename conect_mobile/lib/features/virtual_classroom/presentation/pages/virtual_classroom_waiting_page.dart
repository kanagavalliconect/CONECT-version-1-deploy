import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../providers/virtual_classroom_provider.dart';

class VirtualClassroomWaitingPage extends ConsumerStatefulWidget {
  const VirtualClassroomWaitingPage(
      {super.key, required this.classroomId, required this.session});
  final String classroomId;
  final Map<String, dynamic> session;

  @override
  ConsumerState<VirtualClassroomWaitingPage> createState() =>
      _VirtualClassroomWaitingPageState();
}

class _VirtualClassroomWaitingPageState
    extends ConsumerState<VirtualClassroomWaitingPage> {
  Timer? _timer;
  bool _checking = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _timer = Timer.periodic(const Duration(seconds: 3), (_) => _check());
    unawaited(_check());
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  Future<void> _check() async {
    if (_checking || !mounted) return;
    _checking = true;
    try {
      final repository = ref.read(virtualClassroomRepositoryProvider);
      final state = await repository.admission(widget.classroomId);
      if (!mounted) return;
      if (state['status'] == 'ADMITTED') {
        _timer?.cancel();
        final credentials = await repository.join(widget.classroomId);
        if (!mounted) return;
        context.go('/virtual-classroom/live', extra: {
          ...credentials,
          'classroomId': widget.classroomId,
          ...widget.session,
        });
        return;
      }
      setState(() => _error = null);
    } catch (_) {
      if (mounted)
        setState(
            () => _error = 'Connection interrupted. We will keep checking.');
    } finally {
      _checking = false;
    }
  }

  @override
  Widget build(BuildContext context) => Scaffold(
        backgroundColor: const Color(0xFFF5F7FB),
        appBar: AppBar(
          backgroundColor: const Color(0xFF0F172A),
          foregroundColor: Colors.white,
          title: const Text('Class waiting room'),
        ),
        body: Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 480),
            child: Padding(
              padding: const EdgeInsets.all(24),
              child: Card(
                elevation: 0,
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(24),
                    side: const BorderSide(color: Color(0xFFE2E8F0))),
                child: Padding(
                  padding: const EdgeInsets.all(28),
                  child: Column(mainAxisSize: MainAxisSize.min, children: [
                    Container(
                        width: 72,
                        height: 72,
                        decoration: const BoxDecoration(
                            color: Color(0xFFEAF1FF), shape: BoxShape.circle),
                        child: const Icon(Icons.meeting_room_rounded,
                            color: Color(0xFF2563EB), size: 34)),
                    const SizedBox(height: 18),
                    Text(widget.session['title']?.toString() ?? 'Online class',
                        textAlign: TextAlign.center,
                        style: const TextStyle(
                            fontSize: 21,
                            fontWeight: FontWeight.w800,
                            color: Color(0xFF172033))),
                    const SizedBox(height: 8),
                    const Text(
                        'You are in the waiting room. Your teacher will admit you shortly.',
                        textAlign: TextAlign.center,
                        style:
                            TextStyle(color: Color(0xFF64748B), height: 1.45)),
                    const SizedBox(height: 22),
                    const CircularProgressIndicator(color: Color(0xFF2563EB)),
                    if (_error != null) ...[
                      const SizedBox(height: 14),
                      Text(_error!,
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: Color(0xFFDC2626), fontSize: 12)),
                    ],
                    const SizedBox(height: 22),
                    OutlinedButton.icon(
                        onPressed: () async {
                          try {
                            await ref
                                .read(virtualClassroomRepositoryProvider)
                                .leave(widget.classroomId);
                          } catch (_) {}
                          if (context.mounted) context.go('/virtual-classroom');
                        },
                        icon: const Icon(Icons.close_rounded),
                        label: const Text('Leave waiting room')),
                  ]),
                ),
              ),
            ),
          ),
        ),
      );
}
