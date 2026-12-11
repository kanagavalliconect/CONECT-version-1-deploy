import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_buttons.dart';
import 'admin_card.dart';
import 'admin_form.dart';
import 'admin_tokens.dart';

class AdminOption<T> {
  final T value;
  final String label;
  const AdminOption(this.value, this.label);
}

class AdminDropdownFilter<T> extends ConsumerWidget {
  final String label;
  final T? value;
  final List<AdminOption<T>> options;
  final ValueChanged<T?> onChanged;

  const AdminDropdownFilter({
    super.key,
    required this.label,
    required this.value,
    required this.options,
    required this.onChanged,
  });

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    // ✅ Fixed height so it doesn't expand and match input height
    return SizedBox(
      height: AdminSizes.inputHeight, // 48px standard
      child: DropdownButtonFormField<T>(
        value: value,
        isExpanded: true,
        isDense: true,
        icon: Icon(Icons.keyboard_arrow_down, color: t.textMuted, size: 20),
        decoration: AdminInput.decoration(t).copyWith(
          // ✅ Tighter padding to fit 48px
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
          isDense: true,
        ),
        style: AdminText.body(t),
        dropdownColor: t.surface,
        items: [
          DropdownMenuItem<T>(
            value: null,
            child: Text(
              'All $label',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: AdminText.body(t).copyWith(color: t.textMuted),
            ),
          ),
          for (final o in options)
            DropdownMenuItem<T>(
              value: o.value,
              child: Text(
                o.label,
                maxLines: 1,
                overflow: TextOverflow.ellipsis,
              ),
            ),
        ],
        onChanged: onChanged,
      ),
    );
  }
}

class AdminFilterBar extends ConsumerStatefulWidget {
  final String searchHint;
  final String initialQuery;
  final ValueChanged<String> onSearchChanged;
  final List<Widget> filters;
  final bool hasActiveFilters;
  final VoidCallback? onClear;
  final int? resultCount;
  final String resultLabel;
  final List<Widget> trailing;

  const AdminFilterBar({
    super.key,
    this.searchHint = 'Search...',
    this.initialQuery = '',
    required this.onSearchChanged,
    this.filters = const [],
    this.hasActiveFilters = false,
    this.onClear,
    this.resultCount,
    this.resultLabel = 'results',
    this.trailing = const [],
  });

  @override
  ConsumerState<AdminFilterBar> createState() => _AdminFilterBarState();
}

class _AdminFilterBarState extends ConsumerState<AdminFilterBar> {
  late final TextEditingController _controller =
      TextEditingController(text: widget.initialQuery);
  Timer? _debounce;

  @override
  void dispose() {
    _debounce?.cancel();
    _controller.dispose();
    super.dispose();
  }

  void _onChanged(String v) {
    setState(() {});
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 350),
        () => widget.onSearchChanged(v.trim()));
  }

  void _clearAll() {
    _controller.clear();
    _debounce?.cancel();
    widget.onSearchChanged('');
    widget.onClear?.call();
    setState(() {});
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    final showClear = widget.hasActiveFilters || _controller.text.isNotEmpty;

    return AdminCard(
      padding: const EdgeInsets.all(AdminSpacing.lg),
      child: LayoutBuilder(builder: (context, c) {
        final mobile = c.maxWidth < AdminBreakpoints.mobile;
        final searchW = mobile ? c.maxWidth : 320.0;
        final filterW = mobile ? c.maxWidth : 190.0;

        return Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Wrap(
              spacing: AdminSpacing.md,
              runSpacing: AdminSpacing.md,
              crossAxisAlignment: WrapCrossAlignment.center,
              children: [
                // ✅ FIXED: Search TextField wrapped in SizedBox(48px)
                SizedBox(
                  width: searchW,
                  height: AdminSizes.inputHeight, // 48px — no more giant input
                  child: TextField(
                    controller: _controller,
                    onChanged: _onChanged,
                    style: AdminText.body(t),
                    textAlignVertical: TextAlignVertical.center,
                    decoration: AdminInput.decoration(
                      t,
                      hint: widget.searchHint,
                      prefixIcon: Icon(Icons.search,
                          size: AdminSizes.icon, color: t.textMuted),
                      suffix: _controller.text.isEmpty
                          ? null
                          : IconButton(
                              icon: Icon(Icons.close,
                                  size: 18, color: t.textMuted),
                              onPressed: () {
                                _controller.clear();
                                _onChanged('');
                              },
                            ),
                    ).copyWith(
                      contentPadding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 12),
                      isDense: true,
                    ),
                  ),
                ),
                // ✅ Filters wrapped with fixed height
                for (final f in widget.filters)
                  SizedBox(
                    width: filterW,
                    height: AdminSizes.inputHeight, // 48px
                    child: f,
                  ),
                if (showClear && widget.onClear != null)
                  AdminButton(
                    label: 'Clear filters',
                    icon: Icons.filter_alt_off_outlined,
                    variant: AdminButtonVariant.secondary,
                    onPressed: _clearAll,
                    expand: mobile,
                  ),
              ],
            ),
            if (widget.resultCount != null) ...[
              const SizedBox(height: AdminSpacing.md),
              // ✅ Proper middle dot · instead of Â·
              Text('${widget.resultCount} ${widget.resultLabel}',
                  style: AdminText.caption(t)),
            ],
            if (widget.trailing.isNotEmpty) ...[
              const SizedBox(height: AdminSpacing.md),
              Wrap(
                spacing: AdminSpacing.sm,
                runSpacing: AdminSpacing.sm,
                children: widget.trailing,
              ),
            ],
          ],
        );
      }),
    );
  }
}
