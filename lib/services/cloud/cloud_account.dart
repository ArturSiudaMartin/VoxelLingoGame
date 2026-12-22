/// Someone Google has vouched for.
class CloudUser {
  const CloudUser({
    required this.uid,
    required this.email,
    required this.displayName,
  });

  final String uid;
  final String email;
  final String displayName;
}

/// A Google sign-in plus the one document it can reach: that person's saved
/// progress. An interface so tests can run without Firebase.
///
/// Every method that needs the network throws `AuthFailure`, with a message
/// fit to show, when it can't finish.
abstract class CloudAccount {
  /// Who is signed in. Remembered between launches, also offline.
  CloudUser? get current;

  /// Shows Google's account picker. Null if the person backs out.
  Future<CloudUser?> signIn();

  Future<void> signOut();

  /// The saved document, or null if there isn't one yet.
  Future<String?> read();

  /// Replaces the document with [change] of what's there now. Atomic, so
  /// two phones saving at once can't lose each other's work. [change] can
  /// run more than once.
  Future<void> update(String Function(String? saved) change);

  /// Deletes the document and the Google link, after confirming with Google
  /// that it's really them. False if they back out, with nothing deleted.
  Future<bool> delete();
}
