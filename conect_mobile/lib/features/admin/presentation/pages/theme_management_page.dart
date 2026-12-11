import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../../core/network/dio_client.dart';
import '../../../../core/theme/theme_provider.dart';
import '../../../../core/theme/theme_state.dart';
import '../../../../core/theme/theme_tokens.dart';
import '../../../auth/presentation/providers/auth_provider.dart';

class ThemeManagementPage extends ConsumerStatefulWidget {
  final String schoolId;
  const ThemeManagementPage({super.key, required this.schoolId});

  @override
  ConsumerState<ThemeManagementPage> createState() =>
      _ThemeManagementPageState();
}

class _ThemeManagementPageState extends ConsumerState<ThemeManagementPage> {
  AppThemeState _workingTheme = AppThemeState.defaultTheme();
  bool _loading = true;
  bool _saving = false;

  static const _presets = [
    const _Preset('Slate Navy (Default)', Color(0xFF0F172A), Color(0xFF1E293B),
        Color(0xFF2563EB), Color(0xFF0F172A)),
    const _Preset('Ocean Blue', Color(0xFF1E3A8A), Color(0xFF0EA5E9),
        Color(0xFFF59E0B), Color(0xFF172554)),
    const _Preset('Forest Green', Color(0xFF065F46), Color(0xFF10B981),
        Color(0xFFF59E0B), Color(0xFF064E3B)),
    const _Preset('Royal Purple', Color(0xFF6B21A8), Color(0xFF8B5CF6),
        Color(0xFFF59E0B), Color(0xFF581C87)),
    const _Preset('Sunset Orange', Color(0xFFC2410C), Color(0xFFF97316),
        Color(0xFFFBBF24), Color(0xFF7C2D12)),
    const _Preset('Charcoal', Color(0xFF111827), Color(0xFF374151), Color(0xFF9CA3AF),
        Color(0xFF030712)),
  ];

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    try {
      final res = await DioClient.instance.client
          .get('/schools/${widget.schoolId}/theme');
      if (!mounted) return;
      setState(() {
        _workingTheme =
            AppThemeState.fromJson(res.data as Map<String, dynamic>);
        _loading = false;
      });
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _save() async {
    setState(() => _saving = true);
    final t = ref.read(themeTokensProvider);
    try {
      await DioClient.instance.client.put(
        '/schools/${widget.schoolId}/theme',
        data: {
          'themeName': _workingTheme.themeName,
          'primaryColor': _toHex(_workingTheme.primaryColor),
          'secondaryColor': _toHex(_workingTheme.secondaryColor),
          'accentColor': _toHex(_workingTheme.accentColor),
          'sidebarColor': _toHex(_workingTheme.sidebarColor),
          'backgroundColor': _toHex(_workingTheme.backgroundColor),
          'surfaceColor': _toHex(_workingTheme.surfaceColor),
          'textColor': _toHex(_workingTheme.textColor),
          'themeMode': _workingTheme.themeMode,
        },
      );
      if (!mounted) return;

      final currentUser = ref.read(authProvider).user;
      if (currentUser?.schoolId == widget.schoolId) {
        ref.read(themeProvider.notifier).updateTheme(_workingTheme);
        await ref.read(authProvider.notifier).refreshUser();
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content:
              const Text('Theme saved — users will see it on next app load'),
          backgroundColor: t.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: $e'),
          backgroundColor: t.danger,
        ),
      );
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Future<void> _reset() async {
    final t = ref.read(themeTokensProvider);
    try {
      await DioClient.instance.client
          .post('/schools/${widget.schoolId}/theme/reset');
      if (!mounted) return;
      setState(() => _workingTheme = AppThemeState.defaultTheme());

      final currentUser = ref.read(authProvider).user;
      if (currentUser?.schoolId == widget.schoolId) {
        ref.read(themeProvider.notifier).reset();
        await ref.read(authProvider.notifier).refreshUser();
      }

      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: const Text('Theme reset to default'),
          backgroundColor: t.success,
        ),
      );
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text('Failed: $e'),
          backgroundColor: t.danger,
        ),
      );
    }
  }

  String _toHex(Color c) =>
      '#${c.value.toRadixString(16).padLeft(8, '0').substring(2).toUpperCase()}';

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);

    if (_loading) {
      return Center(child: CircularProgressIndicator(color: t.primary));
    }

    return SingleChildScrollView(
      padding: const EdgeInsets.all(16),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          // Live preview card
          Container(
            padding: const EdgeInsets.all(20),
            decoration: BoxDecoration(
              color: _workingTheme.surfaceColor,
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: t.border),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Preview',
                    style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: _workingTheme.textColor)),
                const SizedBox(height: 12),
                Container(
                  height: 60,
                  decoration: BoxDecoration(
                    color: _workingTheme.primaryColor,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  alignment: Alignment.center,
                  child: Text('AppBar Preview',
                      style: TextStyle(
                          color: _onColor(_workingTheme.primaryColor),
                          fontWeight: FontWeight.w700)),
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: Container(
                        height: 80,
                        decoration: BoxDecoration(
                          color: _workingTheme.surfaceColor,
                          border: Border.all(color: t.border),
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Center(
                          child: Text('Card',
                              style: TextStyle(color: _workingTheme.textColor)),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Container(
                      width: 80,
                      height: 80,
                      decoration: BoxDecoration(
                        color: _workingTheme.accentColor,
                        borderRadius: BorderRadius.circular(10),
                      ),
                      child: Center(
                        child: Text('Accent',
                            style: TextStyle(
                                color: _onColor(_workingTheme.accentColor),
                                fontSize: 11)),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
                  decoration: BoxDecoration(
                    color: _workingTheme.secondaryColor,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Center(
                    child: Text('Button',
                        style: TextStyle(
                            color: _onColor(_workingTheme.secondaryColor),
                            fontWeight: FontWeight.w700)),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 24),
          Text('Theme Presets',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary)),
          const SizedBox(height: 12),
          Wrap(
            spacing: 10,
            runSpacing: 10,
            children: _presets.map((p) {
              final isSelected = _workingTheme.primaryColor == p.primary;
              return GestureDetector(
                onTap: () {
                  setState(() {
                    _workingTheme = AppThemeState(
                      themeName: p.name,
                      primaryColor: p.primary,
                      secondaryColor: p.secondary,
                      accentColor: p.accent,
                      sidebarColor: p.sidebar,
                      backgroundColor: _workingTheme.backgroundColor,
                      surfaceColor: _workingTheme.surfaceColor,
                      textColor: _workingTheme.textColor,
                      themeMode: _workingTheme.themeMode,
                    );
                  });
                },
                child: Container(
                  width: 120,
                  padding: const EdgeInsets.all(10),
                  decoration: BoxDecoration(
                    color: isSelected ? p.primary.withOpacity(0.1) : t.surface,
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(
                      color: isSelected ? p.primary : t.border,
                      width: isSelected ? 2 : 1,
                    ),
                  ),
                  child: Column(
                    children: [
                      Row(
                        children: [
                          _colorDot(p.primary),
                          _colorDot(p.secondary),
                          _colorDot(p.accent),
                        ],
                      ),
                      const SizedBox(height: 8),
                      Text(p.name,
                          textAlign: TextAlign.center,
                          style: TextStyle(
                              fontSize: 10,
                              fontWeight: FontWeight.w700,
                              color: t.textPrimary)),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
          const SizedBox(height: 24),
          Text('Custom Colors',
              style: TextStyle(
                  fontSize: 16,
                  fontWeight: FontWeight.w800,
                  color: t.textPrimary)),
          const SizedBox(height: 12),
          _colorPicker(t, 'Primary', _workingTheme.primaryColor, (c) {
            setState(() => _workingTheme = AppThemeState(
                  themeName: _workingTheme.themeName,
                  primaryColor: c,
                  secondaryColor: _workingTheme.secondaryColor,
                  accentColor: _workingTheme.accentColor,
                  sidebarColor: _workingTheme.sidebarColor,
                  backgroundColor: _workingTheme.backgroundColor,
                  surfaceColor: _workingTheme.surfaceColor,
                  textColor: _workingTheme.textColor,
                  themeMode: _workingTheme.themeMode,
                ));
          }),
          _colorPicker(t, 'Secondary', _workingTheme.secondaryColor, (c) {
            setState(() => _workingTheme = AppThemeState(
                  themeName: _workingTheme.themeName,
                  primaryColor: _workingTheme.primaryColor,
                  secondaryColor: c,
                  accentColor: _workingTheme.accentColor,
                  sidebarColor: _workingTheme.sidebarColor,
                  backgroundColor: _workingTheme.backgroundColor,
                  surfaceColor: _workingTheme.surfaceColor,
                  textColor: _workingTheme.textColor,
                  themeMode: _workingTheme.themeMode,
                ));
          }),
          _colorPicker(t, 'Accent', _workingTheme.accentColor, (c) {
            setState(() => _workingTheme = AppThemeState(
                  themeName: _workingTheme.themeName,
                  primaryColor: _workingTheme.primaryColor,
                  secondaryColor: _workingTheme.secondaryColor,
                  accentColor: c,
                  sidebarColor: _workingTheme.sidebarColor,
                  backgroundColor: _workingTheme.backgroundColor,
                  surfaceColor: _workingTheme.surfaceColor,
                  textColor: _workingTheme.textColor,
                  themeMode: _workingTheme.themeMode,
                ));
          }),
          const SizedBox(height: 24),
          Row(
            children: [
              Expanded(
                child: OutlinedButton(
                  onPressed: _reset,
                  style: OutlinedButton.styleFrom(
                    minimumSize: const Size(0, 50),
                  ),
                  child: const Text('Reset to Default'),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                flex: 2,
                child: FilledButton(
                  onPressed: _saving ? null : _save,
                  style: FilledButton.styleFrom(
                    backgroundColor: _workingTheme.primaryColor,
                    minimumSize: const Size(0, 50),
                  ),
                  child: _saving
                      ? const SizedBox(
                          width: 20,
                          height: 20,
                          child: CircularProgressIndicator(
                              color: Colors.white, strokeWidth: 2),
                        )
                      : const Text('Save Changes'),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _colorDot(Color c) => Container(
        width: 14,
        height: 14,
        margin: const EdgeInsets.only(right: 4),
        decoration: BoxDecoration(color: c, shape: BoxShape.circle),
      );

  Widget _colorPicker(
    ThemeTokens t,
    String label,
    Color color,
    ValueChanged<Color> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Container(
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: t.surface,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: t.border),
        ),
        child: Row(
          children: [
            Container(
              width: 40,
              height: 40,
              decoration: BoxDecoration(
                  color: color, borderRadius: BorderRadius.circular(8)),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Text(label,
                  style: const TextStyle(fontWeight: FontWeight.w700)),
            ),
            Text(_toHex(color),
                style: TextStyle(
                    fontFamily: 'monospace', fontSize: 12, color: t.textMuted)),
            const SizedBox(width: 8),
            IconButton(
              icon: const Icon(Icons.edit),
              onPressed: () async {
                final picked = await _showHexPicker(color);
                if (picked != null) onChanged(picked);
              },
            ),
          ],
        ),
      ),
    );
  }

  Future<Color?> _showHexPicker(Color initial) async {
    final ctrl = TextEditingController(text: _toHex(initial));
    HSVColor hsv = HSVColor.fromColor(initial);
    final result = await showDialog<Color>(
      context: context,
      builder: (ctx) => StatefulBuilder(builder: (ctx, setDialogState) {
        final preview = hsv.toColor();
        return AlertDialog(
          title: const Text('Choose theme color'),
          content: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                height: 52,
                decoration: BoxDecoration(
                  color: preview,
                  borderRadius: BorderRadius.circular(10),
                  border: Border.all(color: Theme.of(ctx).dividerColor),
                ),
              ),
              const SizedBox(height: 12),
              TextField(
                controller: ctrl,
                onChanged: (value) {
                  final parsed = _parseHex(value);
                  if (parsed != null) {
                    setDialogState(() => hsv = HSVColor.fromColor(parsed));
                  }
                },
                decoration: const InputDecoration(
                    hintText: '#0F172A', labelText: 'HEX'),
              ),
              const SizedBox(height: 8),
              Slider(
                value: hsv.hue,
                max: 360,
                onChanged: (value) => setDialogState(() {
                  hsv = hsv.withHue(value);
                  ctrl.text = _toHex(hsv.toColor());
                }),
              ),
              Slider(
                value: hsv.saturation,
                onChanged: (value) => setDialogState(() {
                  hsv = hsv.withSaturation(value);
                  ctrl.text = _toHex(hsv.toColor());
                }),
              ),
              Slider(
                value: hsv.value,
                onChanged: (value) => setDialogState(() {
                  hsv = hsv.withValue(value);
                  ctrl.text = _toHex(hsv.toColor());
                }),
              ),
            ],
          ),
          actions: [
            TextButton(
                onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
            FilledButton(
              onPressed: () {
                final parsed = _parseHex(ctrl.text);
                if (parsed != null) Navigator.pop(ctx, parsed);
              },
              child: const Text('Apply'),
            ),
          ],
        );
      }),
    );
    return result;
  }

  Color? _parseHex(String value) {
    final clean = value.trim().replaceFirst('#', '');
    if (!RegExp(r'^[0-9a-fA-F]{6}$').hasMatch(clean)) return null;
    return Color(int.parse('FF$clean', radix: 16));
  }

  Color _onColor(Color color) =>
      color.computeLuminance() > 0.42 ? Colors.black : Colors.white;
}

class _Preset {
  final String name;
  final Color primary;
  final Color secondary;
  final Color accent;
  final Color sidebar;
  const _Preset(
      this.name, this.primary, this.secondary, this.accent, this.sidebar);
}
