import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import '../../../../../core/theme/super_admin_theme.dart';
import '../../../../../shared/widgets/super_admin/sa_data_table.dart';
import '../../../../../core/network/dio_client.dart';

// ============================================================
// PROVIDER
// ============================================================

final platformUsersProvider =
    FutureProvider.autoDispose<List<dynamic>>((ref) async {
  final res = await DioClient.instance.client.get(
    '/schools/super-admin/users',
  );

  return (res.data as List?) ?? [];
});

// ============================================================
// PAGE
// ============================================================

class PlatformUsersPage extends ConsumerStatefulWidget {
  const PlatformUsersPage({super.key});

  @override
  ConsumerState<PlatformUsersPage> createState() => _PlatformUsersPageState();
}

class _PlatformUsersPageState extends ConsumerState<PlatformUsersPage> {
  final TextEditingController _searchController = TextEditingController();
  String _search = '';

  bool _isUpdating = false;

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  // ============================================================
  // HELPERS
  // ============================================================

  void _showMessage(String message, {bool isError = false}) {
    if (!mounted) return;

    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message),
        backgroundColor:
            isError ? SuperAdminTheme.danger : SuperAdminTheme.success,
      ),
    );
  }

  String _getErrorMessage(dynamic error) {
    try {
      final response = error.response;

      if (response != null) {
        final data = response.data;

        if (data is Map) {
          return (data['message'] ?? 'Something went wrong').toString();
        }
      }
    } catch (_) {}

    return error.toString();
  }

  String _formatDate(dynamic value) {
    if (value == null) return 'N/A';

    try {
      return DateFormat('MMM dd, yyyy').format(
        DateTime.parse(value.toString()).toLocal(),
      );
    } catch (_) {
      return 'N/A';
    }
  }

  String _getName(dynamic item) {
    final name = item['name']?.toString().trim() ?? '';
    return name.isEmpty ? 'Unnamed Admin' : name;
  }

  // ============================================================
  // EDIT ADMIN DETAILS
  // PUT /schools/:schoolId/admin/:userId
  // ============================================================

  Future<void> _editAdmin(Map<String, dynamic> item) async {
    final nameController = TextEditingController(
      text: item['name']?.toString() ?? '',
    );

    final emailController = TextEditingController(
      text: item['email']?.toString() ?? '',
    );

    final phoneController = TextEditingController(
      text: item['phone']?.toString() ?? '',
    );

    final formKey = GlobalKey<FormState>();

    try {
      final result = await showDialog<Map<String, String>>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          return AlertDialog(
            title: const Text(
              'Edit Institution Admin',
              style: TextStyle(fontWeight: FontWeight.bold),
            ),
            content: SizedBox(
              width: 420,
              child: Form(
                key: formKey,
                child: SingleChildScrollView(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      TextFormField(
                        controller: nameController,
                        decoration: const InputDecoration(
                          labelText: 'Admin Name',
                          prefixIcon: Icon(Icons.person_outline),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter admin name';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: emailController,
                        keyboardType: TextInputType.emailAddress,
                        decoration: const InputDecoration(
                          labelText: 'Email Address',
                          prefixIcon: Icon(Icons.email_outlined),
                          border: OutlineInputBorder(),
                        ),
                        validator: (value) {
                          if (value == null || value.trim().isEmpty) {
                            return 'Enter email address';
                          }

                          if (!RegExp(
                            r'^[^@\s]+@[^@\s]+\.[^@\s]+$',
                          ).hasMatch(value.trim())) {
                            return 'Enter a valid email address';
                          }

                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: phoneController,
                        keyboardType: TextInputType.phone,
                        decoration: const InputDecoration(
                          labelText: 'Phone Number',
                          prefixIcon: Icon(Icons.phone_outlined),
                          border: OutlineInputBorder(),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            actions: [
              TextButton(
                onPressed: () {
                  Navigator.pop(dialogContext);
                },
                child: const Text('Cancel'),
              ),
              ElevatedButton.icon(
                icon: const Icon(Icons.save),
                label: const Text('Save Changes'),
                onPressed: () {
                  if (formKey.currentState!.validate()) {
                    Navigator.pop(
                      dialogContext,
                      {
                        'name': nameController.text.trim(),
                        'email': emailController.text.trim(),
                        'phone': phoneController.text.trim(),
                      },
                    );
                  }
                },
              ),
            ],
          );
        },
      );

      if (result == null) return;

      final userId = item['id']?.toString();

      final schoolId =
          item['schoolId']?.toString() ?? item['school']?['id']?.toString();

      if (userId == null ||
          userId.isEmpty ||
          schoolId == null ||
          schoolId.isEmpty) {
        _showMessage(
          'Admin ID or Institution ID is missing.',
          isError: true,
        );
        return;
      }

      setState(() => _isUpdating = true);

      await DioClient.instance.client.put(
        '/schools/$schoolId/admin/$userId',
        data: {
          'name': result['name'],
          'email': result['email'],
          'phone': result['phone'],
        },
      );

      if (!mounted) return;

      ref.invalidate(platformUsersProvider);

      _showMessage('Admin details updated successfully.');
    } catch (e) {
      _showMessage(
        'Failed to update admin: ${_getErrorMessage(e)}',
        isError: true,
      );
    } finally {
      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  // ============================================================
  // RESET PASSWORD
  // POST /users/:userId/reset-password
  // ============================================================

  Future<void> _resetPassword(Map<String, dynamic> item) async {
    final passwordController = TextEditingController();
    final confirmController = TextEditingController();

    final formKey = GlobalKey<FormState>();

    try {
      final confirmed = await showDialog<bool>(
        context: context,
        barrierDismissible: false,
        builder: (dialogContext) {
          bool hidePassword = true;
          bool hideConfirmPassword = true;

          return StatefulBuilder(
            builder: (context, setDialogState) {
              return AlertDialog(
                title: const Text(
                  'Reset Password',
                  style: TextStyle(fontWeight: FontWeight.bold),
                ),
                content: SizedBox(
                  width: 420,
                  child: Form(
                    key: formKey,
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Set a new password for ${_getName(item)}.',
                          style: const TextStyle(
                            color: SuperAdminTheme.textMuted,
                          ),
                        ),
                        const SizedBox(height: 20),
                        TextFormField(
                          controller: passwordController,
                          obscureText: hidePassword,
                          decoration: InputDecoration(
                            labelText: 'New Password',
                            prefixIcon: const Icon(Icons.lock_outline),
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              icon: Icon(
                                hidePassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                              onPressed: () {
                                setDialogState(() {
                                  hidePassword = !hidePassword;
                                });
                              },
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Enter new password';
                            }

                            if (value.length < 6) {
                              return 'Minimum 6 characters required';
                            }

                            return null;
                          },
                        ),
                        const SizedBox(height: 16),
                        TextFormField(
                          controller: confirmController,
                          obscureText: hideConfirmPassword,
                          decoration: InputDecoration(
                            labelText: 'Confirm Password',
                            prefixIcon: const Icon(Icons.lock_reset),
                            border: const OutlineInputBorder(),
                            suffixIcon: IconButton(
                              icon: Icon(
                                hideConfirmPassword
                                    ? Icons.visibility
                                    : Icons.visibility_off,
                              ),
                              onPressed: () {
                                setDialogState(() {
                                  hideConfirmPassword = !hideConfirmPassword;
                                });
                              },
                            ),
                          ),
                          validator: (value) {
                            if (value == null || value.isEmpty) {
                              return 'Confirm new password';
                            }

                            if (value != passwordController.text) {
                              return 'Passwords do not match';
                            }

                            return null;
                          },
                        ),
                      ],
                    ),
                  ),
                ),
                actions: [
                  TextButton(
                    onPressed: () {
                      Navigator.pop(dialogContext, false);
                    },
                    child: const Text('Cancel'),
                  ),
                  ElevatedButton.icon(
                    icon: const Icon(Icons.key),
                    label: const Text('Reset Password'),
                    onPressed: () {
                      if (formKey.currentState!.validate()) {
                        Navigator.pop(dialogContext, true);
                      }
                    },
                  ),
                ],
              );
            },
          );
        },
      );

      if (confirmed != true) return;

      final userId = item['id']?.toString();

      if (userId == null || userId.isEmpty) {
        _showMessage('Admin ID is missing.', isError: true);
        return;
      }

      setState(() => _isUpdating = true);

      await DioClient.instance.client.post(
        '/users/$userId/reset-password',
        data: {
          'newPassword': passwordController.text,
        },
      );

      if (!mounted) return;

      _showMessage('Password reset successfully.');
    } catch (e) {
      _showMessage(
        'Password reset failed: ${_getErrorMessage(e)}',
        isError: true,
      );
    } finally {
      passwordController.dispose();
      confirmController.dispose();

      if (mounted) {
        setState(() => _isUpdating = false);
      }
    }
  }

  // ============================================================
  // REFRESH
  // ============================================================

  Future<void> _refreshUsers() async {
    ref.invalidate(platformUsersProvider);
    await ref.read(platformUsersProvider.future);
  }

  Widget _buildMobileAdminCard(Map<String, dynamic> admin) {
    final name = _getName(admin);
    final avatar = admin['avatarUrl']?.toString();
    final status = (admin['status'] ?? 'UNKNOWN').toString().toUpperCase();
    final active = status == 'ACTIVE';
    final role = admin['role']?.toString() ?? 'ADMIN';
    final school = admin['school']?['name']?.toString() ?? 'N/A';
    final email = admin['email']?.toString() ?? 'N/A';
    final phone = admin['phone']?.toString() ?? 'N/A';

    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      decoration: BoxDecoration(
        color: SuperAdminTheme.surface,
        borderRadius: BorderRadius.circular(18),
        boxShadow: [
          BoxShadow(
            color: SuperAdminTheme.maroonPrimary.withOpacity(.04),
            blurRadius: 16,
            offset: const Offset(0, 4),
          ),
        ],
      ),
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                CircleAvatar(
                  radius: 22,
                  backgroundColor:
                      SuperAdminTheme.maroonPrimary.withOpacity(.08),
                  backgroundImage: avatar != null && avatar.isNotEmpty
                      ? NetworkImage(avatar)
                      : null,
                  child: avatar == null || avatar.isEmpty
                      ? Text(
                          name[0].toUpperCase(),
                          style: const TextStyle(
                            color: SuperAdminTheme.maroonPrimary,
                            fontWeight: FontWeight.w800,
                          ),
                        )
                      : null,
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        name,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SuperAdminTheme.textPrimary,
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                      const SizedBox(height: 3),
                      Text(
                        email,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          color: SuperAdminTheme.textMuted,
                          fontSize: 11,
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(width: 8),
                _roleBadge(role),
              ],
            ),
            const SizedBox(height: 15),
            Divider(height: 1, color: SuperAdminTheme.border.withOpacity(.7)),
            const SizedBox(height: 14),
            LayoutBuilder(builder: (context, constraints) {
              final itemWidth = (constraints.maxWidth - 16) / 2;
              return Wrap(
                spacing: 16,
                runSpacing: 14,
                children: [
                  SizedBox(
                    width: itemWidth,
                    child: _detailItem(
                      icon: Icons.phone_outlined,
                      label: 'Phone',
                      value: phone.isEmpty ? 'N/A' : phone,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _detailItem(
                      icon: Icons.apartment_outlined,
                      label: 'Institution',
                      value: school,
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _detailItem(
                      icon: Icons.calendar_today_outlined,
                      label: 'Joined',
                      value: _formatDate(admin['createdAt']),
                    ),
                  ),
                  SizedBox(
                    width: itemWidth,
                    child: _detailItem(
                      icon: Icons.verified_user_outlined,
                      label: 'Status',
                      value: status,
                      valueColor: active
                          ? SuperAdminTheme.success
                          : SuperAdminTheme.danger,
                    ),
                  ),
                ],
              );
            }),
            const SizedBox(height: 14),
            Divider(height: 1, color: SuperAdminTheme.border.withOpacity(.7)),
            const SizedBox(height: 8),
            Row(
              children: [
                const Spacer(),
                TextButton.icon(
                  onPressed: _isUpdating ? null : () => _editAdmin(admin),
                  icon: const Icon(Icons.edit_outlined, size: 17),
                  label: const Text('Edit'),
                  style: TextButton.styleFrom(
                    foregroundColor: SuperAdminTheme.maroonPrimary,
                    minimumSize: const Size(44, 40),
                  ),
                ),
                const SizedBox(width: 4),
                TextButton.icon(
                  onPressed: _isUpdating ? null : () => _resetPassword(admin),
                  icon: const Icon(Icons.lock_reset_outlined, size: 18),
                  label: const Text('Reset password'),
                  style: TextButton.styleFrom(
                    foregroundColor: SuperAdminTheme.maroonPrimary,
                    minimumSize: const Size(44, 40),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }

  Widget _detailItem({
    required IconData icon,
    required String label,
    required String value,
    Color? valueColor,
  }) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, size: 16, color: SuperAdminTheme.maroonPrimary),
        const SizedBox(width: 7),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label,
                  style: const TextStyle(
                    color: SuperAdminTheme.textMuted,
                    fontSize: 10,
                    fontWeight: FontWeight.w600,
                  )),
              const SizedBox(height: 3),
              Text(
                value,
                maxLines: 2,
                overflow: TextOverflow.ellipsis,
                style: TextStyle(
                  color: valueColor ?? SuperAdminTheme.textPrimary,
                  fontSize: 12,
                  fontWeight: FontWeight.w700,
                ),
              ),
            ],
          ),
        ),
      ],
    );
  }

  Widget _roleBadge(String role) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      decoration: BoxDecoration(
        color: SuperAdminTheme.maroonPrimary.withOpacity(.07),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(
        role.replaceAll('_', ' '),
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: const TextStyle(
          color: SuperAdminTheme.maroonPrimary,
          fontSize: 9,
          fontWeight: FontWeight.w800,
          letterSpacing: .25,
        ),
      ),
    );
  }

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(platformUsersProvider);
    final compact = MediaQuery.sizeOf(context).width < 600;

    return SingleChildScrollView(
      padding: EdgeInsets.fromLTRB(
          compact ? 16 : 28, compact ? 20 : 28, compact ? 16 : 28, 32),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 1180),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Platform User Management',
                          style: TextStyle(
                            fontSize: compact ? 22 : 27,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.55,
                            color: SuperAdminTheme.textPrimary,
                          ),
                        ),
                        const SizedBox(height: 5),
                        const Text(
                          'Manage institution administrator accounts across all institutions.',
                          style: TextStyle(
                            color: SuperAdminTheme.textMuted,
                            fontSize: 13,
                            height: 1.4,
                          ),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(width: 10),
                  Material(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(12),
                    child: IconButton(
                      tooltip: 'Refresh Users',
                      onPressed: _isUpdating ? null : _refreshUsers,
                      icon: const Icon(Icons.refresh_outlined,
                          color: SuperAdminTheme.maroonPrimary),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 20),
              TextField(
                controller: _searchController,
                onChanged: (value) =>
                    setState(() => _search = value.trim().toLowerCase()),
                decoration: InputDecoration(
                  hintText: 'Search by name, email or institution...',
                  hintStyle: const TextStyle(
                      color: SuperAdminTheme.textMuted, fontSize: 13),
                  prefixIcon: const Icon(Icons.search_outlined,
                      color: SuperAdminTheme.maroonPrimary),
                  suffixIcon: _search.isEmpty
                      ? null
                      : IconButton(
                          tooltip: 'Clear search',
                          onPressed: () {
                            _searchController.clear();
                            setState(() => _search = '');
                          },
                          icon: const Icon(Icons.close,
                              color: SuperAdminTheme.maroonPrimary),
                        ),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding:
                      const EdgeInsets.symmetric(vertical: 15, horizontal: 14),
                  border: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: BorderSide.none,
                  ),
                  enabledBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide:
                        const BorderSide(color: Color(0xFFE9E8E8), width: .8),
                  ),
                  focusedBorder: OutlineInputBorder(
                    borderRadius: BorderRadius.circular(14),
                    borderSide: const BorderSide(
                        color: SuperAdminTheme.maroonPrimary, width: 1.2),
                  ),
                ),
              ),
              const SizedBox(height: 18),
              if (_isUpdating) ...[
                const LinearProgressIndicator(
                    color: SuperAdminTheme.maroonPrimary,
                    backgroundColor: Color(0xFFF1F5F9)),
                const SizedBox(height: 12),
              ],
              usersAsync.when(
                loading: () => const Padding(
                  padding: EdgeInsets.symmetric(vertical: 56),
                  child: Center(
                    child: CircularProgressIndicator(
                        color: SuperAdminTheme.maroonPrimary),
                  ),
                ),
                error: (error, stack) => Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    color: Colors.white,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Column(
                    children: [
                      const Icon(Icons.error_outline,
                          color: SuperAdminTheme.danger, size: 28),
                      const SizedBox(height: 10),
                      Text('Failed to load users: $error',
                          textAlign: TextAlign.center,
                          style: const TextStyle(
                              color: SuperAdminTheme.danger, fontSize: 13)),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: () => ref.invalidate(platformUsersProvider),
                        icon: const Icon(Icons.refresh_outlined),
                        label: const Text('Try Again'),
                        style: OutlinedButton.styleFrom(
                          foregroundColor: SuperAdminTheme.maroonPrimary,
                          side: const BorderSide(
                              color: SuperAdminTheme.maroonPrimary),
                        ),
                      ),
                    ],
                  ),
                ),
                data: (users) {
                  final institutionAdmins = users.where((user) {
                    final role = (user['role'] ?? '').toString().toUpperCase();
                    return role == 'ADMIN' || role == 'COLLEGE_ADMIN';
                  }).toList();

                  final filtered = institutionAdmins.where((user) {
                    final name = (user['name'] ?? '').toString().toLowerCase();
                    final email =
                        (user['email'] ?? '').toString().toLowerCase();
                    final phone =
                        (user['phone'] ?? '').toString().toLowerCase();
                    final school = (user['school']?['name'] ?? '')
                        .toString()
                        .toLowerCase();
                    return name.contains(_search) ||
                        email.contains(_search) ||
                        phone.contains(_search) ||
                        school.contains(_search);
                  }).toList();

                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 36,
                            height: 36,
                            decoration: BoxDecoration(
                              color: SuperAdminTheme.maroonPrimary
                                  .withOpacity(.07),
                              shape: BoxShape.circle,
                            ),
                            child: const Icon(
                              Icons.admin_panel_settings_outlined,
                              color: SuperAdminTheme.maroonPrimary,
                              size: 19,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              'Institution Admins',
                              style: const TextStyle(
                                fontWeight: FontWeight.w800,
                                fontSize: 14,
                                color: SuperAdminTheme.textPrimary,
                              ),
                            ),
                          ),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 10, vertical: 6),
                            decoration: BoxDecoration(
                              color: SuperAdminTheme.maroonPrimary
                                  .withOpacity(.07),
                              borderRadius: BorderRadius.circular(20),
                            ),
                            child: Text('${filtered.length}',
                                style: const TextStyle(
                                  color: SuperAdminTheme.maroonPrimary,
                                  fontSize: 12,
                                  fontWeight: FontWeight.w800,
                                )),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      if (filtered.isEmpty)
                        Container(
                          width: double.infinity,
                          padding: const EdgeInsets.all(28),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            borderRadius: BorderRadius.circular(16),
                          ),
                          child: const Column(
                            children: [
                              Icon(Icons.people_outline,
                                  size: 38,
                                  color: SuperAdminTheme.maroonPrimary),
                              SizedBox(height: 10),
                              Text('No institution admins found.',
                                  textAlign: TextAlign.center,
                                  style: TextStyle(
                                    fontWeight: FontWeight.w600,
                                    color: SuperAdminTheme.textMuted,
                                  )),
                            ],
                          ),
                        )
                      else if (MediaQuery.sizeOf(context).width < 768)
                        ...filtered.map((user) => _buildMobileAdminCard(
                            Map<String, dynamic>.from(user)))
                      else
                        _buildDesktopUsersTable(filtered),
                    ],
                  );
                },
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildDesktopUsersTable(List<dynamic> filtered) {
    return SADataTable<dynamic>(
      data: filtered,
      columns: [
        SADataColumn(
          label: 'Admin',
          builder: (item) {
            final name = _getName(item);
            final avatar = item['avatarUrl']?.toString();
            return Row(children: [
              CircleAvatar(
                radius: 18,
                backgroundColor: SuperAdminTheme.maroonPrimary.withOpacity(.08),
                backgroundImage: avatar != null && avatar.isNotEmpty
                    ? NetworkImage(avatar)
                    : null,
                child: avatar == null || avatar.isEmpty
                    ? Text(name[0].toUpperCase(),
                        style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: SuperAdminTheme.maroonPrimary))
                    : null,
              ),
              const SizedBox(width: 10),
              Flexible(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(name,
                        style: const TextStyle(fontWeight: FontWeight.w700)),
                    Text(item['email']?.toString() ?? 'N/A',
                        style: const TextStyle(
                            fontSize: 11, color: SuperAdminTheme.textMuted)),
                  ],
                ),
              ),
            ]);
          },
        ),
        SADataColumn(
          label: 'Phone',
          builder: (item) => Text(item['phone']?.toString() ?? 'N/A'),
        ),
        SADataColumn(
          label: 'Role',
          builder: (item) => _roleBadge(item['role']?.toString() ?? 'ADMIN'),
        ),
        SADataColumn(
          label: 'Institution',
          builder: (item) => Text(item['school']?['name']?.toString() ?? 'N/A',
              maxLines: 2, overflow: TextOverflow.ellipsis),
        ),
        SADataColumn(
          label: 'Status',
          builder: (item) {
            final status =
                (item['status'] ?? 'UNKNOWN').toString().toUpperCase();
            final active = status == 'ACTIVE';
            return Row(mainAxisSize: MainAxisSize.min, children: [
              Container(
                width: 8,
                height: 8,
                decoration: BoxDecoration(
                  color:
                      active ? SuperAdminTheme.success : SuperAdminTheme.danger,
                  shape: BoxShape.circle,
                ),
              ),
              const SizedBox(width: 6),
              Text(status,
                  style: TextStyle(
                    color: active
                        ? SuperAdminTheme.success
                        : SuperAdminTheme.danger,
                    fontWeight: FontWeight.w700,
                    fontSize: 11,
                  )),
            ]);
          },
        ),
        SADataColumn(
          label: 'Joined',
          builder: (item) => Text(_formatDate(item['createdAt'])),
        ),
        SADataColumn(
          label: 'Actions',
          builder: (item) {
            final admin = Map<String, dynamic>.from(item);
            return Row(mainAxisSize: MainAxisSize.min, children: [
              IconButton(
                tooltip: 'Edit Admin',
                icon: const Icon(Icons.edit_outlined,
                    color: SuperAdminTheme.maroonPrimary, size: 20),
                onPressed: _isUpdating ? null : () => _editAdmin(admin),
              ),
              IconButton(
                tooltip: 'Reset Password',
                icon: const Icon(Icons.lock_reset_outlined,
                    color: SuperAdminTheme.maroonPrimary, size: 21),
                onPressed: _isUpdating ? null : () => _resetPassword(admin),
              ),
            ]);
          },
        ),
      ],
    );
  }
}
