import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:google_sign_in/google_sign_in.dart';

import 'firebase_config.dart';
import 'i18n.dart';

const minPassword = 8;

/// Who is signed in.
class Account {
  const Account({required this.uid, required this.email, this.name = '', this.verified = true, this.hasPassword = false});

  final String uid;

  /// Empty when someone signed in with Apple and shared none.
  final String email;
  final String name;
  final bool verified;
  final bool hasPassword;
}

/// A sign-in problem to tell the user about; [key] names the text.
class AuthFailure implements Exception {
  const AuthFailure(this.key);
  final String key;

  @override
  String toString() => 'AuthFailure($key)';
}

/// Everything here throws only [AuthFailure]. The `bool` answers are false when the user cancelled.
abstract interface class AuthService {
  Account? get current;
  Future<bool> google();
  Future<bool> apple();
  Future<void> signUp(String email, String password);
  Future<void> signIn(String email, String password);

  /// Mails a link to a page for a new password. Does not reveal whether the address has an account.
  Future<void> sendReset(String email);
  Future<void> sendVerification();

  /// Asks the server again, for example after the link in the mail was opened.
  Future<void> reload();

  /// The proof for the server's data rules.
  Future<String?> token();

  /// Until when the administrator gave this account PRO, in ms since 1970; 0 for no gift. Asks the server.
  Future<int> giftUntil();
  Future<void> signOut();

  /// Confirms who is holding the phone; [password] for accounts that have one.
  Future<bool> confirmIdentity({String? password});

  /// Needs [confirmIdentity] right before.
  Future<void> delete();
}

class FirebaseAccounts implements AuthService {
  FirebaseAccounts() {
    if (firebaseEmulator != '') _auth.useAuthEmulator(firebaseEmulator, 9099, automaticHostMapping: false);
  }

  final _auth = FirebaseAuth.instance;
  Future<void>? _googleReady;

  /// From the last Apple confirmation; Apple wants its access revoked when the account goes.
  String? _appleCode;

  @override
  Account? get current {
    final u = _auth.currentUser;
    if (u == null) return null;
    return Account(
      uid: u.uid,
      email: u.email ?? '',
      name: u.displayName ?? '',
      verified: u.emailVerified || u.email == null,
      hasPassword: _has(u, 'password'),
    );
  }

  static bool _has(User u, String provider) => u.providerData.any((p) => p.providerId == provider);

  @override
  Future<bool> google() => _run(() async {
    final credential = await _googleCredential();
    if (credential == null) return false;
    await _auth.signInWithCredential(credential);
    return true;
  });

  Future<AuthCredential?> _googleCredential() async {
    final google = GoogleSignIn.instance;
    try {
      await (_googleReady ??= google.initialize(clientId: googleClientId, serverClientId: googleServerClientId));
      final account = await google.authenticate();
      return GoogleAuthProvider.credential(idToken: account.authentication.idToken);
    } on GoogleSignInException catch (e) {
      if (e.code == GoogleSignInExceptionCode.canceled) return null;
      debugPrint('google sign-in: $e');
      throw AuthFailure(e.code == GoogleSignInExceptionCode.interrupted ? 'authNetwork' : 'authGoogle');
    } on PlatformException catch (e) {
      _googleReady = null;
      debugPrint('google sign-in: $e');
      throw const AuthFailure('authGoogle');
    }
  }

  @override
  Future<bool> apple() => _run(() async {
    await _auth.signInWithProvider(_appleProvider());
    return true;
  });

  static AppleAuthProvider _appleProvider() => AppleAuthProvider()
    ..addScope('email')
    ..addScope('name');

  @override
  Future<void> signUp(String email, String password) => _run(() async {
    await _auth.setLanguageCode(languageCode);
    final made = await _auth.createUserWithEmailAndPassword(email: email, password: password);
    try {
      await made.user?.sendEmailVerification();
    } on FirebaseAuthException catch (e) {
      debugPrint('verification mail: ${e.code}'); // it can be sent again from the account page
    }
    return true;
  });

