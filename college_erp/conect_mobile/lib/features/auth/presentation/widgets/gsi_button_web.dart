import 'dart:async';

import 'package:flutter/material.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';
import 'package:google_sign_in_web/google_sign_in_web.dart';

/// Callback fired with a Google ID token (credential) on web.
typedef GsiIdTokenCallback = void Function(String idToken);

/// Web-only: initialize the GIS platform with our Web client ID so the rendered
/// button can mint an ID token (credential) for the backend.
Future<void>? _webInitialization;
Future<void> initGsiWeb(String clientId) =>
    _webInitialization ??= GoogleSignIn.instance.initialize(clientId: clientId);

/// Web-only: listen directly to the platform user stream (the facade's stream is
/// lazily subscribed and unreliable for renderButton). Fires `cb` with the
/// reliable `idToken` carried by the GIS credential.
StreamSubscription listenGsiWeb(GsiIdTokenCallback cb) {
  return GoogleSignIn.instance.authenticationEvents.listen((event) {
    if (event is! GoogleSignInAuthenticationEventSignIn) return;
    final token = event.user.authentication.idToken;
    if (token != null && token.isNotEmpty) cb(token);
  });
}

/// Web-only: renders the official Google Identity Services button.
Widget buildGsiWebButton(bool busy) {
  if (busy) {
    return const Center(
      child: SizedBox(
        width: 18,
        height: 18,
        child: CircularProgressIndicator(strokeWidth: 2),
      ),
    );
  }
  final plugin = GoogleSignInPlatform.instance as GoogleSignInPlugin;
  return SizedBox(height: 50, child: plugin.renderButton());
}
