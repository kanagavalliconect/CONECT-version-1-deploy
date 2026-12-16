import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/theme/theme_tokens.dart';
import '../../../shell/presentation/shell_page.dart';
import '../providers/teacher_attendance_providers.dart';
import '../widgets/teacher_self_attendance_card.dart';

class TeacherSelfAttendancePage extends ConsumerWidget {
  const TeacherSelfAttendancePage({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);

    return Scaffold(
      backgroundColor: t.background,
      appBar: AppBar(
        backgroundColor: t.primary,
        foregroundColor: Colors.white,
        iconTheme: const IconThemeData(color: Colors.white),
        automaticallyImplyLeading: false,
        leading: IconButton(
          tooltip: 'Open navigation menu',
          icon: const Icon(Icons.menu_rounded, color: Colors.white),
          onPressed: () {
            final shell = ShellPage.shellScaffoldKey.currentState;
            if (shell?.hasDrawer ?? false) shell!.openDrawer();
          },
        ),
        title: const Text(
          'My Attendance',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.w700),
        ),
        actions: [
          IconButton(
            tooltip: 'Refresh attendance',
            onPressed: () => ref.invalidate(teacherSelfAttendanceProvider),
            icon: const Icon(Icons.refresh_rounded, color: Colors.white),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: const [TeacherSelfAttendanceCard()],
      ),
    );
  }
}
