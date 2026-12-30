import 'package:firebase_core/firebase_core.dart';

import 'blocker.dart';

/// The FOKUS project in Firebase. How to get these values: docs/HISOB.md.
/// They identify the project and are not secret; access is guarded by firestore.rules.
/// While [_projectId] is empty the app works without accounts and shows no sign-in.
const _projectId = '';
const _senderId = '';
const _androidKey = '';
const _androidAppId = '';
const _iosKey = '';
const _iosAppId = '';

/// OAuth client of the type "Web application": Google issues the ID token for Firebase to it.
const _webClientId = '';

/// OAuth client of the type "iOS". ios/scripts/setup_ios.rb reads this line for the URL scheme.
const _iosClientId = '';

/// For development: the computer that runs `firebase emulators:start`, as the phone sees it.
const firebaseEmulator = String.fromEnvironment('FIREBASE_EMULATOR');

const _demo = firebaseEmulator != '';
const firebaseProject = _demo ? 'demo-fokus' : _projectId;
const accountsAvailable = firebaseProject != '';

String? get googleClientId => isIos ? _iosClientId : null;
String get googleServerClientId => _webClientId;

FirebaseOptions get firebaseOptions => FirebaseOptions(
  projectId: firebaseProject,
  messagingSenderId: _demo ? '1' : _senderId,
  apiKey: _demo ? 'demo' : (isIos ? _iosKey : _androidKey),
  appId: _demo ? '1:1:android:1' : (isIos ? _iosAppId : _androidAppId),
  iosBundleId: 'uz.fokus.app',
  iosClientId: _iosClientId,
);
