import 'package:flutter/material.dart';
import 'package:conect_college_erp/core/theme/app_colors.dart';
import 'package:go_router/go_router.dart';

import '../../college_theme.dart';
import '../../data/college_api.dart';
import '../../data/college_models.dart';

// ══════════════════════════════════════════════════════════════════════════
// CATALOG — the /admin/colleges/modules route
// ══════════════════════════════════════════════════════════════════════════
class CollegeModulesCatalogPage extends StatefulWidget {
  const CollegeModulesCatalogPage({super.key});
  @override
  State<CollegeModulesCatalogPage> createState() =>
      _CollegeModulesCatalogPageState();
}

class _CollegeModulesCatalogPageState
    extends State<CollegeModulesCatalogPage> {
  List<ModuleItem> _modules = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final m = await CollegeApi.instance.moduleCatalog();
      if (!mounted) return;
      setState(() {
        _modules = m;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CollegeColors.background,
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text('College Module Catalog',
            style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _load,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: CollegeColors.maroon));
    }
    if (_error != null) {
      return Center(child: Text('Error: $_error'));
    }
    if (_modules.isEmpty) {
      return const Center(
          child: Text('No college modules in catalog',
              style: TextStyle(color: CollegeColors.textMuted)));
    }

    final grouped = <String, List<ModuleItem>>{};
    for (final m in _modules) {
      grouped.putIfAbsent(m.category, () => []).add(m);
    }

    return ListView(
      padding: const EdgeInsets.all(16),
      children: [
        const Padding(
          padding: EdgeInsets.only(bottom: 12),
          child: Text(
            'Modules available to colleges. Enable per-college via All Colleges → Manage Modules.',
            style: TextStyle(fontSize: 12, color: CollegeColors.textMuted),
          ),
        ),
        ...grouped.entries.map((e) => Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(0, 12, 0, 8),
                  child: Text(e.key.toUpperCase(),
                      style: const TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: CollegeColors.maroon,
                          letterSpacing: 1.2)),
                ),
                ...e.value.map((m) => Container(
                      margin: const EdgeInsets.only(bottom: 8),
                      padding: const EdgeInsets.all(14),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: CollegeColors.border),
                      ),
                      child: Row(
                        children: [
                          Container(
                            padding: const EdgeInsets.all(10),
                            decoration: BoxDecoration(
                              color: CollegeColors.maroonSoft,
                              borderRadius: BorderRadius.circular(10),
                            ),
                            child: const Icon(Icons.extension,
                                size: 20, color: CollegeColors.maroon),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(m.name,
                                    style: const TextStyle(
                                        fontSize: 14,
                                        fontWeight: FontWeight.w800)),
                                Text(m.description,
                                    style: const TextStyle(
                                        fontSize: 11,
                                        color: CollegeColors.textMuted)),
                              ],
                            ),
                          ),
                          if (m.isCore)
                            Container(
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: CollegeColors.gold.withOpacity(0.15),
                                borderRadius: BorderRadius.circular(4),
                              ),
                              child: const Text('CORE',
                                  style: TextStyle(
                                      fontSize: 9,
                                      fontWeight: FontWeight.w800,
                                      color: CollegeColors.gold)),
                            ),
                        ],
                      ),
                    )),
              ],
            )),
      ],
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════
// ADMINS LIST — the /admin/colleges/admins route
// ══════════════════════════════════════════════════════════════════════════
class CollegeAdminsListPage extends StatefulWidget {
  const CollegeAdminsListPage({super.key});
  @override
  State<CollegeAdminsListPage> createState() => _CollegeAdminsListPageState();
}

class _CollegeAdminsListPageState extends State<CollegeAdminsListPage> {
  List<CollegeListItem> _colleges = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final list = await CollegeApi.instance.list();
      if (!mounted) return;
      setState(() {
        _colleges = list;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CollegeColors.background,
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text('College Administrators',
            style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
        actions: [
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _load,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: CollegeColors.maroon));
    }
    if (_error != null) {
      return Center(child: Text('Error: $_error'));
    }
    if (_colleges.isEmpty) {
      return const Center(
          child: Text('No colleges registered',
              style: TextStyle(color: CollegeColors.textMuted)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _colleges.length,
      itemBuilder: (_, i) {
        final c = _colleges[i];
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: CollegeColors.border),
          ),
          child: Material(
            color: Colors.transparent,
            child: InkWell(
              borderRadius: BorderRadius.circular(14),
              onTap: () =>
                  context.push('/admin/colleges/${c.id}/admins'),
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Row(
                  children: [
                    Container(
                      width: 44,
                      height: 44,
                      decoration: BoxDecoration(
                        gradient: CollegeColors.maroonGradient,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: const Icon(Icons.account_balance_rounded,
                          color: Colors.white, size: 22),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(c.name,
                              style: const TextStyle(
                                  fontSize: 14, fontWeight: FontWeight.w800),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis),
                          Text('${c.code} · ${c.type}',
                              style: const TextStyle(
                                  fontSize: 11,
                                  color: CollegeColors.textMuted)),
                        ],
                      ),
                    ),
                    const Icon(Icons.chevron_right,
                        color: CollegeColors.textMuted),
                  ],
                ),
              ),
            ),
          ),
        );
      },
    );
  }
}

