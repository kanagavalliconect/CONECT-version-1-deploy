import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/app_colors.dart';
import '../providers/add_institution_provider.dart';
import 'wizard_shared_widgets.dart';

class WizardStep6Modules extends ConsumerStatefulWidget {
  const WizardStep6Modules({super.key});
  @override
  ConsumerState<WizardStep6Modules> createState() => _WizardStep6ModulesState();
}

class _WizardStep6ModulesState extends ConsumerState<WizardStep6Modules> {
  List<_Mod> _modules = [];
  Set<String> _planModules = {};
  bool _loading = true;
  String? _error;

  @override
  void initState() {
    super.initState();
    _loadModules();
  }

  Future<void> _loadModules() async {
    setState(() {
      _loading = true;
      _error = null;
    });
    try {
      final results = await Future.wait([
        DioClient.instance.client.get('/schools/modules/catalog'),
        DioClient.instance.client
            .get('/schools/subscriptions/plans?active=true'),
      ]);
      final modules = (results[0].data as List).map((row) {
        final item = Map<String, dynamic>.from(row as Map);
        return _Mod(
          key: item['key'].toString(),
          name: item['name'].toString(),
          desc: item['description']?.toString() ?? '',
          icon: Icons.extension_rounded,
        );
      }).toList();
      final plans = (results[1].data as List).cast<Map>();
      final selected = plans.where((plan) =>
          plan['name'].toString() ==
          ref.read(addInstitutionProvider).subscriptionPlan);
      final plan = selected.isEmpty ? null : selected.first;
      final included = ((plan?['modules'] as List?) ?? const [])
          .map((row) => (row as Map)['moduleKey'].toString())
          .toSet();
      if (!mounted) return;
      setState(() {
        _modules = modules;
        _planModules = included;
        _loading = false;
      });
      final current = ref.read(addInstitutionProvider);
      final values = <String, bool>{
        for (final module in modules)
          module.key: included.contains(module.key)
              ? current.modules[module.key] ?? true
              : false,
      };
      ref.read(addInstitutionProvider.notifier).update(
            (state) => state.copyWith(modules: values),
          );
    } catch (error) {
      if (!mounted) return;
      setState(() {
        _error = error.toString();
        _loading = false;
      });
    }
  }

  void _toggle(String key) {
    HapticFeedback.selectionClick();
    final s = ref.read(addInstitutionProvider);
    final newModules = Map<String, bool>.from(s.modules);
    if (!_planModules.contains(key)) return;
    newModules[key] = !(newModules[key] ?? false);
    ref.read(addInstitutionProvider.notifier).update(
          (s) => s.copyWith(modules: newModules),
        );
  }

  void _selectAll(bool enable) {
    HapticFeedback.mediumImpact();
    final newModules = {
      for (final m in _modules) m.key: enable && _planModules.contains(m.key),
    };
    ref.read(addInstitutionProvider.notifier).update(
          (s) => s.copyWith(modules: newModules),
        );
  }

  @override
  Widget build(BuildContext context) {
    final s = ref.watch(addInstitutionProvider);
    ref.listen(addInstitutionProvider.select((state) => state.subscriptionPlan),
        (previous, next) {
      if (previous != next) _loadModules();
    });
    if (_loading) return const Center(child: CircularProgressIndicator());
    if (_error != null) {
      return Column(mainAxisSize: MainAxisSize.min, children: [
        Text('Unable to load school modules: $_error',
            textAlign: TextAlign.center),
        const SizedBox(height: 8),
        OutlinedButton.icon(
            onPressed: _loadModules,
            icon: const Icon(Icons.refresh),
            label: const Text('Retry')),
      ]);
    }
    final enabledCount = _modules.where((m) => s.modules[m.key] == true).length;
    final allEnabled = enabledCount == _planModules.length;
    final noneEnabled = enabledCount == 0;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        WizardSectionTitle(
          title: 'Configure Modules',
          subtitle:
              '$enabledCount of ${_planModules.length} modules in the selected plan enabled · ${_modules.length} modules available',
        ),

        // Select all / disable all
        Row(
          children: [
            Expanded(
              child: OutlinedButton.icon(
                onPressed: allEnabled ? null : () => _selectAll(true),
                icon: const Icon(Icons.check_circle_outline, size: 18),
                label: const Text('Select All'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.success,
                  side: BorderSide(
                    color: allEnabled ? AppColors.border : AppColors.success,
                  ),
                  minimumSize: const Size(0, 44),
                ),
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: OutlinedButton.icon(
                onPressed: noneEnabled ? null : () => _selectAll(false),
                icon: const Icon(Icons.cancel_outlined, size: 18),
                label: const Text('Disable All'),
                style: OutlinedButton.styleFrom(
                  foregroundColor: AppColors.danger,
                  side: BorderSide(
                    color: noneEnabled ? AppColors.border : AppColors.danger,
                  ),
                  minimumSize: const Size(0, 44),
                ),
              ),
            ),
          ],
        ),
        const SizedBox(height: 16),

        // Modules list
        ..._modules.map((m) {
          final enabled = s.modules[m.key] == true;
          final included = _planModules.contains(m.key);
          return Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(14),
              decoration: BoxDecoration(
                color: enabled
                    ? AppColors.primary.withOpacity(0.04)
                    : Colors.white,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(
                  color: enabled
                      ? AppColors.primary.withOpacity(0.3)
                      : AppColors.border,
                  width: 1.2,
                ),
              ),
              child: Row(
                children: [
                  Container(
                    width: 44,
                    height: 44,
                    decoration: BoxDecoration(
                      color: enabled
                          ? AppColors.primary.withOpacity(0.12)
                          : AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(12),
                    ),
                    child: Icon(
                      m.icon,
                      color: enabled ? AppColors.primary : AppColors.textMuted,
                      size: 22,
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          m.name,
                          style: TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w800,
                            color: enabled
                                ? AppColors.textPrimary
                                : AppColors.textMuted,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          included
                              ? m.desc
                              : 'Not included in ${s.subscriptionPlan}',
                          style: TextStyle(
                            fontSize: 11,
                            color: AppColors.textMuted,
                            height: 1.3,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Switch(
                    value: enabled,
                    onChanged: included ? (_) => _toggle(m.key) : null,
                    activeColor: AppColors.primary,
                  ),
                ],
              ),
            ),
          );
        }),
      ],
    );
  }
}

class _Mod {
  final String key;
  final String name;
  final String desc;
  final IconData icon;
  const _Mod({
    required this.key,
    required this.name,
    required this.desc,
    required this.icon,
  });
}
