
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
  ConsumerState<PlatformUsersPage> createState() =>
      _PlatformUsersPageState();
}

class _PlatformUsersPageState
    extends ConsumerState<PlatformUsersPage> {
  String _search = '';

  bool _isUpdating = false;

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
          item['schoolId']?.toString() ??
          item['school']?['id']?.toString();

      if (userId == null || userId.isEmpty ||
          schoolId == null || schoolId.isEmpty) {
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
                                  hideConfirmPassword =
                                      !hideConfirmPassword;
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

  // ============================================================
  // BUILD
  // ============================================================

  @override
  Widget build(BuildContext context) {
    final usersAsync = ref.watch(platformUsersProvider);

    return SingleChildScrollView(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // HEADER
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      'Platform User Management',
                      style: TextStyle(
                        fontSize: 24,
                        fontWeight: FontWeight.w800,
                        color: SuperAdminTheme.textPrimary,
                      ),
                    ),
                    SizedBox(height: 4),
                    Text(
                      'Manage institution administrator accounts across all institutions.',
                      style: TextStyle(
                        color: SuperAdminTheme.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Refresh Users',
                onPressed: _isUpdating ? null : _refreshUsers,
                icon: const Icon(Icons.refresh),
              ),
            ],
          ),

          const SizedBox(height: 24),

          // SEARCH
          TextField(
            onChanged: (value) {
              setState(() {
                _search = value.trim().toLowerCase();
              });
            },
            decoration: InputDecoration(
              hintText: 'Search by name, email or institution...',
              prefixIcon: const Icon(Icons.search),
              filled: true,
              fillColor: Colors.white,
              border: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: SuperAdminTheme.border,
                ),
              ),
              enabledBorder: OutlineInputBorder(
                borderRadius: BorderRadius.circular(12),
                borderSide: const BorderSide(
                  color: SuperAdminTheme.border,
                ),
              ),
            ),
          ),

          const SizedBox(height: 20),

          if (_isUpdating)
            const LinearProgressIndicator(),

          const SizedBox(height: 8),

          // DATA
          usersAsync.when(
            loading: () => const SADataTable(
              data: [],
              columns: [],
              isLoading: true,
            ),

            error: (error, stack) => Column(
              children: [
                Text(
                  'Failed to load users: $error',
                  style: const TextStyle(
                    color: SuperAdminTheme.danger,
                  ),
                ),
                const SizedBox(height: 12),
                ElevatedButton.icon(
                  onPressed: () {
                    ref.invalidate(platformUsersProvider);
                  },
                  icon: const Icon(Icons.refresh),
                  label: const Text('Try Again'),
                ),
              ],
            ),

            data: (users) {
              // Only show institution admin accounts.
              // Backend should also filter these roles.
              final institutionAdmins = users.where((user) {
                final role =
                    (user['role'] ?? '').toString().toUpperCase();

                return role == 'ADMIN' ||
                    role == 'COLLEGE_ADMIN';
              }).toList();

              // SEARCH FILTER
              final filtered = institutionAdmins.where((user) {
                final name =
                    (user['name'] ?? '').toString().toLowerCase();

                final email =
                    (user['email'] ?? '').toString().toLowerCase();

                final phone =
                    (user['phone'] ?? '').toString().toLowerCase();

                final school =
                    (user['school']?['name'] ?? '')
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
                  // SUMMARY
                  Row(
                    children: [
                      const Icon(
                        Icons.admin_panel_settings,
                        color: SuperAdminTheme.maroonPrimary,
                      ),
                      const SizedBox(width: 8),
                      Text(
                        'Institution Admins: ${filtered.length}',
                        style: const TextStyle(
                          fontWeight: FontWeight.w800,
                          fontSize: 15,
                          color: SuperAdminTheme.textPrimary,
                        ),
                      ),
                    ],
                  ),

                  const SizedBox(height: 16),

                  if (filtered.isEmpty)
                    Container(
                      width: double.infinity,
                      padding: const EdgeInsets.all(32),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(
                          color: SuperAdminTheme.border,
                        ),
                      ),
                      child: const Column(
                        children: [
                          Icon(
                            Icons.people_outline,
                            size: 42,
                            color: SuperAdminTheme.textMuted,
                          ),
                          SizedBox(height: 12),
                          Text(
                            'No institution admins found.',
                            style: TextStyle(
                              fontWeight: FontWeight.w600,
                              color: SuperAdminTheme.textMuted,
                            ),
                          ),
                        ],
                      ),
                    )
                  else
                    SADataTable<dynamic>(
                      data: filtered,
                      columns: [
                        // USER
                        SADataColumn(
                          label: 'Admin',
                          builder: (item) {
                            final name = _getName(item);
                            final avatar =
                                item['avatarUrl']?.toString();

                            return Row(
                              children: [
                                CircleAvatar(
                                  radius: 18,
                                  backgroundColor: SuperAdminTheme
                                      .maroonPrimary
                                      .withOpacity(0.1),
                                  backgroundImage:
                                      avatar != null &&
                                              avatar.isNotEmpty
                                          ? NetworkImage(avatar)
                                          : null,
                                  child: avatar == null ||
                                          avatar.isEmpty
                                      ? Text(
                                          name[0].toUpperCase(),
                                          style: const TextStyle(
                                            fontWeight: FontWeight.bold,
                                            color: SuperAdminTheme
                                                .maroonPrimary,
                                          ),
                                        )
                                      : null,
                                ),
                                const SizedBox(width: 10),
                                Flexible(
                                  child: Column(
                                    crossAxisAlignment:
                                        CrossAxisAlignment.start,
                                    mainAxisAlignment:
                                        MainAxisAlignment.center,
                                    children: [
                                      Text(
                                        name,
                                        style: const TextStyle(
                                          fontWeight: FontWeight.w700,
                                        ),
                                      ),
                                      Text(
                                        item['email']?.toString() ??
                                            'N/A',
                                        style: const TextStyle(
                                          fontSize: 11,
                                          color: SuperAdminTheme
                                              .textMuted,
                                        ),
                                      ),
                                    ],
                                  ),
                                ),
                              ],
                            );
                          },
                        ),

                        // PHONE
                        SADataColumn(
                          label: 'Phone',
                          builder: (item) => Text(
                            item['phone']?.toString() ?? 'N/A',
                          ),
                        ),

                        // ROLE
                        SADataColumn(
                          label: 'Role',
                          builder: (item) => Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: 8,
                              vertical: 5,
                            ),
                            decoration: BoxDecoration(
                              color: SuperAdminTheme.maroonPrimary
                                  .withOpacity(0.1),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: Text(
                              item['role']?.toString() ?? 'ADMIN',
                              style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w800,
                                color:
                                    SuperAdminTheme.maroonPrimary,
                              ),
                            ),
                          ),
                        ),

                        // INSTITUTION
                        SADataColumn(
                          label: 'Institution',
                          builder: (item) => Text(
                            item['school']?['name']?.toString() ??
                                'N/A',
                          ),
                        ),

                        // STATUS
                        SADataColumn(
                          label: 'Status',
                          builder: (item) {
                            final status =
                                (item['status'] ?? 'UNKNOWN')
                                    .toString()
                                    .toUpperCase();

                            final isActive = status == 'ACTIVE';

                            return Row(
                              children: [
                                Container(
                                  width: 8,
                                  height: 8,
                                  decoration: BoxDecoration(
                                    color: isActive
                                        ? SuperAdminTheme.success
                                        : SuperAdminTheme.danger,
                                    shape: BoxShape.circle,
                                  ),
                                ),
                                const SizedBox(width: 6),
                                Text(
                                  status,
                                  style: TextStyle(
                                    color: isActive
                                        ? SuperAdminTheme.success
                                        : SuperAdminTheme.danger,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 11,
                                  ),
                                ),
                              ],
                            );
                          },
                        ),

                        // JOINED DATE
                        SADataColumn(
                          label: 'Joined',
                          builder: (item) => Text(
                            _formatDate(item['createdAt']),
                          ),
                        ),

                        // ACTIONS
                        SADataColumn(
                          label: 'Actions',
                          builder: (item) {
                            final admin =
                                Map<String, dynamic>.from(item);

                            return Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                IconButton(
                                  tooltip: 'Edit Admin',
                                  icon: const Icon(
                                    Icons.edit_outlined,
                                    color: SuperAdminTheme
                                        .maroonPrimary,
                                    size: 20,
                                  ),
                                  onPressed: _isUpdating
                                      ? null
                                      : () => _editAdmin(admin),
                                ),
                                IconButton(
                                  tooltip: 'Reset Password',
                                  icon: const Icon(
                                    Icons.lock_reset,
                                    color: Colors.orange,
                                    size: 22,
                                  ),
                                  onPressed: _isUpdating
                                      ? null
                                      : () => _resetPassword(admin),
                                ),
                              ],
                            );
                          },
                        ),
                      ],
                    ),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}
