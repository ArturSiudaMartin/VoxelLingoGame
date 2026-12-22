import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_core/firebase_core.dart';
import 'package:flutter/foundation.dart';
import 'package:google_sign_in_platform_interface/google_sign_in_platform_interface.dart';

import '../auth/auth_service.dart';
import 'cloud_account.dart';
import 'cloud_config.dart';

/// [CloudAccount] on Firebase: Google for who, Firestore for what.
///
/// Each person has one document, `saves/<uid>`, which `firestore.rules`
/// keeps private to them.
class FirebaseCloudAccount implements CloudAccount {
  FirebaseCloudAccount._(this._auth, this._store, this._google);

  final FirebaseAuth _auth;
  final FirebaseFirestore _store;
  final GoogleSignInPlatform _google;

  /// Null if the project isn't configured or Firebase won't start. The app
  /// works without it, so that must never stop a launch.
  static Future<FirebaseCloudAccount?> start() async {
    if (!CloudConfig.isComplete) return null;
    try {
      await Firebase.initializeApp(
        options: const FirebaseOptions(
          apiKey: CloudConfig.androidApiKey,
          appId: CloudConfig.androidAppId,
          messagingSenderId: CloudConfig.messagingSenderId,
          projectId: CloudConfig.projectId,
        ),
      );
      final google = GoogleSignInPlatform.instance;
      await google.init(
        const InitParameters(serverClientId: CloudConfig.googleWebClientId),
      );
      final store = FirebaseFirestore.instance;
      // The phone's own database is the offline copy; a second one here
      // would only be a second thing to go stale.
      store.settings = const Settings(persistenceEnabled: false);
      return FirebaseCloudAccount._(FirebaseAuth.instance, store, google);
    } catch (e) {
      if (kDebugMode) debugPrint('Firebase did not start: $e');
      return null;
    }
  }

  @override
  CloudUser? get current => _describe(_auth.currentUser);

  @override
  Future<CloudUser?> signIn() => _friendly(() async {
    final credential = await _askGoogle();
    if (credential == null) return null;
    final result = await _auth.signInWithCredential(credential);
    return _describe(result.user);
  });

  @override
  Future<void> signOut() async {
    await _auth.signOut();
    await _google.signOut(const SignOutParams());
  }

  @override
  Future<String?> read() => _friendly(() async {
    final saved = await _document
        .get(const GetOptions(source: Source.server))
        .timeout(_patience);
    return saved.data()?['data'] as String?;
  });

  @override
  Future<void> update(String Function(String? saved) change) =>
      _friendly(() async {
        final document = _document;
        await _store.runTransaction((transaction) async {
          final saved = await transaction.get(document);
          transaction.set(document, {
            'data': change(saved.data()?['data'] as String?),
            'savedAt': FieldValue.serverTimestamp(),
          });
        }, timeout: _patience);
      });

  @override
  Future<bool> delete() => _friendly(() async {
    final user = _auth.currentUser;
    if (user == null) return false;
    // Firebase wants a fresh sign-in before deleting an account. Asking
    // first means backing out leaves everything as it was.
    final credential = await _askGoogle();
    if (credential == null) return false;
    await user.reauthenticateWithCredential(credential);
    await _document.delete().timeout(_patience);
    await user.delete();
    await signOut();
    return true;
  });

  static const _patience = Duration(seconds: 12);

  DocumentReference<Map<String, dynamic>> get _document {
    final uid = _auth.currentUser?.uid;
    if (uid == null) throw const AuthFailure('Sign in with Google first.');
    return _store.collection('saves').doc(uid);
  }

  Future<OAuthCredential?> _askGoogle() async {
    try {
      final result = await _google.authenticate(const AuthenticateParameters());
      final token = result.authenticationTokens.idToken;
      if (token == null) throw const AuthFailure(_failed);
      return GoogleAuthProvider.credential(idToken: token);
    } on GoogleSignInException catch (e) {
      // Android also reports a wrong signing key or client id as "canceled",
      // so leave a trace for whoever is setting this up.
      if (kDebugMode) debugPrint('Google sign-in: $e');
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      throw const AuthFailure(_failed);
    }
  }

  static CloudUser? _describe(User? user) => user == null
      ? null
      : CloudUser(
          uid: user.uid,
          email: user.email ?? '',
          displayName: user.displayName ?? '',
        );

  static const _failed = "Google sign-in didn't work. Please try again.";

  static Future<T> _friendly<T>(Future<T> Function() work) async {
    try {
      return await work();
    } on AuthFailure {
      rethrow;
    } catch (e) {
      if (kDebugMode) debugPrint('Cloud request failed: $e');
      if (e is FirebaseAuthException && e.code == 'user-mismatch') {
        throw const AuthFailure('That is a different Google account.');
      }
      throw const AuthFailure(
        "Couldn't reach your saved progress. Check your connection and try again.",
      );
    }
  }
}
