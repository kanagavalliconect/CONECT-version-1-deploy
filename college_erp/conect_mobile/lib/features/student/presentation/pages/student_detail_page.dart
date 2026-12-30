import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../../core/theme/app_colors.dart';
import '../../../auth/presentation/providers/auth_provider.dart';
import '../../../college_academic/data/models/academic_models.dart';
import '../../../college_academic/presentation/providers/college_academic_provider.dart';
import '../../data/models/student_model.dart';
import '../providers/student_provider.dart';
import '../../../parent_management/data/repositories/parent_management_repository.dart';

/// Parents linked to a student, for admin login email/password changes.
final studentParentsProvider =
    FutureProvider.family<List<Map<String, dynamic>>, String>((ref, id) async {
  final repo = ref.read(parentManagementRepositoryProvider);
  return repo.getParentsForStudent(id);
});

class StudentDetailPage extends ConsumerStatefulWidget {
  final String id;
  final String? collegeId;
  const StudentDetailPage({super.key, required this.id, this.collegeId});

  @override
  ConsumerState<StudentDetailPage> createState() => _StudentDetailPageState();
}

class _StudentDetailPageState extends ConsumerState<StudentDetailPage> {
  // ── Premium UI tokens (UI only) ──────────────────────────
  static const Color _bg = Color(0xFFF7F4F5);
  static const Color _ink = Color(0xFF1F1A1D);
  static const Color _muted = Color(0xFF8C8589);
  static const Color _line = Color(0xFFEFE9EB);

  @override
  Widget build(BuildContext context) {
    final studentAsync = ref.watch(studentProvider(widget.id));

    return Scaffold(
      backgroundColor: _bg,
      appBar: AppBar(
        title: const Text(
          'Student Details',
          style: TextStyle(
            color: AppColors.textWhite,
            fontWeight: FontWeight.w800,
            fontSize: 18,
            letterSpacing: -0.3,
          ),
        ),
        elevation: 0,
        scrolledUnderElevation: 0,
        backgroundColor: AppColors.primary,
        foregroundColor: AppColors.textOnPrimary,
        iconTheme: const IconThemeData(color: AppColors.textWhite),
        flexibleSpace: Container(
          decoration: BoxDecoration(
            gradient: LinearGradient(
              colors: [
                AppColors.primary,
                Color.lerp(AppColors.primary, Colors.black, 0.3)!,
              ],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
        actions: [
          IconButton(
            icon: const Icon(Icons.edit_rounded, color: AppColors.textWhite, size: 21),
            onPressed: () => context.push('/students/edit/${widget.id}'),
          ),
          const SizedBox(width: 4),
        ],
      ),
      body: SafeArea(
        child: studentAsync.when(
          loading: () => Center(
            child: CircularProgressIndicator(
              color: AppColors.primary,
              strokeWidth: 3,
            ),
          ),
          error: (err, _) => Center(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 28),
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Container(
                    width: 84,
                    height: 84,
                    decoration: BoxDecoration(
                      color: AppColors.danger.withOpacity(0.10),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.error_outline_rounded,
                        color: AppColors.danger, size: 40),
                  ),
                  const SizedBox(height: 16),
                  Text(
                    '$err',
                    textAlign: TextAlign.center,
                    maxLines: 4,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(color: _muted, fontSize: 13),
                  ),
                  const SizedBox(height: 18),
                  ElevatedButton(
                    onPressed: () => ref.invalidate(studentProvider(widget.id)),
                    style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary,
                      foregroundColor: AppColors.textWhite,
                      elevation: 0,
                      padding: const EdgeInsets.symmetric(horizontal: 28, vertical: 12),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14)),
                    ),
                    child: const Text('Retry',
                        style: TextStyle(fontWeight: FontWeight.w800)),
                  ),
                ],
              ),
            ),
          ),
          data: (student) => SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // ─── HEADER CARD ───
                _heroHeader(student),
                const SizedBox(height: 24),

                // ─── INFO SECTIONS ───
                _sectionTitle('Personal Information'),
                const SizedBox(height: 14),
                _infoRow('Student ID', student.studentId, Icons.badge),
                _infoRow('Admission No', student.admissionNo, Icons.confirmation_number),
                _infoRow('Email', student.email ?? 'Not provided', Icons.email),
                _infoRow('Phone', student.phone ?? 'Not provided', Icons.phone),
                _infoRow('Gender', student.gender ?? 'Not specified', Icons.wc),
                _infoRow('Blood Group', student.bloodGroup ?? 'Not specified', Icons.bloodtype),
                _infoRow('Date of Birth', student.dateOfBirth ?? 'Not provided', Icons.cake),
                _infoRow('Aadhar Number', student.aadharNumber ?? 'Not provided', Icons.credit_card),

