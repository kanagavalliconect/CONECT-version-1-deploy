import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_buttons.dart';
import 'admin_card.dart';
import 'admin_tokens.dart';

class AdminInput {
  AdminInput._();
  static OutlineInputBorder _border(Color c, {double w = 1}) =>
      OutlineInputBorder(
          borderRadius: BorderRadius.circular(AdminRadius.control),
          borderSide: BorderSide(color: c, width: w));
  static InputDecoration decoration(ThemeTokens t,
      {String? hint,
      String? helper,
      String? errorText,
      Widget? prefixIcon,
      Widget? suffix,
      bool enabled = true}) {
    return InputDecoration(
        hintText: hint,
        hintStyle: TextStyle(fontSize: 14, color: t.textMuted),
        helperText: helper,
        helperStyle: AdminText.caption(t).copyWith(fontSize: 12),
        errorText: errorText,
        errorStyle: TextStyle(fontSize: 12, color: t.danger),
        prefixIcon: prefixIcon,
        suffixIcon: suffix,
        filled: true,
        fillColor: enabled ? t.surface : t.surfaceAlt,
        contentPadding:
            const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        border: _border(t.border),
        enabledBorder: _border(t.border),
        disabledBorder: _border(t.border),
        focusedBorder: _border(t.primary, w: 1.5),
        errorBorder: _border(t.danger),
        focusedErrorBorder: _border(t.danger, w: 1.5));
  }
}

class AdminFieldLabel extends ConsumerWidget {
  final String label;
  final bool required;
  const AdminFieldLabel(this.label, {super.key, this.required = false});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Padding(
        padding: const EdgeInsets.only(bottom: 6),
        child: Text.rich(
            TextSpan(text: label, style: AdminText.label(t), children: [
          if (required) TextSpan(text: ' *', style: TextStyle(color: t.danger))
        ])));
  }
}

class AdminTextField extends ConsumerWidget {
  final String label;
  final bool required;
  final TextEditingController? controller;
  final String? initialValue;
  final String? hint;
  final String? helper;
  final String? Function(String?)? validator;
  final ValueChanged<String>? onChanged;
  final TextInputType? keyboardType;
  final List<TextInputFormatter>? inputFormatters;
  final int maxLines;
  final bool readOnly;
  final bool enabled;
  final bool obscureText;
  final IconData? prefixIcon;
  final Widget? suffix;
  const AdminTextField(
      {super.key,
      required this.label,
      this.required = false,
      this.controller,
      this.initialValue,
      this.hint,
      this.helper,
      this.validator,
      this.onChanged,
      this.keyboardType,
      this.inputFormatters,
      this.maxLines = 1,
      this.readOnly = false,
      this.enabled = true,
      this.obscureText = false,
      this.prefixIcon,
      this.suffix});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AdminFieldLabel(label, required: required),
      TextFormField(
          controller: controller,
          initialValue: controller == null ? initialValue : null,
          validator: validator ??
              (required
                  ? (v) => (v == null || v.trim().isEmpty)
                      ? '$label is required'
                      : null
                  : null),
          onChanged: onChanged,
          keyboardType: keyboardType,
          inputFormatters: inputFormatters,
          maxLines: obscureText ? 1 : maxLines,
          readOnly: readOnly,
          enabled: enabled,
          obscureText: obscureText,
          style: AdminText.body(t),
          decoration: AdminInput.decoration(t,
              hint: hint,
              helper: helper,
              enabled: enabled,
              prefixIcon: prefixIcon == null
                  ? null
                  : Icon(prefixIcon, size: AdminSizes.icon, color: t.textMuted),
              suffix: suffix)),
    ]);
  }
}

class AdminDropdownField<T> extends ConsumerWidget {
  final String label;
  final bool required;
  final T? value;
  final List<DropdownMenuItem<T>> items;
  final ValueChanged<T?>? onChanged;
  final String? hint;
  final String? Function(T?)? validator;
  const AdminDropdownField(
      {super.key,
      required this.label,
      this.required = false,
      required this.value,
      required this.items,
      required this.onChanged,
      this.hint,
      this.validator});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      AdminFieldLabel(label, required: required),
      DropdownButtonFormField<T>(
          value: value,
          items: items,
          onChanged: onChanged,
          isExpanded: true,
          style: AdminText.body(t),
          dropdownColor: t.surface,
          icon: Icon(Icons.keyboard_arrow_down, color: t.textMuted),
          validator: validator ??
              (required ? (v) => v == null ? 'Select $label' : null : null),
          decoration: AdminInput.decoration(t,
              hint: hint ?? 'Select', enabled: onChanged != null)),
    ]);
  }
}

class AdminFormSection extends ConsumerWidget {
  final String title;
  final String? description;
  final List<Widget> children;
  final int columns;
  const AdminFormSection(
      {super.key,
      required this.title,
      this.description,
      required this.children,
      this.columns = 2});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return AdminCard(
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: AdminText.sectionTitle(t)),
      if (description != null) ...[
        const SizedBox(height: AdminSpacing.xs),
        Text(description!, style: AdminText.caption(t))
      ],
      const SizedBox(height: AdminSpacing.lg),
      Divider(height: 1, color: t.border),
      const SizedBox(height: AdminSpacing.lg),
      LayoutBuilder(builder: (context, c) {
        const gap = AdminSpacing.lg;
        final cols = c.maxWidth < 560 ? 1 : columns;
        final unit = (c.maxWidth - gap * (cols - 1)) / cols;
        return Wrap(spacing: gap, runSpacing: gap, children: [
          for (final ch in children) SizedBox(width: unit, child: ch)
        ]);
      }),
    ]));
  }
}

class AdminFormActions extends StatelessWidget {
  final VoidCallback? onSave;
  final VoidCallback? onCancel;
  final bool saving;
  final String saveLabel;
  final String cancelLabel;
  const AdminFormActions(
      {super.key,
      required this.onSave,
      required this.onCancel,
      this.saving = false,
      this.saveLabel = 'Save',
      this.cancelLabel = 'Cancel'});
  @override
  Widget build(BuildContext context) {
    final mobile = MediaQuery.sizeOf(context).width < AdminBreakpoints.mobile;
    final cancel = AdminButton(
        label: cancelLabel,
        variant: AdminButtonVariant.secondary,
        onPressed: saving ? null : onCancel,
        expand: mobile);
    final save = AdminButton(
        label: saveLabel,
        icon: Icons.check,
        loading: saving,
        onPressed: onSave,
        expand: mobile);
    if (mobile)
      return Column(
          children: [save, const SizedBox(height: AdminSpacing.sm), cancel]);
    return Row(
        mainAxisAlignment: MainAxisAlignment.end,
        children: [cancel, const SizedBox(width: AdminSpacing.md), save]);
  }
}
