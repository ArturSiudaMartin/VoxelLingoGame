import '../../data/models/user_profile.dart';
import '../cloud/cloud_account.dart';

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

  static const AuthFailure otherGoogleAccount = AuthFailure(
    'That Google account belongs to a different account on this phone.',
  );

  static const AuthFailure otherAccountEmail = AuthFailure(
    'The account with that email is already connected to a different Google account.',
  );

  /// Message for a throttled sign-in.
  static AuthFailure tooManyAttempts(Duration wait) {
    final seconds = wait.inSeconds + 1;
    final when = seconds < 90 ? '$seconds seconds' : '${(seconds / 60).ceil()} minutes';
    return AuthFailure('Too many attempts. Try again in $when.');
  }
}

/// Authentication behind an interface.
///
/// Accounts live on the device, so the app works offline. One can also be tied
/// to a Google account (see `CloudAccount`), whose sign-in has already been
/// checked by the time it gets here.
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

  /// Signs in the account tied to [user]. Failing that, ties the account that
  /// already uses their email address, or creates one.
  Future<UserProfile> signInWithCloudUser(CloudUser user);

  /// Ties the signed-in account to a Google account, or unties it with null.
  Future<UserProfile> setCloudUid(UserProfile profile, String? uid);

  Future<void> signOut();

  /// The signed-in user, or null. Called once at startup to decide the route.
  Future<UserProfile?> restoreSession();

  Future<void> saveProfile(UserProfile profile);
}
