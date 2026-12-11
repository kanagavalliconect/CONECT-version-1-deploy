import 'package:flutter/widgets.dart';

/// Shared navigator observer. Registered on the app's GoRouter so pages can
/// be notified when a pushed route (sheet / sub-page) is popped back to them.
final RouteObserver<ModalRoute<void>> appRouteObserver =
    RouteObserver<ModalRoute<void>>();

/// Call [refreshOnResume] automatically whenever the user returns to this page
/// (a pushed route is popped) or the app comes back to the foreground.
///
/// Mix into a `State` (typically `ConsumerState`) and implement
/// [refreshOnResume] to invalidate the providers that page watches. Pair with
/// `AsyncValue.when(skipLoadingOnRefresh: true, ...)` so the existing data stays
/// visible with a subtle loading indicator instead of a full-screen spinner.
mixin AutoRefreshOnResume<T extends StatefulWidget> on State<T>
    implements RouteAware {
  ModalRoute<void>? _subscribedRoute;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is ModalRoute<void> && route != _subscribedRoute) {
      appRouteObserver.unsubscribe(this);
      _subscribedRoute = route;
      appRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() => refreshOnResume();

  @override
  void didPush() {}

  @override
  void didPop() {}

  @override
  void didPushNext() {}

  @override
  void dispose() {
    appRouteObserver.unsubscribe(this);
    super.dispose();
  }

  /// Invalidate the providers this page depends on so they refetch.
  void refreshOnResume();
}