                const SizedBox(height: 20),
                _sectionTitle('Academic Information'),
                const SizedBox(height: 14),
                _infoRow('Department', student.department ?? 'Not specified', Icons.school),
                _infoRow('Course', student.course ?? 'Not specified', Icons.book),
                _infoRow('Semester', '${student.semester ?? 'N/A'}', Icons.today),
                _infoRow('Roll Number', student.rollNumber ?? 'Not provided', Icons.confirmation_num),
                _infoRow('Admission Date', student.admissionDate ?? 'Not provided', Icons.login),
                _infoRow('Previous School', student.previousSchool ?? 'Not provided', Icons.school_outlined),
                _infoRow('Percentage', '${student.percentage ?? 'N/A'}%', Icons.trending_up),

                const SizedBox(height: 20),
                _loginCard(student),

                const SizedBox(height: 20),
                _enrollmentCard(student),

                const SizedBox(height: 20),
                _parentLoginCard(student),

                const SizedBox(height: 20),
                _sectionTitle('Address'),
                const SizedBox(height: 14),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(16),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _line),
                    boxShadow: [
                      BoxShadow(
                        color: const Color(0xFF2B1A20).withOpacity(0.04),
                        blurRadius: 16,
                        offset: const Offset(0, 6),
                      ),
                    ],
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Container(
                        width: 38,
                        height: 38,
                        decoration: BoxDecoration(
                          color: AppColors.primary.withOpacity(0.08),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: Icon(Icons.location_on_rounded,
                            color: AppColors.primary, size: 18),
                      ),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Padding(
                          padding: const EdgeInsets.only(top: 2),
                          child: Text(
                            student.address ?? 'Not provided',
                            style: const TextStyle(
                              color: _ink,
                              fontSize: 13.5,
                              height: 1.5,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),

                const SizedBox(height: 30),

                // ─── ACTION BUTTONS ───
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: () => context.push('/students/edit/${student.id}'),
                        icon: Icon(Icons.edit_rounded, color: AppColors.primary, size: 18),
                        label: Text('Edit Student',
                            style: TextStyle(
                                color: AppColors.primary,
                                fontWeight: FontWeight.w800)),
                        style: OutlinedButton.styleFrom(
                          backgroundColor: Colors.white,
                          side: BorderSide(color: AppColors.primary.withOpacity(0.5)),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton.icon(
                        onPressed: () => _confirmDelete(student),
                        icon: const Icon(Icons.delete_rounded,
                            color: AppColors.textWhite, size: 18),
                        label: const Text('Delete',
                            style: TextStyle(
                                color: AppColors.textWhite,
                                fontWeight: FontWeight.w800)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.danger,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(16)),
                          padding: const EdgeInsets.symmetric(vertical: 15),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // ── HERO HEADER ──────────────────────────────────────────
  Widget _heroHeader(StudentModel student) {
    final dark = Color.lerp(AppColors.primary, Colors.black, 0.38)!;
    final sColor = _statusColor(student.status);

    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        borderRadius: BorderRadius.circular(26),
        gradient: LinearGradient(
          colors: [AppColors.primary, dark],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        boxShadow: [
          BoxShadow(
            color: AppColors.primary.withOpacity(0.32),
            blurRadius: 28,
            offset: const Offset(0, 14),
          ),
        ],
      ),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(26),
        child: Stack(
          children: [
            Positioned(
              right: -40,
              top: -40,
              child: Container(
                width: 150,
                height: 150,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.07),
                ),
              ),
            ),
            Positioned(
              right: 30,
              bottom: -55,
              child: Container(
                width: 120,
                height: 120,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.05),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(3),
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      border: Border.all(
                        color: Colors.white.withOpacity(0.5),
                        width: 2,
                      ),
                    ),
                    child: CircleAvatar(
                      radius: 36,
                      backgroundColor: AppColors.textWhite.withOpacity(0.2),
                      backgroundImage: student.photoUrl != null
                          ? NetworkImage(student.photoUrl!)
                          : null,
                      child: student.photoUrl == null
                          ? const Icon(Icons.person_rounded,
                              size: 36, color: AppColors.textWhite)
                          : null,
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          student.name,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                            color: AppColors.textWhite,
                            fontSize: 20,
                            fontWeight: FontWeight.w900,
                            letterSpacing: -0.5,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          '${student.studentId} · ${student.admissionNo}',
                          style: const TextStyle(
                            color: Color(0xCCFFFFFF),
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        const SizedBox(height: 10),
                        Container(
                          padding: const EdgeInsets.symmetric(
                              horizontal: 10, vertical: 5),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(30),
                          ),
                          child: Row(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Container(
                                width: 6,
                                height: 6,
                                decoration: BoxDecoration(
                                  shape: BoxShape.circle,
                                  color: sColor,
                                ),
                              ),
                              const SizedBox(width: 5),
                              Text(
                                student.status.replaceAll('_', ' '),
                                style: TextStyle(
                                  color: sColor,
                                  fontSize: 10,
                                  fontWeight: FontWeight.w900,
                                  letterSpacing: 0.3,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ── SECTION TITLE ────────────────────────────────────────
  Widget _sectionTitle(String title) {
    return Row(
      children: [
        Container(
          width: 4,
          height: 18,
          decoration: BoxDecoration(
            color: AppColors.primary,
            borderRadius: BorderRadius.circular(4),
          ),
        ),
        const SizedBox(width: 10),
        Text(
          title,
          style: const TextStyle(
            color: _ink,
            fontWeight: FontWeight.w800,
            fontSize: 17,
            letterSpacing: -0.3,
          ),
        ),
      ],
    );
  }

  // ── INFO ROW ─────────────────────────────────────────────
  Widget _infoRow(String label, String value, IconData icon) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line, width: 1),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B1A20).withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
              color: AppColors.primary.withOpacity(0.08),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(icon, color: AppColors.primary, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  label,
                  style: const TextStyle(
                    color: _muted,
                    fontSize: 10.5,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.2,
                  ),
                ),
                const SizedBox(height: 3),
                Text(
                  value,
                  style: const TextStyle(
                    color: _ink,
                    fontSize: 13.5,
                    fontWeight: FontWeight.w800,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Color _statusColor(String status) {
    switch (status.toUpperCase()) {
      case 'ACTIVE': return Colors.green;
      case 'ON_LEAVE': return Colors.orange;
      case 'SUSPENDED': return Colors.red;
      case 'GRADUATED': return Colors.purple;
      case 'DROPPED_OUT': return Colors.grey;
      case 'TERMINATED': return Colors.redAccent;
      default: return AppColors.textMuted;
    }
  }

  // ── LOGIN & SECURITY ─────────────────────────────────────
  Widget _loginCard(StudentModel student) {
    final has = student.hasUserAccount;
    final accent = has ? const Color(0xFF2E9E5B) : const Color(0xFFB7791F);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        _sectionTitle('Login & Security'),
        const SizedBox(height: 14),
        Container(
          width: double.infinity,
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(18),
            border: Border.all(color: _line),
            boxShadow: [
              BoxShadow(
                color: const Color(0xFF2B1A20).withOpacity(0.04),
                blurRadius: 16,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: accent.withOpacity(0.12),
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(has ? Icons.verified_user_rounded : Icons.lock_outline_rounded, color: accent, size: 18),
                  ),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(has ? 'Login account active' : 'No login account',
                            style: const TextStyle(color: _ink, fontSize: 13.5, fontWeight: FontWeight.w800)),
                        const SizedBox(height: 2),
                        Text(
                          has ? (student.email ?? 'Account linked') : 'Generate credentials so the student can sign in',
                          style: const TextStyle(color: _muted, fontSize: 11.5),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 14),
              SizedBox(
                width: double.infinity,
                child: has
                    ? OutlinedButton.icon(
                        onPressed: () => _resetPasswordDialog(student),
                        icon: const Icon(Icons.password_rounded, size: 17, color: AppColors.primary),
                        label: const Text('Reset Password',
                            style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800)),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          side: BorderSide(color: AppColors.primary.withOpacity(0.5)),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      )
                    : ElevatedButton.icon(
                        onPressed: () => _generateLoginDialog(student),
                        icon: const Icon(Icons.vpn_key_rounded, size: 17, color: AppColors.textWhite),
                        label: const Text('Generate Login',
                            style: TextStyle(color: AppColors.textWhite, fontWeight: FontWeight.w800)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          elevation: 0,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  // ── ENROLLMENT ───────────────────────────────────────────
  Widget _enrollmentCard(StudentModel student) {
    final async = ref.watch(studentEnrollmentsProvider(student.id));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _sectionTitle('Enrollment'),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _openEnrollDialog(student),
              icon: const Icon(Icons.add_rounded, size: 17, color: AppColors.primary),
              label: const Text('Enroll',
                  style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800)),
            ),
          ],
        ),
        const SizedBox(height: 12),
        async.when(
          loading: () => Container(
            width: double.infinity,
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(18),
                border: Border.all(color: _line)),
            child: const Center(
                child: SizedBox(
                    width: 22,
                    height: 22,
                    child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary))),
          ),
          error: (e, _) => _infoRow('Enrollment', 'Could not load: $e', Icons.error_outline),
          data: (list) {
            if (list.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(18),
                    border: Border.all(color: _line)),
                child: const Row(
                  children: [
                    Icon(Icons.info_outline_rounded, size: 16, color: _muted),
                    SizedBox(width: 10),
                    Expanded(
                        child: Text('Not enrolled in any class yet. Tap "Enroll" to link a course + semester.',
                            style: TextStyle(color: _muted, fontSize: 12))),
                  ],
                ),
              );
            }
            return Column(children: list.map((e) => _enrollmentTile(e, student)).toList());
          },
        ),
      ],
    );
  }

  Widget _enrollmentTile(EnrollmentModel e, StudentModel student) {
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
      ),
      child: Row(
        children: [
          Container(
            width: 38,
            height: 38,
            decoration: BoxDecoration(
                color: AppColors.primary.withOpacity(0.08),
                borderRadius: BorderRadius.circular(12)),
            child: const Icon(Icons.class_rounded, color: AppColors.primary, size: 18),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(e.courseName ?? e.courseCode ?? 'Course',
                    style: const TextStyle(color: _ink, fontSize: 13.5, fontWeight: FontWeight.w800)),
                const SizedBox(height: 2),
                Text('${e.semesterLabel} • ${e.academicYear}',
                    style: const TextStyle(color: _muted, fontSize: 11.5)),
              ],
            ),
          ),
          IconButton(
            onPressed: () => _confirmRemoveEnrollment(student, e),
            icon: const Icon(Icons.delete_outline_rounded, color: AppColors.danger, size: 19),
          ),
        ],
      ),
    );
  }

  void _toast(String msg, Color color) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(msg), backgroundColor: color, behavior: SnackBarBehavior.floating),
    );
  }

  Future<void> _generateLoginDialog(StudentModel student) async {
    final emailCtrl = TextEditingController(text: student.email ?? '');
    final passCtrl = TextEditingController();
    bool obscure = true;
    bool busy = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('Generate Login',
                style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('Create sign-in credentials for this student (role: Student).',
                    style: TextStyle(color: _muted, fontSize: 12)),
                const SizedBox(height: 14),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                      labelText: 'Email', border: OutlineInputBorder()),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: 'Password (min 6)',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(obscure ? Icons.visibility : Icons.visibility_off, size: 20),
                      onPressed: () => setLocal(() => obscure = !obscure),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                  onPressed: busy ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        final email = emailCtrl.text.trim();
                        final pass = passCtrl.text;
                        if (email.isEmpty || pass.length < 6) {
                          _toast('Enter email and a password (min 6)', AppColors.danger);
                          return;
                        }
                        setLocal(() => busy = true);
                        try {
                          final res = await ref
                              .read(studentRepositoryProvider)
                              .createStudentLogin(student.id, email: email, password: pass);
                          if (ctx.mounted) Navigator.pop(ctx);
                          ref.invalidate(studentProvider(student.id));
                          _toast('Login created: ${res['email'] ?? email}', const Color(0xFF2E9E5B));
                        } catch (e) {
                          if (ctx.mounted) setLocal(() => busy = false);
                          _toast('Failed: $e', AppColors.danger);
                        }
                      },
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary, elevation: 0),
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Create',
                        style: TextStyle(
                            color: AppColors.textWhite, fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _generateParentLoginDialog(StudentModel student) async {
    final emailCtrl = TextEditingController(text: student.parentEmail ?? '');
    final passCtrl = TextEditingController();
    bool obscure = true;
    bool busy = false;
    String? mode; // 'new' | 'existing'

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: Text(
              mode == null ? 'Link Parent Account' : (mode == 'new' ? 'Create Parent Account' : 'Link Existing Parent'),
              style: const TextStyle(fontWeight: FontWeight.w800, color: _ink),
            ),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                if (mode == null) ...[
                  const Text(
                      'Choose how to link a parent to this student:',
                      style: TextStyle(color: _muted, fontSize: 12)),
                  const SizedBox(height: 12),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: () => setLocal(() => mode = 'new'),
                      icon: const Icon(Icons.person_add_rounded, size: 18),
                      label: const Text('New Parent Account',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: BorderSide(color: AppColors.primary.withOpacity(0.5)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                  const SizedBox(height: 8),
                  SizedBox(
                    width: double.infinity,
                    height: 44,
                    child: OutlinedButton.icon(
                      onPressed: () => setLocal(() => mode = 'existing'),
                      icon: const Icon(Icons.person_rounded, size: 18),
                      label: const Text('Link Existing Parent Account',
                          style: TextStyle(fontWeight: FontWeight.w700)),
                      style: OutlinedButton.styleFrom(
                        foregroundColor: AppColors.primary,
                        side: BorderSide(color: AppColors.primary.withOpacity(0.5)),
                        shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(10)),
                      ),
                    ),
                  ),
                ] else ...[
                  if (mode == 'new') ...[
                    const Text(
                        'Create sign-in credentials for the parent/guardian (role: Parent).',
                        style: TextStyle(color: _muted, fontSize: 12)),
                    const SizedBox(height: 14),
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                          labelText: 'Parent Email', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: passCtrl,
                      obscureText: obscure,
                      decoration: InputDecoration(
                        labelText: 'Password (min 6)',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(obscure ? Icons.visibility : Icons.visibility_off, size: 20),
                          onPressed: () => setLocal(() => obscure = !obscure),
                        ),
                      ),
                    ),
                  ],
                  if (mode == 'existing') ...[
                    const Text(
                        'Enter existing parent account credentials to link this student.',
                        style: TextStyle(color: _muted, fontSize: 12)),
                    const SizedBox(height: 14),
                    TextField(
                      controller: emailCtrl,
                      keyboardType: TextInputType.emailAddress,
                      decoration: const InputDecoration(
                          labelText: 'Parent Email', border: OutlineInputBorder()),
                    ),
                    const SizedBox(height: 12),
                    TextField(
                      controller: passCtrl,
                      obscureText: obscure,
                      decoration: InputDecoration(
                        labelText: 'Parent Password',
                        border: const OutlineInputBorder(),
                        suffixIcon: IconButton(
                          icon: Icon(obscure ? Icons.visibility : Icons.visibility_off, size: 20),
                          onPressed: () => setLocal(() => obscure = !obscure),
                        ),
                      ),
                    ),
                  ],
                ],
              ],
            ),
            actions: [
              if (mode == null) ...[
                TextButton(
                    onPressed: busy ? null : () => Navigator.pop(ctx),
                    child: const Text('Cancel')),
              ] else ...[
                TextButton(
                    onPressed: busy ? null : () => setLocal(() => mode = null),
                    child: const Text('Back')),
                const SizedBox(width: 8),
                ElevatedButton(
                  onPressed: busy
                      ? null
                      : () async {
                          final email = emailCtrl.text.trim();
                          final pass = passCtrl.text;
                          if (email.isEmpty || pass.length < 6) {
                            _toast('Enter email and a password (min 6)', AppColors.danger);
                            return;
                          }
                          setLocal(() => busy = true);
                          try {
                            if (mode == 'new') {
                              final res = await ref
                                  .read(studentRepositoryProvider)
                                  .createParentLogin(student.id,
                                      email: email, password: pass);
                              _toast('Parent account created: ${res['email'] ?? email}',
                                  const Color(0xFF2E9E5B));
                            } else {
                              final res = await ref
                              .read(studentRepositoryProvider)
                                  .linkParentToStudent(student.id,
                                      parentEmail: email,
                                      parentPassword: pass,
                                      relation: 'Parent');
                                if (res['wasAlreadyLinked'] == true) {
                                  _toast('Already linked to this student',
                                      const Color(0xFF2E9E5B));
                                } else if (res['isLinkedToOtherStudents'] == true) {
                                  final others = (res['otherStudents'] as List?)
                                      ?.map((l) => '${l['name']} (${l['rollNumber']})')
                                      .join(', ') ?? '';
                                  final ok = await showDialog<bool>(
                                    context: ctx,
                                    builder: (c) => AlertDialog(
                                      title: const Text('Parent linked to other students'),
                                      content: Text(
                                          'This parent is also linked to: $others\n\nLink anyway?'),
                                    ),
                                  );
                                  if (ok == true) {
                                    _toast('Parent linked: ${res['parentName'] ?? email}',
                                        const Color(0xFF2E9E5B));
                                  } else {
                                    _toast('Link cancelled', AppColors.textMuted);
                                  }
                                } else {
                                  _toast('Parent linked: ${res['parentName'] ?? email}',
                                      const Color(0xFF2E9E5B));
                                }
                            }
                            if (ctx.mounted) Navigator.pop(ctx);
                            ref.invalidate(studentProvider(student.id));
                            ref.invalidate(studentParentsProvider(student.id));
                          } catch (e) {
                            if (ctx.mounted) setLocal(() => busy = false);
                            _toast('Failed: $e', AppColors.danger);
                          }
                        },
                  style: ElevatedButton.styleFrom(
                      backgroundColor: AppColors.primary, elevation: 0),
                  child: busy
                      ? const SizedBox(
                          width: 18,
                          height: 18,
                          child: CircularProgressIndicator(
                          strokeWidth: 2, color: Colors.white))
                      : Text(mode == 'new' ? 'Create' : 'Link',
                          style: TextStyle(
                              color: AppColors.textWhite,
                              fontWeight: FontWeight.w800)),
                ),
              ],
            ],
          );
        },
      ),
    );
  }

  Future<void> _resetPasswordDialog(StudentModel student) async {
    final passCtrl = TextEditingController();
    bool obscure = true;
    bool busy = false;
    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('Reset Password',
                style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
            content: TextField(
              controller: passCtrl,
              obscureText: obscure,
              decoration: InputDecoration(
                labelText: 'New password (min 6)',
                border: const OutlineInputBorder(),
                suffixIcon: IconButton(
                  icon: Icon(obscure ? Icons.visibility : Icons.visibility_off, size: 20),
                  onPressed: () => setLocal(() => obscure = !obscure),
                ),
              ),
            ),
            actions: [
              TextButton(
                  onPressed: busy ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        final pass = passCtrl.text;
                        if (pass.length < 6) {
                          _toast('Password must be at least 6 characters', AppColors.danger);
                          return;
                        }
                        setLocal(() => busy = true);
                        try {
                          await ref
                              .read(studentRepositoryProvider)
                              .resetStudentPassword(student.id, password: pass);
                          if (ctx.mounted) Navigator.pop(ctx);
                          _toast('Password reset', const Color(0xFF2E9E5B));
                        } catch (e) {
                          if (ctx.mounted) setLocal(() => busy = false);
                          _toast('Failed: $e', AppColors.danger);
                        }
                      },
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary, elevation: 0),
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Reset',
                        style: TextStyle(
                            color: AppColors.textWhite, fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );
  }

  // ── PARENT / GUARDIAN LOGIN ────────────────────────────────
  Widget _parentLoginCard(StudentModel student) {
    final async = ref.watch(studentParentsProvider(student.id));
    final hasParents = async.hasValue && (async.value?.isNotEmpty ?? false);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(
          children: [
            _sectionTitle('Parent / Guardian'),
            const Spacer(),
            TextButton.icon(
              onPressed: () => _generateParentLoginDialog(student),
              icon: const Icon(Icons.add_rounded, size: 17, color: AppColors.primary),
              label: Text(
                hasParents ? 'Update Login' : 'Create Parent Login',
                style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800),
              ),
            ),
          ],
        ),
        const SizedBox(height: 14),
        _infoRow('Name', student.parentName ?? 'Not provided', Icons.person),
        _infoRow('Phone', student.parentPhone ?? 'Not provided', Icons.phone),
        _infoRow('Email', student.parentEmail ?? 'Not provided', Icons.email),
        _infoRow('Occupation', student.parentOccupation ?? 'Not provided', Icons.work),
        _infoRow('Emergency Contact', student.emergencyContact ?? 'Not provided', Icons.emergency),
        const SizedBox(height: 10),
        async.when(
          loading: () => Container(
            width: double.infinity,
            padding: const EdgeInsets.symmetric(vertical: 18),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(18),
              border: Border.all(color: _line),
            ),
            child: const Center(
              child: SizedBox(
                width: 22,
                height: 22,
                child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.primary),
              ),
            ),
          ),
          error: (e, _) => _infoRow('Parent Login', 'Could not load: $e', Icons.error_outline),
          data: (parents) {
            if (parents.isEmpty) {
              return Container(
                width: double.infinity,
                padding: const EdgeInsets.all(16),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(18),
                  border: Border.all(color: _line),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'No parent login linked yet. Create one so the parent can sign in.',
                      style: TextStyle(color: _muted, fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    SizedBox(
                      width: double.infinity,
                      height: 46,
                      child: ElevatedButton.icon(
                        onPressed: () => _generateParentLoginDialog(student),
                        icon: const Icon(Icons.vpn_key_rounded, size: 17, color: AppColors.textWhite),
                        label: const Text('Create Parent Login',
                            style: TextStyle(color: AppColors.textWhite, fontWeight: FontWeight.w800)),
                        style: ElevatedButton.styleFrom(
                          backgroundColor: AppColors.primary,
                          elevation: 0,
                          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
                        ),
                      ),
                    ),
                  ],
                ),
              );
            }
            return Column(children: parents.map((p) => _parentLoginTile(student, p)).toList());
          },
        ),
      ],
    );
  }

  Widget _parentLoginTile(StudentModel student, Map<String, dynamic> parent) {
    final id = parent['id'] as String?;
    final name = parent['name'] as String? ?? 'Parent';
    final email = parent['email'] as String? ?? '';
    final active = parent['isActive'] == true;
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(18),
        border: Border.all(color: _line),
        boxShadow: [
          BoxShadow(
            color: const Color(0xFF2B1A20).withOpacity(0.04),
            blurRadius: 16,
            offset: const Offset(0, 6),
          ),
        ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(
                width: 38,
                height: 38,
                decoration: BoxDecoration(
                  color: AppColors.primary.withOpacity(0.08),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: const Icon(Icons.person_rounded, color: AppColors.primary, size: 18),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(color: _ink, fontSize: 13.5, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 2),
                    Text(email, style: const TextStyle(color: _muted, fontSize: 11.5)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 12),
          SizedBox(
            width: double.infinity,
            child: OutlinedButton.icon(
              onPressed: id == null
                  ? null
                  : () => _changeParentLoginDialog(student, id, name, email),
              icon: const Icon(Icons.lock_outline_rounded, size: 17, color: AppColors.primary),
              label: const Text('Update Login',
                  style: TextStyle(color: AppColors.primary, fontWeight: FontWeight.w800)),
              style: OutlinedButton.styleFrom(
                padding: const EdgeInsets.symmetric(vertical: 12),
                side: BorderSide(color: AppColors.primary.withOpacity(0.5)),
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
              ),
            ),
          ),
          if (!active) ...[
            const SizedBox(height: 8),
            const Text('This parent account is deactivated.',
                style: TextStyle(color: AppColors.danger, fontSize: 11.5)),
          ],
        ],
      ),
    );
  }

  Future<void> _changeParentLoginDialog(
    StudentModel student,
    String parentId,
    String name,
    String email,
  ) async {
    final emailCtrl = TextEditingController(text: email);
    final passCtrl = TextEditingController();
    bool obscure = true;
    bool busy = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('Update Parent Login',
                style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
            content: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('$name — update the sign-in email and/or password.',
                    style: const TextStyle(color: _muted, fontSize: 12)),
                const SizedBox(height: 14),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(
                    labelText: 'Email',
                    border: OutlineInputBorder(),
                  ),
                ),
                const SizedBox(height: 12),
                TextField(
                  controller: passCtrl,
                  obscureText: obscure,
                  decoration: InputDecoration(
                    labelText: 'New password (leave blank to keep)',
                    border: const OutlineInputBorder(),
                    suffixIcon: IconButton(
                      icon: Icon(obscure ? Icons.visibility : Icons.visibility_off, size: 20),
                      onPressed: () => setLocal(() => obscure = !obscure),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              TextButton(
                onPressed: busy ? null : () => Navigator.pop(ctx),
                child: const Text('Cancel'),
              ),
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        final newEmail = emailCtrl.text.trim();
                        final pass = passCtrl.text;
                        final hasEmail = newEmail.isNotEmpty && newEmail != email;
                        final hasPass = pass.isNotEmpty;
                        if (!hasEmail && !hasPass) {
                          _toast('Enter an email, a password, or both', AppColors.danger);
                          return;
                        }
                        if (hasPass && pass.length < 6) {
                          _toast('Password must be at least 6 characters', AppColors.danger);
                          return;
                        }
                        setLocal(() => busy = true);
                        try {
                          await ref.read(parentManagementRepositoryProvider).updateParent(
                            parentId,
                            email: hasEmail ? newEmail : null,
                            password: hasPass ? pass : null,
                          );
                          if (ctx.mounted) Navigator.pop(ctx);
                          ref.invalidate(studentParentsProvider(student.id));
                          ref.invalidate(studentProvider(student.id));
                          _toast('Parent login updated', const Color(0xFF2E9E5B));
                        } catch (e) {
                          if (ctx.mounted) setLocal(() => busy = false);
                          _toast('Failed: $e', AppColors.danger);
                        }
                      },
                style: ElevatedButton.styleFrom(
                  backgroundColor: AppColors.primary,
                  elevation: 0,
                ),
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Update',
                        style: TextStyle(
                            color: AppColors.textWhite, fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );
    emailCtrl.dispose();
    passCtrl.dispose();
  }

  Future<void> _openEnrollDialog(StudentModel student) async {
    final cid = widget.collegeId ?? ref.read(authProvider).user?.collegeId;
    if (cid == null || cid.isEmpty) {
      _toast('No college context', AppColors.danger);
      return;
    }
    final academic = ref.read(collegeAcademicProvider.notifier);
    await academic.loadOfferings(cid);
    final offerings = List<CourseOffering>.from(academic.offerings);
    if (offerings.isEmpty) {
      _toast('No course offerings. Create one under Academic → Course Offerings.',
          AppColors.danger);
      return;
    }

    CourseOffering selOffering = offerings.first;
    final now = DateTime.now();
    final yearCtrl = TextEditingController(
        text: selOffering.academicYearName.isNotEmpty
            ? selOffering.academicYearName
            : '${now.year}-${now.year + 1}');

    await academic.loadSemesters(cid, courseOfferingId: selOffering.id);
    List<Semester> semesters = List<Semester>.from(academic.semesters);
    Semester? selSemester = semesters.isNotEmpty ? semesters.first : null;
    bool busy = false;

    await showDialog(
      context: context,
      builder: (ctx) => StatefulBuilder(
        builder: (ctx, setLocal) {
          return AlertDialog(
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
            title: const Text('Enroll Student',
                style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Link this student to a course offering + semester for an academic year.',
                      style: TextStyle(color: _muted, fontSize: 12)),
                  const SizedBox(height: 14),
                  DropdownButtonFormField<CourseOffering>(
                    value: selOffering,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Course Offering', border: OutlineInputBorder()),
                    items: offerings
                        .map((o) => DropdownMenuItem(
                              value: o,
                              child: Text(
                                '${o.courseCode.isNotEmpty ? o.courseCode : o.courseName} • ${o.yearLabel}',
                                overflow: TextOverflow.ellipsis,
                                style: const TextStyle(fontSize: 12.5),
                              ),
                            ))
                        .toList(),
                    onChanged: (v) async {
                      if (v == null) return;
                      setLocal(() {
                        selOffering = v;
                        selSemester = null;
                        semesters = [];
                        busy = true;
                        if (v.academicYearName.isNotEmpty) yearCtrl.text = v.academicYearName;
                      });
                      await academic.loadSemesters(cid, courseOfferingId: v.id);
                      if (ctx.mounted) {
                        setLocal(() {
                          semesters = List<Semester>.from(academic.semesters);
                          selSemester = semesters.isNotEmpty ? semesters.first : null;
                          busy = false;
                        });
                      }
                    },
                  ),
                  const SizedBox(height: 12),
                  DropdownButtonFormField<Semester>(
                    value: selSemester,
                    isExpanded: true,
                    decoration: const InputDecoration(
                        labelText: 'Semester', border: OutlineInputBorder()),
                    items: semesters
                        .map((s) => DropdownMenuItem(
                              value: s,
                              child: Text(s.name,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5)),
                            ))
                        .toList(),
                    onChanged: (v) => setLocal(() => selSemester = v),
                  ),
                  const SizedBox(height: 12),
                  TextField(
                    controller: yearCtrl,
                    decoration: const InputDecoration(
                        labelText: 'Academic Year',
                        hintText: 'e.g. 2025-2026',
                        border: OutlineInputBorder()),
                  ),
                  if (busy) ...[
                    const SizedBox(height: 10),
                    const LinearProgressIndicator(minHeight: 2),
                  ],
                ],
              ),
            ),
            actions: [
              TextButton(
                  onPressed: busy ? null : () => Navigator.pop(ctx),
                  child: const Text('Cancel')),
              ElevatedButton(
                onPressed: busy
                    ? null
                    : () async {
                        if (selSemester == null) {
                          _toast('Select a semester', AppColors.danger);
                          return;
                        }
                        if (yearCtrl.text.trim().isEmpty) {
                          _toast('Enter academic year', AppColors.danger);
                          return;
                        }
                        setLocal(() => busy = true);
                        try {
                          await ref.read(studentRepositoryProvider).enrollStudent(
                                student.id,
                                academicYear: yearCtrl.text.trim(),
                                courseId: selOffering.courseId,
                                semesterId: selSemester!.id,
                              );
                          if (ctx.mounted) Navigator.pop(ctx);
                          ref.invalidate(studentEnrollmentsProvider(student.id));
                          _toast('Student enrolled', const Color(0xFF2E9E5B));
                        } catch (e) {
                          if (ctx.mounted) setLocal(() => busy = false);
                          _toast('Enroll failed: $e', AppColors.danger);
                        }
                      },
                style: ElevatedButton.styleFrom(
                    backgroundColor: AppColors.primary, elevation: 0),
                child: busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                    : const Text('Enroll',
                        style: TextStyle(
                            color: AppColors.textWhite, fontWeight: FontWeight.w800)),
              ),
            ],
          );
        },
      ),
    );
  }

  Future<void> _confirmRemoveEnrollment(StudentModel student, EnrollmentModel e) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Remove enrollment?',
            style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
        content: Text(
            'Remove ${e.courseName ?? e.courseCode ?? 'this course'} (${e.semesterLabel}, ${e.academicYear}) from this student?',
            style: const TextStyle(color: _muted, fontSize: 13)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger, elevation: 0),
            child: const Text('Remove',
                style: TextStyle(color: AppColors.textWhite, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(studentRepositoryProvider).removeEnrollment(student.id, e.id);
      ref.invalidate(studentEnrollmentsProvider(student.id));
      _toast('Enrollment removed', const Color(0xFF2E9E5B));
    } catch (err) {
      _toast('Failed: $err', AppColors.danger);
    }
  }

  Future<void> _confirmDelete(StudentModel student) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
        title: const Text('Delete student?',
            style: TextStyle(fontWeight: FontWeight.w800, color: _ink)),
        content: Text(
            'Permanently delete ${student.name} (${student.studentId})? This also removes their login, enrollments, attendance and fee records and cannot be undone.',
            style: const TextStyle(color: _muted, fontSize: 13)),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false), child: const Text('Cancel')),
          ElevatedButton(
            onPressed: () => Navigator.pop(ctx, true),
            style: ElevatedButton.styleFrom(
                backgroundColor: AppColors.danger, elevation: 0),
            child: const Text('Delete',
                style: TextStyle(color: AppColors.textWhite, fontWeight: FontWeight.w800)),
          ),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await ref.read(studentRepositoryProvider).deleteStudent(
            student.id,
            overrideCollegeId: widget.collegeId,
          );
      ref.invalidate(studentListProvider);
      ref.invalidate(studentStatsProvider);
      if (!mounted) return;
      _toast('Student deleted', const Color(0xFF2E9E5B));
      if (context.canPop()) {
        context.pop();
      } else {
        Navigator.of(context).pop();
      }
    } catch (err) {
      _toast('Failed: $err', AppColors.danger);
    }
  }
}

// Provider for single student
final studentProvider = FutureProvider.family<StudentModel, String>((ref, id) async {
  final repo = ref.read(studentRepositoryProvider);
  return repo.getStudent(id);
});