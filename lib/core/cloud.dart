import 'dart:async';
import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'account.dart';
import 'firebase_config.dart';
import 'models.dart';

/// The user's data as the server holds it. [version] changes with every write.
class CloudCopy {
  const CloudCopy(this.data, this.version);
  final String data;

  /// Null when the account holds nothing yet.
  final String? version;
}

/// Someone else, another phone, wrote in the meantime.
class CloudChanged implements Exception {
  const CloudChanged();
}

/// One document per user in Firestore, over its REST interface: reading and writing
/// a single text does not justify the whole Firestore SDK.
class CloudStore {
  CloudStore(this._token);

  final Future<String?> Function() _token;
  static const _patience = Duration(seconds: 20);
  late final _client = HttpClient()..connectionTimeout = _patience;

  static const _documents = 'projects/$firebaseProject/databases/(default)/documents';

  Uri _uri(String path) => firebaseEmulator == ''
      ? Uri.https('firestore.googleapis.com', '/v1/$path')
      : Uri.http('$firebaseEmulator:8080', '/v1/$path');

  Future<(int, String)> _send(String method, Uri uri, [Object? body]) => () async {
    final request = await _client.openUrl(method, uri);
    request.headers
      ..set(HttpHeaders.authorizationHeader, 'Bearer ${await _token()}')
      ..contentType = ContentType.json;
    if (body != null) request.add(utf8.encode(jsonEncode(body)));
    final response = await request.close();
    return (response.statusCode, await utf8.decodeStream(response));
  }().timeout(_patience);

  Future<CloudCopy?> read(String uid) async {
    final (status, body) = await _send('GET', _uri('$_documents/users/$uid'));
    if (status == 404) return null;
    if (status != 200) throw HttpException('cloud read: $status');
    final j = jsonDecode(body) as Map<String, dynamic>;
    final data = ((j['fields'] as Map?)?['data'] as Map?)?['stringValue'] as String?;
    return data == null ? null : CloudCopy(data, j['updateTime'] as String);
  }

  /// Replaces the copy that has [version]; null means there is none yet. Returns the new version.
  Future<String> write(String uid, String data, String? version) async {
    final (status, body) = await _send('POST', _uri('$_documents:commit'), {
      'writes': [
        {
          'update': {
            'name': '$_documents/users/$uid',
            'fields': {
              'data': {'stringValue': data},
            },
          },
          'currentDocument': version == null ? {'exists': false} : {'updateTime': version},
        },
      ],
    });
    if (status == 200) {
      final results = (jsonDecode(body) as Map<String, dynamic>)['writeResults'] as List;
      return (results.single as Map<String, dynamic>)['updateTime'] as String;
    }
    if (status == 409 || body.contains('FAILED_PRECONDITION') || body.contains('NOT_FOUND')) throw const CloudChanged();
    throw HttpException('cloud write: $status');
  }

  Future<void> delete(String uid) async {
    final (status, _) = await _send('DELETE', _uri('$_documents/users/$uid'));
    if (status != 200 && status != 404) throw HttpException('cloud delete: $status');
  }
}

enum CloudStatus { saved, saving, waiting }

/// Keeps the user's data in their account: sends it a moment after each change,
/// brings it back on a new phone, and asks when two phones went separate ways.
class CloudSync extends ChangeNotifier {
  CloudSync(this._prefs, this.auth, this._store);

  static const _uidKey = 'cloud.uid', _versionKey = 'cloud.version', _dirtyKey = 'cloud.dirty', _giftKey = 'cloud.gift';

  /// Whose data is on the phone; stays after a sign-out.
  static const _ownerKey = 'cloud.owner';
  static const _delay = Duration(seconds: 4);

  final SharedPreferences _prefs;
  final AuthService auth;
  final CloudStore _store;

  /// Set by AppState.
  late final String Function() local;
  late final bool Function() localIsEmpty;

  /// Takes the text over; false when that is not allowed now (strict mode).
  late final Future<bool> Function(String text) restore;

  /// The account's copy when it differs from the phone's and the user has to choose.
  CloudCopy? conflict;
  CloudStatus status = CloudStatus.saved;
  Timer? _timer;
  Future<void> _last = Future.value();

  Account? get account => auth.current;
  /// Until when PRO is a gift, in ms since 1970.
  int get giftUntil => account == null ? 0 : _prefs.getInt(_giftKey) ?? 0;
  bool get _dirty => _prefs.getBool(_dirtyKey) ?? false;

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  /// The data changed on this phone.
  void changed() {
    // Also while Firebase has ended the sign-in by itself, say after a password change elsewhere.
    if (account == null && !_prefs.containsKey(_uidKey)) return;
    unawaited(_prefs.setBool(_dirtyKey, true));
    _timer?.cancel();
    if (account == null) return;
    _timer = Timer(_delay, () => unawaited(_inTurn(_sync)));
  }

