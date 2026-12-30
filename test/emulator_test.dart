import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:fokus/core/cloud.dart';
import 'package:fokus/core/firebase_config.dart';

/// Against the real rules in firestore.rules:
///   firebase emulators:start --project demo-fokus
///   flutter test test/emulator_test.dart --dart-define=FIREBASE_EMULATOR=127.0.0.1
void main() {
  HttpOverrides.global = null; // the test framework answers every request with 400
  late final http = HttpClient();

  Future<Map<String, dynamic>> post(String path, Map<String, Object> body) async {
    final request = await http.postUrl(Uri.parse('http://$firebaseEmulator:9099/identitytoolkit.googleapis.com/v1/$path?key=demo'));
    request.headers.contentType = ContentType.json;
    request.write(jsonEncode(body));
    final response = await request.close();
    final answer = jsonDecode(await utf8.decodeStream(response)) as Map<String, dynamic>;
    if (response.statusCode != 200) throw HttpException('$answer');
    return answer;
  }

  Future<(String, String)> newUser() async {
    final a = await post('accounts:signUp', {
      'email': 'u${DateTime.now().microsecondsSinceEpoch}@example.com',
      'password': '12345678',
      'returnSecureToken': true,
    });
    return (a['localId'] as String, a['idToken'] as String);
  }

  test('the server keeps one copy per user and guards it', () async {
    final (uid, token) = await newUser();
    final (other, otherToken) = await newUser();
    final store = CloudStore(() async => token);
    final stranger = CloudStore(() async => otherToken);

    expect(await store.read(uid), isNull);
    final first = await store.write(uid, '{"name":"O‘zim"}', null);
    expect((await store.read(uid))!.version, first);
    expect((await store.read(uid))!.data, '{"name":"O‘zim"}');
    await expectLater(store.write(uid, 'x', null), throwsA(isA<CloudChanged>()));

    final second = await store.write(uid, 'ikki', first);
    await expectLater(store.write(uid, 'eski', first), throwsA(isA<CloudChanged>()));
    expect((await store.read(uid))!.version, second);

    await expectLater(stranger.read(uid), throwsA(isA<HttpException>()));
    await expectLater(stranger.write(uid, 'x', second), throwsA(isA<HttpException>()));
    await expectLater(stranger.delete(uid), throwsA(isA<HttpException>()));
    await expectLater(store.read(other), throwsA(isA<HttpException>()));
    await expectLater(store.write(uid, 'x' * 1000001, second), throwsA(isA<HttpException>()));

    await store.delete(uid);
    expect(await store.read(uid), isNull);
    await expectLater(store.write(uid, 'x', second), throwsA(isA<CloudChanged>()));
  }, skip: firebaseEmulator == '' ? 'needs the Firebase emulators' : false);
}
