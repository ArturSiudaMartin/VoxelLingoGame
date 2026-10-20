import '../../data/models/user_profile.dart';

class AuthFailure implements Exception {
  const AuthFailure(this.message);

  final String message;

  @override
  String toString() => message;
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