  /// One thing at a time, so that a sync never overlaps a sign-out, a deletion or another account.
  Future<T> _inTurn<T>(Future<T> Function() job) {
    final result = _last.then((_) => job());
    _last = result.then((_) {}, onError: (_) {});
    return result;
  }

  /// Brings phone and account together. Never throws: without internet it waits for the next chance.
  Future<void> sync() => _inTurn(() async {
    await _sync();
    await _readGift();
  });

  Future<void> _readGift() async {
    if (account == null) return;
    try {
      await _prefs.setInt(_giftKey, await auth.giftUntil());
      notifyListeners();
    } on AuthFailure catch (e) {
      debugPrint('gift: $e'); // the last known one stays
    }
  }

  Future<void> _sync() async {
    _timer?.cancel();
    final uid = account?.uid;
    if (uid == null || conflict != null) return;
    _show(CloudStatus.saving);
    final known = _prefs.getString(_uidKey) == uid ? _prefs.getString(_versionKey) : null;
    try {
      if (known != null && _dirty) {
        await _write(uid, known);
      } else {
        await _compare(uid, known);
      }
      _show(CloudStatus.saved);
    } on CloudChanged {
      await _compareAgain(uid, known);
    } on Exception catch (e) {
      debugPrint('cloud: $e');
      _show(CloudStatus.waiting);
    }
  }

  Future<void> _compareAgain(String uid, String? known) async {
    try {
      await _compare(uid, known);
      _show(CloudStatus.saved);
    } on Exception catch (e) {
      debugPrint('cloud: $e');
      _show(CloudStatus.waiting);
    }
  }

  Future<void> _compare(String uid, String? known) async {
    final copy = await _store.read(uid);
    if (account?.uid != uid) return; // signed out meanwhile
    if (copy == null) {
      // Gone from the server: make sure the account itself was not deleted on another phone.
      if (known != null) await auth.reload();
      if (account?.uid != uid) return;
      final owner = _prefs.getString(_ownerKey);
      if (owner == null || owner == uid || localIsEmpty()) return _write(uid, null);
      conflict = CloudCopy(const AppData(onboarded: true).encode(), null); // someone else's data is on the phone
      return notifyListeners();
    }
    if (copy.version == known) return;
    if (copy.data == local()) return _remember(uid, copy.version!);
    // Nothing of the phone's own would be lost: it is empty, or already in the account.
    if (localIsEmpty() || (known != null && !_dirty)) {
      try {
        if (await restore(copy.data)) return _remember(uid, copy.version!);
      } on FormatException catch (e) {
        debugPrint('cloud copy unreadable: $e'); // the user may put the phone's in its place
      }
    }
    conflict = copy;
    notifyListeners();
  }

  Future<void> _write(String uid, String? version) async {
    final text = local();
    final next = await _store.write(uid, text, version);
    await _remember(uid, next, sent: text);
  }

  Future<void> _remember(String uid, String version, {String? sent}) async {
    await _prefs.setString(_uidKey, uid);
    await _prefs.setString(_ownerKey, uid);
    await _prefs.setString(_versionKey, version);
    // A change made while sending is still to be sent.
    if (sent == null || sent == local()) await _prefs.setBool(_dirtyKey, false);
  }

  /// The user's answer to [conflict]. False when strict mode does not allow it now.
  Future<bool> resolve({required bool useAccount}) => _inTurn(() async {
    final copy = conflict, uid = account?.uid;
    if (copy == null || uid == null) return true;
    if (useAccount) {
      if (!await restore(copy.data)) return false;
      final version = copy.version;
      await (version == null ? _write(uid, null) : _remember(uid, version));
    } else {
      try {
        await _write(uid, copy.version);
      } on CloudChanged {
        conflict = null; // the account has a newer copy by now: look at that one first
        await _sync();
        return true;
      }
    }
    conflict = null;
    _show(CloudStatus.saved);
    return true;
  });

  /// The account's own details were read again.
  void refreshed() => notifyListeners();

  /// False, and still signed in, when changes could not be sent; [anyway] leaves them on the phone only.
  Future<bool> signOut({bool anyway = false}) => _inTurn(() async {
    if (_dirty && !anyway) await _sync();
    if (_dirty && !anyway) return false;
    await auth.signOut();
    await _forget();
    return true;
  });

  /// Deletes the account and its data on the server; the phone's data stays.
  Future<void> deleteAccount() => _inTurn(() async {
    await _store.delete(account!.uid);
    await auth.delete();
    await _forget();
  });

  Future<void> _forget() async {
    _timer?.cancel();
    conflict = null;
    status = CloudStatus.saved;
    for (final key in const [_uidKey, _versionKey, _dirtyKey, _giftKey]) {
      await _prefs.remove(key);
    }
    notifyListeners();
  }

  void _show(CloudStatus next) {
    status = next;
    notifyListeners();
  }
}