// ══════════════════════════════════════════════════════════════════════════
// PER-COLLEGE ADMINS SCREEN (reached from card → /admin/colleges/:id/admins)
// ══════════════════════════════════════════════════════════════════════════
class CollegeAdminsPage extends StatefulWidget {
  final String collegeId;
  const CollegeAdminsPage({super.key, required this.collegeId});
  @override
  State<CollegeAdminsPage> createState() => _CollegeAdminsPageState();
}

class _CollegeAdminsPageState extends State<CollegeAdminsPage> {
  List<Map<String, dynamic>> _admins = [];
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final a = await CollegeApi.instance.adminsFor(widget.collegeId);
      if (!mounted) return;
      setState(() {
        _admins = a;
        _loading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _error = e.toString();
        _loading = false;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: CollegeColors.background,
      appBar: AppBar(
        foregroundColor: AppColors.textOnPrimary,
        backgroundColor: AppColors.primary,
        elevation: 0,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => context.pop(),
        ),
        title: const Text('Administrators',
            style: TextStyle(
                color: Colors.white, fontWeight: FontWeight.w800, fontSize: 16)),
        actions: [
          IconButton(
            icon: const Icon(Icons.add, color: Colors.white),
            onPressed: _showCreateDialog,
          ),
          IconButton(
            icon: const Icon(Icons.refresh, color: Colors.white),
            onPressed: _load,
          ),
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(
          child: CircularProgressIndicator(color: CollegeColors.maroon));
    }
    if (_error != null) return Center(child: Text('Error: $_error'));
    if (_admins.isEmpty) {
      return const Center(
          child: Text('No administrators yet',
              style: TextStyle(color: CollegeColors.textMuted)));
    }
    return ListView.builder(
      padding: const EdgeInsets.all(16),
      itemCount: _admins.length,
      itemBuilder: (_, i) {
        final a = _admins[i];
        final role = a['role']?.toString() ?? '';
        final isAdmin = role == 'COLLEGE_ADMIN';
        return Container(
          margin: const EdgeInsets.only(bottom: 10),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: CollegeColors.border),
          ),
          child: Row(
            children: [
              CircleAvatar(
                radius: 20,
                backgroundColor: isAdmin
                    ? CollegeColors.maroon
                    : CollegeColors.maroonSoft,
                child: Text(
                  (a['name']?.toString() ?? 'U')
                      .substring(0, 1)
                      .toUpperCase(),
                  style: TextStyle(
                      color: isAdmin ? Colors.white : CollegeColors.maroon,
                      fontWeight: FontWeight.w800),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(a['name']?.toString() ?? '',
                        style: const TextStyle(
                            fontSize: 14, fontWeight: FontWeight.w800)),
                    Text(a['email']?.toString() ?? '',
                        style: const TextStyle(
                            fontSize: 11,
                            color: CollegeColors.textMuted)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isAdmin
                      ? CollegeColors.maroonSoft
                      : CollegeColors.border.withOpacity(0.5),
                  borderRadius: BorderRadius.circular(4),
                ),
                child: Text(
                  role.replaceAll('_', ' '),
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w800,
                      color: isAdmin
                          ? CollegeColors.maroon
                          : CollegeColors.textMuted),
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  void _showCreateDialog() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final pwdCtrl = TextEditingController();
    String role = 'COLLEGE_ADMIN';

    showDialog(
      context: context,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSt) => AlertDialog(
          title: const Text('Add Administrator'),
          content: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextField(
                  controller: nameCtrl,
                  decoration: const InputDecoration(labelText: 'Name'),
                ),
                TextField(
                  controller: emailCtrl,
                  keyboardType: TextInputType.emailAddress,
                  decoration: const InputDecoration(labelText: 'Email'),
                ),
                TextField(
                  controller: pwdCtrl,
                  obscureText: true,
                  decoration:
                      const InputDecoration(labelText: 'Password (min 6)'),
                ),
                const SizedBox(height: 8),
                DropdownButtonFormField<String>(
                  value: role,
                  items: const [
                    DropdownMenuItem(
                        value: 'COLLEGE_ADMIN', child: Text('College Admin')),
                    DropdownMenuItem(
                        value: 'COLLEGE_FACULTY', child: Text('Faculty')),
                    DropdownMenuItem(
                        value: 'COLLEGE_STUDENT', child: Text('Student')),
                  ],
                  onChanged: (v) => setSt(() => role = v!),
                  decoration: const InputDecoration(labelText: 'Role'),
                ),
              ],
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel'),
            ),
            FilledButton(
              style:
                  FilledButton.styleFrom(backgroundColor: CollegeColors.maroon),
              onPressed: () async {
                if (nameCtrl.text.isEmpty ||
                    emailCtrl.text.isEmpty ||
                    pwdCtrl.text.length < 6) {
                  return;
                }
                try {
                  await CollegeApi.instance.createAdmin(
                    widget.collegeId,
                    name: nameCtrl.text.trim(),
                    email: emailCtrl.text.trim(),
                    password: pwdCtrl.text,
                    role: role,
                  );
                  if (ctx.mounted) Navigator.pop(ctx);
                  _load();
                } catch (e) {
                  if (ctx.mounted) {
                    ScaffoldMessenger.of(ctx).showSnackBar(SnackBar(
                      content: Text('Failed: $e'),
                      backgroundColor: CollegeColors.danger,
                    ));
                  }
                }
              },
              child: const Text('Create'),
            ),
          ],
        ),
      ),
    );
  }
}