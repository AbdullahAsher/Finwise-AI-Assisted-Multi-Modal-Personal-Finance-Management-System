/// Optional OAuth values (pass at build time or leave empty).
///
/// **Google (Android ID token):** In Firebase Console → Project settings → Your apps,
/// add a **Web** app and copy the **Web client ID** (ends in `.apps.googleusercontent.com`).
/// Also add your Android app’s **SHA-1** fingerprint, then download a fresh
/// `google-services.json` (it will include `oauth_client` entries).
///
/// ```bash
/// flutter run --dart-define=GOOGLE_WEB_CLIENT_ID=xxxxx.apps.googleusercontent.com
/// ```
///
/// **Android without dart-define:** add the same line to `android/local.properties`
/// (file is usually gitignored). Rebuild the app so Gradle injects
/// `default_web_client_id` for `google_sign_in`.
class OauthConfig {
  OauthConfig._();

  static const String googleWebClientId = String.fromEnvironment(
    'GOOGLE_WEB_CLIENT_ID',
    defaultValue: '',
  );
}
