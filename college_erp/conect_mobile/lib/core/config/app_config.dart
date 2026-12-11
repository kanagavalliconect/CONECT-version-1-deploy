/// Build-time configuration supplied via `--dart-define`.
///
/// Google Sign-In needs the OAuth **Web** client ID on every platform:
///  - Web: passed as `clientId`.
///  - Android: passed as `serverClientId` so the ID token `aud` equals this
///    value (the backend verifies `aud === GOOGLE_CLIENT_ID`).
///
/// Provide it at build/run time, e.g.:
///   flutter run -d chrome  --dart-define=GOOGLE_CLIENT_ID=xxxxx.apps.googleusercontent.com
///   flutter build apk      --dart-define=GOOGLE_CLIENT_ID=xxxxx.apps.googleusercontent.com
///
/// The SAME value must be set as `GOOGLE_CLIENT_ID` on the NestJS backend.
class AppConfig {
  const AppConfig._();

  static const String googleClientId =
      String.fromEnvironment('GOOGLE_CLIENT_ID', defaultValue: '');

  static bool get isGoogleConfigured => googleClientId.isNotEmpty;
}