  @override
  Future<void> signIn(String email, String password) =>
      _run(() async {
        await _auth.signInWithEmailAndPassword(email: email, password: password);
        return true;
      });

  @override
  Future<void> sendReset(String email) => _run(() async {
    await _auth.setLanguageCode(languageCode);
    try {
      await _auth.sendPasswordResetEmail(email: email);
    } on FirebaseAuthException catch (e) {
      if (e.code != 'user-not-found') rethrow;
    }
    return true;
  });

  @override
  Future<void> sendVerification() => _run(() async {
    await _auth.setLanguageCode(languageCode);
    await _auth.currentUser?.sendEmailVerification();
    return true;
  });

  @override
  Future<void> reload() => _run(() async {
    await _auth.currentUser?.reload();
    return true;
  });

  @override
  Future<String?> token() async => _auth.currentUser?.getIdToken();

  @override
  Future<int> giftUntil() async {
    var until = 0;
    await _run(() async {
      final signed = await _auth.currentUser?.getIdTokenResult(true);
      until = (signed?.claims?['proUntil'] as num?)?.toInt() ?? 0;
      return true;
    });
    return until;
  }

  @override
  Future<void> signOut() => _run(() async {
    await _auth.signOut();
    await _leaveGoogle((google) => google.signOut());
    return true;
  });

  @override
  Future<bool> confirmIdentity({String? password}) => _run(() async {
    final u = _auth.currentUser!;
    if (password != null) {
      await u.reauthenticateWithCredential(EmailAuthProvider.credential(email: u.email!, password: password));
    } else if (_has(u, 'apple.com')) {
      final again = await u.reauthenticateWithProvider(_appleProvider());
      _appleCode = again.additionalUserInfo?.authorizationCode;
    } else {
      final credential = await _googleCredential();
      if (credential == null) return false;
      await u.reauthenticateWithCredential(credential);
    }
    return true;
  });

  @override
  Future<void> delete() => _run(() async {
    final code = _appleCode;
    if (code != null) {
      try {
        await _auth.revokeTokenWithAuthorizationCode(code);
      } on FirebaseAuthException catch (e) {
        debugPrint('apple revoke: ${e.code}'); // must not keep the account from being deleted
      }
    }
    await _auth.currentUser?.delete();
    await _leaveGoogle((google) => google.disconnect());
    return true;
  });

  /// Forgets the Google choice on this phone. The FOKUS side is already done, so a failure is only logged.
  Future<void> _leaveGoogle(Future<void> Function(GoogleSignIn google) action) async {
    if (_googleReady == null) return;
    try {
      await action(GoogleSignIn.instance);
    } on Exception catch (e) {
      debugPrint('google sign-out: $e');
    }
  }

  Future<bool> _run(Future<bool> Function() action) async {
    try {
      return await action();
    } on FirebaseAuthException catch (e) {
      debugPrint('auth: ${e.code} ${e.message}');
      // 1001 is Apple's own code for a closed sheet.
      if (e.code.contains('cancel') || (e.message ?? '').contains('error 1001')) return false;
      throw AuthFailure(failureKey(e.code));
    }
  }
}

/// Firebase error codes to texts.
@visibleForTesting
String failureKey(String code) => switch (code) {
  'invalid-credential' || 'wrong-password' || 'user-not-found' || 'invalid-login-credentials' || 'user-mismatch' => 'authWrong',
  'email-already-in-use' => 'authTaken',
  'account-exists-with-different-credential' => 'authOther',
  'invalid-email' => 'authEmail',
  'weak-password' || 'password-does-not-meet-requirements' => 'authWeak',
  'user-disabled' => 'authDisabled',
  'too-many-requests' => 'authMany',
  'network-request-failed' => 'authNetwork',
  _ => 'failed',
};
