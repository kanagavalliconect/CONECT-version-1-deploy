import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/theme/theme_tokens.dart';
import 'admin_buttons.dart';
import 'admin_card.dart';
import 'admin_tokens.dart';

class AdminSkeleton extends ConsumerStatefulWidget {
  final double? width;
  final double height;
  final double radius;
  const AdminSkeleton(
      {super.key, this.width, this.height = 16, this.radius = 8});
  @override
  ConsumerState<AdminSkeleton> createState() => _AdminSkeletonState();
}

class _AdminSkeletonState extends ConsumerState<AdminSkeleton>
    with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(
      vsync: this, duration: const Duration(milliseconds: 1100))
    ..repeat(reverse: true);
  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final t = ref.watch(themeTokensProvider);
    return AnimatedBuilder(
        animation: _c,
        builder: (_, __) => Opacity(
            opacity: 0.45 + 0.55 * _c.value,
            child: Container(
                width: widget.width,
                height: widget.height,
                decoration: BoxDecoration(
                    color: t.border.withOpacity(0.7),
                    borderRadius: BorderRadius.circular(widget.radius)))));
  }
}

class AdminSkeletonStatCard extends StatelessWidget {
  const AdminSkeletonStatCard({super.key});
  @override
  Widget build(BuildContext context) => const SizedBox(
      height: AdminSizes.statCardHeight,
      child: AdminCard(
          padding: EdgeInsets.all(AdminSpacing.lg),
          child:
              Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            Row(children: [
              AdminSkeleton(width: 36, height: 36, radius: 10),
              SizedBox(width: AdminSpacing.md),
              AdminSkeleton(width: 90, height: 14)
            ]),
            Spacer(),
            AdminSkeleton(width: 80, height: 26),
            SizedBox(height: AdminSpacing.sm),
            AdminSkeleton(width: 120, height: 12),
          ])));
}

class AdminSkeletonList extends StatelessWidget {
  final int count;
  const AdminSkeletonList({super.key, this.count = 4});
  @override
  Widget build(BuildContext context) => Column(
      children: List.generate(
          count,
          (i) => const Padding(
              padding: EdgeInsets.only(bottom: AdminSpacing.md),
              child: AdminCard(
                  child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                    AdminSkeleton(width: 180, height: 16),
                    SizedBox(height: AdminSpacing.md),
                    AdminSkeleton(height: 12),
                    SizedBox(height: AdminSpacing.sm),
                    AdminSkeleton(width: 240, height: 12),
                  ])))));
}

class AdminEmptyState extends ConsumerWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;
  const AdminEmptyState(
      {super.key,
      this.icon = Icons.inbox_outlined,
      required this.title,
      required this.subtitle,
      this.actionLabel,
      this.onAction});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Center(
        child: Padding(
            padding: const EdgeInsets.all(AdminSpacing.xxxl),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  padding: const EdgeInsets.all(AdminSpacing.xl),
                  decoration: BoxDecoration(
                      color: t.surfaceAlt, shape: BoxShape.circle),
                  child: Icon(icon, size: 36, color: t.textMuted)),
              const SizedBox(height: AdminSpacing.lg),
              Text(title,
                  textAlign: TextAlign.center,
                  style: AdminText.sectionTitle(t)),
              const SizedBox(height: AdminSpacing.sm),
              Text(subtitle,
                  textAlign: TextAlign.center, style: AdminText.caption(t)),
              if (actionLabel != null && onAction != null) ...[
                const SizedBox(height: AdminSpacing.xl),
                AdminButton(label: actionLabel!, onPressed: onAction)
              ],
            ])));
  }
}

class AdminErrorState extends ConsumerWidget {
  final String message;
  final VoidCallback? onRetry;
  final VoidCallback? onSignInAgain;
  const AdminErrorState({
    super.key,
    required this.message,
    this.onRetry,
    this.onSignInAgain,
  });
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final t = ref.watch(themeTokensProvider);
    return Center(
        child: Padding(
            padding: const EdgeInsets.all(AdminSpacing.xxxl),
            child: Column(mainAxisSize: MainAxisSize.min, children: [
              Container(
                  padding: const EdgeInsets.all(AdminSpacing.lg),
                  decoration: BoxDecoration(
                      color: t.danger.withOpacity(0.1), shape: BoxShape.circle),
                  child: Icon(Icons.error_outline, size: 32, color: t.danger)),
              const SizedBox(height: AdminSpacing.lg),
              Text('Something went wrong', style: AdminText.sectionTitle(t)),
              const SizedBox(height: AdminSpacing.sm),
              Text(message,
                  textAlign: TextAlign.center,
                  maxLines: 4,
                  overflow: TextOverflow.ellipsis,
                  style: AdminText.caption(t)),
              if (onRetry != null) ...[
                const SizedBox(height: AdminSpacing.xl),
                AdminButton(
                    label: 'Retry',
                    icon: Icons.refresh,
                    variant: AdminButtonVariant.secondary,
                    onPressed: onRetry)
              ],
              if (onSignInAgain != null) ...[
                const SizedBox(height: AdminSpacing.md),
                AdminButton(
                  label: 'Sign in again',
                  icon: Icons.login_rounded,
                  onPressed: onSignInAgain,
                ),
              ],
            ])));
  }
}

class AdminAsyncView<T> extends StatelessWidget {
  final AsyncValue<T> value;
  final Widget Function(T data) data;
  final Widget? loading;
  final VoidCallback? onRetry;
  const AdminAsyncView(
      {super.key,
      required this.value,
      required this.data,
      this.loading,
      this.onRetry});
  @override
  Widget build(BuildContext context) => value.when(
      data: data,
      loading: () => loading ?? const AdminSkeletonList(),
      error: (e, _) =>
          AdminErrorState(message: e.toString(), onRetry: onRetry));
}
