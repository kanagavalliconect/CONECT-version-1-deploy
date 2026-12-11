import 'dart:async';

import 'package:flutter/material.dart';

/// Non-web stub: Android/iOS use the standard `signIn` flow; no GSI web button.
typedef GsiIdTokenCallback = void Function(String idToken);

Future<void> initGsiWeb(String clientId) async {}

StreamSubscription listenGsiWeb(GsiIdTokenCallback cb) =>
    Stream.empty().listen((_) {});

Widget buildGsiWebButton(bool busy) => const SizedBox.shrink();