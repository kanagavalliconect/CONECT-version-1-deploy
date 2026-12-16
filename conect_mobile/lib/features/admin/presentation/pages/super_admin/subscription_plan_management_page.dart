import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../../core/network/dio_client.dart';
import '../../../../../core/theme/super_admin_theme.dart';

class SubscriptionPlanManagementPage extends ConsumerStatefulWidget {
  const SubscriptionPlanManagementPage({super.key});

  @override
  ConsumerState<SubscriptionPlanManagementPage> createState() =>
      _SubscriptionPlanManagementPageState();
}

class _SubscriptionPlanManagementPageState
    extends ConsumerState<SubscriptionPlanManagementPage> {
  List<Map<String, dynamic>> _plans = [];
  List<Map<String, dynamic>> _modules = [];
  List<Map<String, dynamic>> _institutions = [];
  List<Map<String, dynamic>> _notifications = [];
  final Map<String, List<String>> _workingAssignments = {};
  String? _selectedPlanId;
  String _statusFilter = 'ALL';
  String _planFilter = 'ALL';
  String _search = '';
  bool _loading = true;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _load();
  }

  List<String> _keysFor(Map<String, dynamic> plan) =>
      List<String>.from(_workingAssignments[plan['id']] ?? _modulesFor(plan));

  List<String> _modulesFor(Map<String, dynamic> plan) =>
      ((plan['modules'] as List?) ?? const [])
          .map((item) => (item as Map)['moduleKey'].toString())
          .toList();

  Future<void> _load() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final responses = await Future.wait([
        DioClient.instance.client.get('/schools/subscriptions/plans'),
        DioClient.instance.client.get('/schools/modules/catalog'),
        DioClient.instance.client.get('/schools/subscriptions/dashboard'),
        DioClient.instance.client.get('/schools/subscriptions/notifications'),
      ]);
      final plans = (responses[0].data as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      final modules = (responses[1].data as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      final dashboard = Map<String, dynamic>.from(responses[2].data as Map);
      final institutions = ((dashboard['institutions'] as List?) ?? const [])
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      final notifications = (responses[3].data as List)
          .map((item) => Map<String, dynamic>.from(item as Map))
          .toList();
      if (!mounted) return;
      setState(() {
        _plans = plans;
        _modules = modules;
        _institutions = institutions;
        _notifications = notifications;
        _selectedPlanId ??= plans.isEmpty ? null : plans.first['id'] as String;
        _workingAssignments.removeWhere(
          (id, _) => !plans.any((plan) => plan['id'] == id),
        );
        for (final plan in plans) {
          _workingAssignments.putIfAbsent(
            plan['id'] as String,
            () => _modulesFor(plan),
          );
        }
        _loading = false;
      });
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  Future<void> _editPlan({Map<String, dynamic>? plan}) async {
    final name = TextEditingController(text: plan?['name']?.toString() ?? '');
    final description =
        TextEditingController(text: plan?['description']?.toString() ?? '');
    final price = TextEditingController(text: '${plan?['price'] ?? 0}');
    final formKey = GlobalKey<FormState>();
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(plan == null ? 'Add subscription plan' : 'Edit plan'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                TextFormField(
                  controller: name,
                  decoration: const InputDecoration(labelText: 'Plan name'),
                  validator: (value) => value == null || value.trim().isEmpty
                      ? 'Enter a name'
                      : null,
                ),
                TextFormField(
                  controller: description,
                  decoration: const InputDecoration(
                      labelText: 'Description (optional)'),
                  maxLines: 2,
                ),
                TextFormField(
                  controller: price,
                  decoration: const InputDecoration(labelText: 'Price (INR)'),
                  keyboardType: TextInputType.number,
                  validator: (value) => int.tryParse(value ?? '') == null
                      ? 'Enter a whole number'
                      : null,
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () {
              if (!formKey.currentState!.validate()) return;
              Navigator.pop(context, {
                'name': name.text.trim(),
                'description': description.text.trim(),
                'price': int.parse(price.text),
                'active': plan?['active'] ?? true,
              });
            },
            child: Text(plan == null ? 'Create' : 'Save'),
          ),
        ],
      ),
    );
    name.dispose();
    description.dispose();
    price.dispose();
    if (result == null) return;
    try {
      if (plan == null) {
        final response = await DioClient.instance.client.post(
          '/schools/subscriptions/plans',
          data: result,
        );
        _selectedPlanId = response.data['id']?.toString();
      } else {
        await DioClient.instance.client.put(
          '/schools/subscriptions/plans/${plan['id']}',
          data: result,
        );
      }
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _togglePlan(Map<String, dynamic> plan) async {
    try {
      await DioClient.instance.client.put(
        '/schools/subscriptions/plans/${plan['id']}',
        data: {'active': !(plan['active'] as bool? ?? true)},
      );
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  Future<void> _deletePlan(Map<String, dynamic> plan) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Delete plan?'),
        content:
            Text('Delete ${plan['name']}? Assigned plans must be moved first.'),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (confirmed != true) return;
    try {
      await DioClient.instance.client
          .delete('/schools/subscriptions/plans/${plan['id']}');
      if (_selectedPlanId == plan['id']) _selectedPlanId = null;
      await _load();
    } catch (error) {
      _showError(error);
    }
  }

  void _setModule(String planId, String key, bool enabled) {
    final items = List<String>.from(_workingAssignments[planId] ?? const []);
    if (enabled && !items.contains(key)) items.add(key);
    if (!enabled) items.remove(key);
    setState(() => _workingAssignments[planId] = items);
  }

  Future<void> _saveAssignments(String planId) async {
    setState(() => _saving = true);
    try {
      await DioClient.instance.client.put(
        '/schools/subscriptions/plans/$planId/modules',
        data: {'moduleKeys': _workingAssignments[planId] ?? const <String>[]},
      );
      await _load();
      if (mounted) _toast('Plan modules saved.');
    } catch (error) {
      _showError(error);
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _assignInstitution(Map<String, dynamic> institution) async {
    if (_plans.where((plan) => plan['active'] == true).isEmpty) {
      _toast('Create or activate a plan first.');
      return;
    }
    String? planId = institution['planId']?.toString();
    planId ??=
        _plans.firstWhere((plan) => plan['active'] == true)['id'] as String;
    DateTime starts = _date(institution['startsAt']) ?? DateTime.now();
    DateTime expires = _date(institution['expiresAt']) ??
        DateTime.now().add(const Duration(days: 365));
    final result = await showDialog<Map<String, dynamic>>(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setDialogState) => AlertDialog(
          title: Text('Subscription · ${institution['name']}'),
          content: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 460),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                DropdownButtonFormField<String>(
                  value: planId,
                  decoration: const InputDecoration(labelText: 'Plan'),
                  items: _plans
                      .where((plan) => plan['active'] == true)
                      .map((plan) => DropdownMenuItem<String>(
                            value: plan['id'] as String,
                            child: Text(plan['name'].toString()),
                          ))
                      .toList(),
                  onChanged: (value) => setDialogState(() => planId = value),
                ),
                const SizedBox(height: 8),
                _dateButton(context, 'Start date', starts, (value) {
                  setDialogState(() => starts = value);
                }),
                _dateButton(context, 'Expiry date', expires, (value) {
                  setDialogState(() => expires = value);
                }),
                if (planId != null)
                  Align(
                    alignment: Alignment.centerLeft,
                    child: Text(
                      'Included modules: ${_plans.firstWhere((plan) => plan['id'] == planId)['modules'].length}',
                    ),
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
              onPressed: planId == null || expires.isBefore(starts)
                  ? null
                  : () => Navigator.pop(context, {
                        'planId': planId,
                        'startsAt':
                            DateTime.utc(starts.year, starts.month, starts.day)
                                .toIso8601String(),
                        'expiresAt': DateTime.utc(
                                expires.year, expires.month, expires.day)
                            .toIso8601String(),
                      }),
              child: const Text('Save subscription'),
            ),
          ],
        ),
      ),
    );
    if (result == null) return;
    try {
      await DioClient.instance.client.post(
        '/schools/subscriptions/institutions/${institution['id']}/assign',
        data: result,
      );
      await _load();
      if (mounted) _toast('Subscription updated and plan modules assigned.');
    } catch (error) {
      _showError(error);
    }
  }

  DateTime? _date(dynamic value) =>
      value == null ? null : DateTime.tryParse(value.toString());

  Widget _dateButton(
    BuildContext context,
    String label,
    DateTime value,
    ValueChanged<DateTime> onChanged,
  ) =>
      ListTile(
        contentPadding: EdgeInsets.zero,
        title: Text(label),
        subtitle: Text(
            '${value.day.toString().padLeft(2, '0')}/${value.month.toString().padLeft(2, '0')}/${value.year}'),
        trailing: const Icon(Icons.calendar_month),
        onTap: () async {
          final picked = await showDatePicker(
            context: context,
            initialDate: value,
            firstDate: DateTime(2000),
            lastDate: DateTime(2100),
          );
          if (picked != null) onChanged(picked);
        },
      );

  void _showError(Object error) {
    if (mounted) _toast(error.toString(), isError: true);
  }

  void _toast(String message, {bool isError = false}) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(
      content: Text(message),
      backgroundColor:
          isError ? SuperAdminTheme.danger : SuperAdminTheme.success,
    ));
  }

  @override
  Widget build(BuildContext context) {
    if (_loading) {
      return const Center(
        child: CircularProgressIndicator(color: SuperAdminTheme.maroonPrimary),
      );
    }
    if (_error != null) {
      return Center(
        child: Column(mainAxisSize: MainAxisSize.min, children: [
          Text('Unable to load subscription plans.\n$_error',
              textAlign: TextAlign.center),
          const SizedBox(height: 12),
          OutlinedButton.icon(
              onPressed: _load,
              icon: const Icon(Icons.refresh),
              label: const Text('Retry')),
        ]),
      );
    }
    final width = MediaQuery.sizeOf(context).width;
    final filteredInstitutions = _institutions.where((institution) {
      final name = institution['name'].toString().toLowerCase();
      final status = institution['status'].toString();
      final planName = institution['planName'].toString().toLowerCase();
      return name.contains(_search.toLowerCase()) &&
          (_statusFilter == 'ALL' || status == _statusFilter) &&
          (_planFilter == 'ALL' ||
              (_planFilter == 'CUSTOM'
                  ? institution['isDefaultPlan'] != true
                  : planName == _planFilter.toLowerCase()));
    }).toList();

    return RefreshIndicator(
      onRefresh: _load,
      child: ListView(
        padding: EdgeInsets.all(width < 600 ? 14 : 24),
        children: [
          Wrap(
            spacing: 12,
            runSpacing: 10,
            alignment: WrapAlignment.spaceBetween,
            crossAxisAlignment: WrapCrossAlignment.center,
            children: [
              const Text('Subscription / Plan Management',
                  style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: SuperAdminTheme.textPrimary)),
              FilledButton.icon(
                onPressed: () => _editPlan(),
                icon: const Icon(Icons.add),
                label: const Text('Add New Plan'),
                style: FilledButton.styleFrom(
                    backgroundColor: SuperAdminTheme.maroonPrimary),
              ),
            ],
          ),
          const SizedBox(height: 18),
          _kpis(),
          const SizedBox(height: 24),
          _sectionTitle('Subscription plans',
              'Plans and module access are stored in the database.'),
          const SizedBox(height: 12),
          if (_plans.isEmpty)
            const Card(
                child: Padding(
                    padding: EdgeInsets.all(24),
                    child: Text(
                        'No plans found. Add a subscription plan to begin.')))
          else
            Wrap(
              spacing: 14,
              runSpacing: 14,
              children: _plans
                  .map((plan) => SizedBox(
                        width: width >= 1100
                            ? (width - 90) / 3
                            : width >= 700
                                ? (width - 70) / 2
                                : width - 28,
                        child: _planCard(plan),
                      ))
                  .toList(),
            ),
          const SizedBox(height: 14),
          _moduleShelf(),
          const SizedBox(height: 24),
          _sectionTitle('Plan comparison',
              'All ${_modules.length} available modules, including every module shown in your reference image.'),
          const SizedBox(height: 10),
          _comparisonTable(),
          const SizedBox(height: 24),
          _sectionTitle('Institution subscriptions',
              'Change a plan or extend the expiry date at any time.'),
          const SizedBox(height: 10),
          _institutionFilters(),
          const SizedBox(height: 8),
          if (filteredInstitutions.isEmpty)
            const Card(
                child: Padding(
                    padding: EdgeInsets.all(22),
                    child: Text('No institutions match these filters.')))
          else
            ...filteredInstitutions.map(_institutionCard),
          const SizedBox(height: 24),
          _sectionTitle('Expiry reminder history',
              'Daily reminders for the 7 days before expiry and on the expiry date.'),
          const SizedBox(height: 10),
          ..._notifications.take(30).map(_notificationCard),
          if (_notifications.isEmpty)
            const Card(
                child: Padding(
                    padding: EdgeInsets.all(18),
                    child: Text(
                        'No subscription reminders have been generated yet.'))),
        ],
      ),
    );
  }

  Widget _kpis() {
    final total = _institutions.length;
    final active =
        _institutions.where((item) => item['status'] == 'ACTIVE').length;
    final soon =
        _institutions.where((item) => item['status'] == 'EXPIRING_SOON').length;
    final expired =
        _institutions.where((item) => item['status'] == 'EXPIRED').length;
    final items = [
      ('Total Institutions', '$total', Icons.apartment),
      ('Active Subscriptions', '$active', Icons.verified_outlined),
      ('Expiring Within 7 Days', '$soon', Icons.warning_amber_rounded),
      ('Expired Subscriptions', '$expired', Icons.event_busy_outlined),
    ];
    return LayoutBuilder(builder: (context, constraints) {
      final count = constraints.maxWidth >= 1000
          ? 4
          : constraints.maxWidth >= 650
              ? 2
              : 1;
      final itemWidth = (constraints.maxWidth - 12 * (count - 1)) / count;
      return Wrap(
        spacing: 12,
        runSpacing: 12,
        children: items
            .map((item) => SizedBox(
                  width: itemWidth,
                  child: Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Row(children: [
                        Icon(item.$3, color: SuperAdminTheme.maroonPrimary),
                        const SizedBox(width: 12),
                        Expanded(
                            child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                              Text(item.$1,
                                  maxLines: 1,
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(
                                      fontSize: 12,
                                      color: SuperAdminTheme.textMuted)),
                              Text(item.$2,
                                  style: const TextStyle(
                                      fontWeight: FontWeight.w800,
                                      fontSize: 22)),
                            ])),
                      ]),
                    ),
                  ),
                ))
            .toList(),
      );
    });
  }

  Widget _sectionTitle(String title, String subtitle) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(title,
              style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.w800,
                  color: SuperAdminTheme.textPrimary)),
          const SizedBox(height: 3),
          Text(subtitle,
              style: const TextStyle(
                  color: SuperAdminTheme.textMuted, fontSize: 12)),
        ],
      );

  Widget _planCard(Map<String, dynamic> plan) {
    final id = plan['id'] as String;
    final assigned = _keysFor(plan);
    final selected = _selectedPlanId == id;
    final modulesByKey = {
      for (final module in _modules) module['key'].toString(): module
    };
    final assignedModules = assigned
        .where(modulesByKey.containsKey)
        .map((key) => modulesByKey[key]!)
        .toList();
    return DragTarget<Map<String, dynamic>>(
      onAcceptWithDetails: (details) =>
          _setModule(id, details.data['key'].toString(), true),
      builder: (context, candidates, rejected) => Card(
        clipBehavior: Clip.antiAlias,
        shape: RoundedRectangleBorder(
          side: BorderSide(
              color: candidates.isNotEmpty || selected
                  ? SuperAdminTheme.maroonPrimary
                  : SuperAdminTheme.border,
              width: selected ? 2 : 1),
          borderRadius: BorderRadius.circular(14),
        ),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              Expanded(
                  child: InkWell(
                onTap: () => setState(() => _selectedPlanId = id),
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(plan['name'].toString(),
                          style: const TextStyle(
                              fontSize: 17, fontWeight: FontWeight.w800)),
                      Text(
                          plan['description']?.toString().isNotEmpty == true
                              ? plan['description'].toString()
                              : 'No description',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              color: SuperAdminTheme.textMuted, fontSize: 12)),
                      Text(
                          '₹${plan['price']} · ${assigned.length} modules · ${(plan['_count'] as Map?)?['institutions'] ?? 0} institutions',
                          style: const TextStyle(
                              fontWeight: FontWeight.w600, fontSize: 12)),
                    ]),
              )),
              PopupMenuButton<String>(
                onSelected: (action) {
                  if (action == 'edit') _editPlan(plan: plan);
                  if (action == 'toggle') _togglePlan(plan);
                  if (action == 'delete') _deletePlan(plan);
                },
                itemBuilder: (_) => [
                  const PopupMenuItem(value: 'edit', child: Text('Edit')),
                  PopupMenuItem(
                      value: 'toggle',
                      child: Text(
                          plan['active'] == true ? 'Deactivate' : 'Activate')),
                  const PopupMenuItem(value: 'delete', child: Text('Delete')),
                ],
              ),
            ]),
            const Divider(height: 18),
            Row(children: [
              Expanded(
                  child: Text(
                      candidates.isNotEmpty
                          ? 'Drop to add module'
                          : 'Assigned modules',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, fontSize: 12))),
              TextButton.icon(
                  onPressed: _saving ? null : () => _saveAssignments(id),
                  icon: const Icon(Icons.save_outlined, size: 17),
                  label: const Text('Save')),
            ]),
            if (assignedModules.isEmpty)
              const Padding(
                  padding: EdgeInsets.all(8),
                  child: Text('Drag modules here or use Add below.',
                      style: TextStyle(color: SuperAdminTheme.textMuted)))
            else
              ReorderableListView.builder(
                shrinkWrap: true,
                physics: const NeverScrollableScrollPhysics(),
                itemCount: assignedModules.length,
                onReorder: (oldIndex, newIndex) {
                  final keys = List<String>.from(
                      _workingAssignments[id] ?? _modulesFor(plan));
                  if (newIndex > oldIndex) newIndex--;
                  final key = keys.removeAt(oldIndex);
                  keys.insert(newIndex, key);
                  setState(() => _workingAssignments[id] = keys);
                },
                itemBuilder: (context, index) {
                  final module = assignedModules[index];
                  final key = module['key'].toString();
                  return ListTile(
                    key: ValueKey('$id:$key'),
                    dense: true,
                    contentPadding: EdgeInsets.zero,
                    leading: const Icon(Icons.drag_handle),
                    title: Text(module['name'].toString(),
                        style: const TextStyle(fontSize: 13)),
                    trailing: IconButton(
                        tooltip: 'Remove module',
                        onPressed: () => _setModule(id, key, false),
                        icon: const Icon(Icons.remove_circle_outline)),
                  );
                },
              ),
            const SizedBox(height: 4),
            DropdownButtonFormField<String>(
              value: null,
              decoration:
                  const InputDecoration(labelText: 'Add module', isDense: true),
              items: _modules
                  .where((module) => !assigned.contains(module['key']))
                  .map((module) => DropdownMenuItem<String>(
                      value: module['key'].toString(),
                      child: Text(module['name'].toString(),
                          overflow: TextOverflow.ellipsis)))
                  .toList(),
              onChanged: (key) {
                if (key != null) _setModule(id, key, true);
              },
            ),
          ]),
        ),
      ),
    );
  }

  Widget _comparisonTable() {
    if (_modules.isEmpty || _plans.isEmpty) return const SizedBox.shrink();
    return Card(
      child: SingleChildScrollView(
        scrollDirection: Axis.horizontal,
        child: DataTable(
          columns: [
            const DataColumn(label: Text('Module')),
            ..._plans.map(
                (plan) => DataColumn(label: Text(plan['name'].toString()))),
          ],
          rows: _modules
              .map((module) => DataRow(cells: [
                    DataCell(SizedBox(
                        width: 210, child: Text(module['name'].toString()))),
                    ..._plans.map((plan) {
                      final checked = _keysFor(plan).contains(module['key']);
                      return DataCell(Icon(
                          checked
                              ? Icons.check_circle
                              : Icons.remove_circle_outline,
                          color: checked
                              ? SuperAdminTheme.success
                              : SuperAdminTheme.border,
                          size: 19));
                    }),
                  ]))
              .toList(),
        ),
      ),
    );
  }

  Widget _moduleShelf() => Card(
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('Available school modules',
                  style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800)),
              const SizedBox(height: 4),
              const Text(
                'Drag a module to a plan, or use the Add module control in each plan card.',
                style:
                    TextStyle(color: SuperAdminTheme.textMuted, fontSize: 12),
              ),
              const SizedBox(height: 10),
              Wrap(
                spacing: 8,
                runSpacing: 8,
                children: _modules
                    .map((module) => Draggable<Map<String, dynamic>>(
                          data: module,
                          feedback: Material(
                            color: Colors.transparent,
                            child: Chip(
                              label: Text(module['name'].toString()),
                              avatar:
                                  const Icon(Icons.drag_indicator, size: 16),
                            ),
                          ),
                          childWhenDragging: Opacity(
                            opacity: 0.35,
                            child: Chip(label: Text(module['name'].toString())),
                          ),
                          child: Chip(
                            avatar: const Icon(Icons.drag_indicator, size: 16),
                            label: Text(module['name'].toString()),
                            visualDensity: VisualDensity.compact,
                          ),
                        ))
                    .toList(),
              ),
            ],
          ),
        ),
      );

  Widget _institutionFilters() => Wrap(
        spacing: 10,
        runSpacing: 8,
        children: [
          SizedBox(
              width: 240,
              child: TextField(
                  decoration: const InputDecoration(
                      prefixIcon: Icon(Icons.search),
                      hintText: 'Search institution',
                      isDense: true),
                  onChanged: (value) => setState(() => _search = value))),
          DropdownButton<String>(
              value: _statusFilter,
              items: const [
                DropdownMenuItem(value: 'ALL', child: Text('All statuses')),
                DropdownMenuItem(value: 'ACTIVE', child: Text('Active')),
                DropdownMenuItem(
                    value: 'EXPIRING_SOON', child: Text('Expiring soon')),
                DropdownMenuItem(value: 'EXPIRED', child: Text('Expired')),
              ],
              onChanged: (value) =>
                  setState(() => _statusFilter = value ?? 'ALL')),
          DropdownButton<String>(
              value: _planFilter,
              items: [
                const DropdownMenuItem(value: 'ALL', child: Text('All plans')),
                ..._plans.map((plan) => DropdownMenuItem(
                    value: plan['name'].toString(),
                    child: Text(plan['name'].toString()))),
                const DropdownMenuItem(
                    value: 'CUSTOM', child: Text('Custom plans')),
              ],
              onChanged: (value) =>
                  setState(() => _planFilter = value ?? 'ALL')),
        ],
      );

  Widget _institutionCard(Map<String, dynamic> institution) {
    final status = institution['status'].toString();
    final expiresAt = _date(institution['expiresAt']);
    final days = institution['daysRemaining'];
    final color = status == 'EXPIRED'
        ? SuperAdminTheme.danger
        : status == 'EXPIRING_SOON'
            ? SuperAdminTheme.warning
            : SuperAdminTheme.success;
    return Card(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
        child: Wrap(
          spacing: 12,
          runSpacing: 8,
          alignment: WrapAlignment.spaceBetween,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            SizedBox(
                width: 210,
                child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(institution['name'].toString(),
                          style: const TextStyle(fontWeight: FontWeight.w700)),
                      Text(
                          '${institution['code']} · ${institution['institutionType']}',
                          style: const TextStyle(
                              fontSize: 12, color: SuperAdminTheme.textMuted)),
                    ])),
            Text(institution['planName'].toString(),
                style: const TextStyle(fontWeight: FontWeight.w600)),
            Text(expiresAt == null
                ? 'No expiry date'
                : 'Expires ${expiresAt.day}/${expiresAt.month}/${expiresAt.year}'),
            Chip(
                label: Text(status.replaceAll('_', ' ')),
                labelStyle: TextStyle(color: color),
                backgroundColor: color.withOpacity(.1)),
            if (days != null) Text('$days day${days == 1 ? '' : 's'} left'),
            OutlinedButton.icon(
                onPressed: () => _assignInstitution(institution),
                icon: const Icon(Icons.edit_calendar_outlined),
                label: const Text('Manage')),
          ],
        ),
      ),
    );
  }

  Widget _notificationCard(Map<String, dynamic> notification) {
    final school = notification['school'] as Map?;
    final date = _date(notification['expiryDate']);
    return Card(
      child: ListTile(
        leading: const Icon(Icons.notifications_active_outlined,
            color: SuperAdminTheme.warning),
        title:
            Text(notification['title']?.toString() ?? 'Subscription reminder'),
        subtitle: Text(
            '${school?['name'] ?? 'Institution'} · ${notification['planName']} · ${notification['daysRemaining']} days remaining${date == null ? '' : ' · ${date.day}/${date.month}/${date.year}'}'),
      ),
    );
  }
}
