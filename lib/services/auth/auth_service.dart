import '../../data/models/user_profile.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
}

/// Rules every account store applies to what's typed on the sign-in form,
/// so the web and device stores can't drift apart.
class AuthInput {
  const AuthInput._();

  static const int maxEmailLength = 254;
  static const int maxNameLength = 40;
  static const int minPasswordLength = 8;
  static const int maxPasswordLength = 128;

  static String email(String raw) => raw.trim().toLowerCase();

  /// Display names are shown on name tags and spoken to by characters:
  /// no control characters, no runaway length.
  static String name(String raw, {required String fallbackEmail}) {
    final cleaned = raw
        .replaceAll(RegExp('[\u0000-\u001F\u007F\u200B-\u200F\u202A-\u202E]'), '')
        .replaceAll(RegExp(r'\s+'), ' ')
        .trim();
    final name = cleaned.isEmpty ? fallbackEmail.split('@').first : cleaned;
    return name.length > maxNameLength ? name.substring(0, maxNameLength) : name;
  }

  static void validateEmail(String email) {
    if (email.length > maxEmailLength ||
        !RegExp(r'^[^@\s]+@[^@\s]+\.[^@\s]+$').hasMatch(email)) {
      throw const AuthFailure('That email address does not look right.');
    }
  }

  static void validateNewPassword(String password) {
    if (password.length < minPasswordLength) {
      throw const AuthFailure('Password must be at least 8 characters.');
    }
    if (password.length > maxPasswordLength) {
      throw const AuthFailure('Password must be at most 128 characters.');
    }
  }

  /// Message for a throttled sign-in.
  static AuthFailure tooManyAttempts(Duration wait) {
    final seconds = wait.inSeconds + 1;
    final when = seconds < 90 ? '$seconds seconds' : '${(seconds / 60).ceil()} minutes';
    return AuthFailure('Too many attempts. Try again in $when.');
  }
}

/// Authentication behind an interface.
///
/// The MVP implementation stores accounts on the device ([LocalAuthService]).
/// The interface is what matters: dropping in Firebase Auth later means a new
/// implementation plus one line in `service_locator.dart`, and the rest of the
/// app is unaffected.
abstract class AuthService {
  Future<UserProfile> signUpWithEmail({
    required String email,
    required String password,
    required String displayName,
  });

  Future<UserProfile> signInWithEmail({
    required String email,
    required String password,
  });

  /// Structured now, real later. Throws [AuthFailure] until a provider is
  /// wired up — the UI catches that and shows a "coming soon" message rather
  /// than pretending the button is broken.
  Future<UserProfile> signInWithProvider(AuthProvider provider);

  Future<void> signOut();

  /// The signed-in user, or null. Called once at startup to decide the route.
  Future<UserProfile?> restoreSession();

  Future<void> saveProfile(UserProfile profile);
}
