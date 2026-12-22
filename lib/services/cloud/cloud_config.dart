/// Which Firebase project holds people's accounts and saved progress.
///
/// Until every value is filled in, the app runs exactly as it does without
/// an online copy and the Google button stays hidden. docs/GOOGLE_SIGN_IN.md
/// says where each one comes from.
///
/// These name the project; they don't grant access to it. What a signed-in
/// person may read and write is decided by `firestore.rules`.
abstract final class CloudConfig {
  static const projectId = '';
  static const messagingSenderId = '';
  static const androidAppId = '';
  static const androidApiKey = '';

  /// The *web* client id, even on Android: Google issues the sign-in for it.
  static const googleWebClientId = '';

  static bool get isComplete => ![
    projectId,
    messagingSenderId,
    androidAppId,
    androidApiKey,
    googleWebClientId,
  ].contains('');
}
