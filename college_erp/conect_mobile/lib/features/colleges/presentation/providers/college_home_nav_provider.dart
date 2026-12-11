import 'package:flutter_riverpod/flutter_riverpod.dart';

/// Controls which embedded tab the College Dashboard shows on mobile:
/// 0 = Dashboard, 1 = Feed, 2 = Career, 3 = Events.
///
/// The shared College Admin sidebar sets this and navigates back to the
/// dashboard so the side menu opens the SAME module as the bottom navigation.
final collegeHomeTabProvider = StateProvider<int>((ref) => 0);