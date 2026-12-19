/// Coordinates playback only for the School Campus Feed.
///
/// Multiple UI events can pause playback (route changes, the app lifecycle,
/// and the school navigation drawer). Keeping each reason separate prevents
/// one event from resuming a video while another pause condition is still on.
class SchoolFeedPlayback {
  SchoolFeedPlayback._();

  static final Set<String> _pauseReasons = <String>{};
  static final Set<void Function(bool)> _listeners = <void Function(bool)>{};

  static bool get isActive => _pauseReasons.isEmpty;

  static void addListener(void Function(bool) listener) {
    _listeners.add(listener);
    listener(isActive);
  }

  static void removeListener(void Function(bool) listener) {
    _listeners.remove(listener);
  }

  static void setPaused(String reason, bool paused) {
    final wasActive = isActive;
    if (paused) {
      _pauseReasons.add(reason);
    } else {
      _pauseReasons.remove(reason);
    }
    final active = isActive;
    if (active == wasActive) return;
    for (final listener in _listeners.toList()) {
      listener(active);
    }
  }
}
