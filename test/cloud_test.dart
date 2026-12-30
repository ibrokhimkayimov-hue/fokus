import 'package:flutter_test/flutter_test.dart';
import 'package:fokus/core/account.dart';
import 'package:fokus/core/app_state.dart';
import 'package:fokus/core/cloud.dart';
import 'package:fokus/core/i18n.dart';
import 'package:fokus/core/models.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'fake_account.dart';
import 'fake_native.dart';

const someone = Account(uid: 'u', email: 'a@example.com');
final mine = const AppData(name: 'Men', onboarded: true, blocked: ['com.game']);
final theirs = const AppData(name: 'Hisob', onboarded: true, blocked: ['com.bank']);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  late FakeNative native;
  late FakeAuth auth;
  late FakeCloud server;
  late CloudSync cloud;

  setUp(() {
    native = FakeNative();
    auth = FakeAuth();
    server = FakeCloud();
  });

  Future<AppState> open(AppData data) async {
    SharedPreferences.setMockInitialValues({'data': data.encode()});
    final prefs = await SharedPreferences.getInstance();
    cloud = CloudSync(prefs, auth, server);
    final app = AppState(prefs, cloud: cloud);
    await app.start(withStore: false);
    addTearDown(app.dispose);
    return app;
  }

  AppData stored() => AppData.decode(server.copies['u']!.data);

  test('without an account nothing is sent', () async {
    final app = await open(mine);
    await app.update(mine.copyWith(name: 'X'));
    await cloud.sync();
    expect(server.copies, isEmpty);
  });

  test('a first sign-in puts the phone’s data into the account', () async {
    await open(mine);
    auth.current = someone;
    await cloud.sync();
    expect(stored().name, 'Men');
    expect(cloud.status, CloudStatus.saved);
  });

  test('an empty phone gets the account’s data', () async {
    final app = await open(const AppData());
    server.put('u', theirs.encode());
    auth.current = someone;
    await cloud.sync();
    expect(app.data.name, 'Hisob');
    expect(cloud.conflict, isNull);
  });

  test('different data on both sides is never replaced without asking', () async {
    final app = await open(mine);
    server.put('u', theirs.encode());
    auth.current = someone;
    await cloud.sync();
    expect(cloud.conflict, isNotNull);
    expect(app.data.name, 'Men');
    expect(stored().name, 'Hisob');
    expect(await cloud.resolve(useAccount: false), isTrue);
    expect(stored().name, 'Men');
    expect(cloud.conflict, isNull);
  });

  test('choosing the account’s copy replaces the phone’s', () async {
    final app = await open(mine);
    server.put('u', theirs.encode());
    auth.current = someone;
    await cloud.sync();
    expect(await cloud.resolve(useAccount: true), isTrue);
    expect(app.data.name, 'Hisob');
  });

  test('strict mode cannot be escaped through the account', () async {
    final app = await open(mine);
    await app.update(app.data.copyWith(strict: true));
    await app.startSession();
    server.put('u', const AppData(onboarded: true, name: 'Bo‘sh', limits: {'x': 5}).encode());
    auth.current = someone;
    await cloud.sync();
    expect(await cloud.resolve(useAccount: true), isFalse);
    expect(app.data.blocked, ['com.game']);
  });

  test('later changes are sent, another phone’s are taken over', () async {
    final app = await open(mine);
    auth.current = someone;
    await cloud.sync();
    await app.update(app.data.copyWith(name: 'Yangi'));
    await cloud.sync();
    expect(stored().name, 'Yangi');
    server.put('u', theirs.encode());
    await cloud.sync();
    expect(app.data.name, 'Hisob');
  });

  test('changes on two phones at once lead to the question', () async {
    final app = await open(mine);
    auth.current = someone;
    await cloud.sync();
    await app.update(app.data.copyWith(name: 'Shu'));
    server.put('u', theirs.encode());
    await cloud.sync();
    expect(cloud.conflict, isNotNull);
    expect(app.data.name, 'Shu');
  });

  test('without internet the change waits and goes later', () async {
    final app = await open(mine);
    auth.current = someone;
    await cloud.sync();
    server.offline = true;
    await app.update(app.data.copyWith(name: 'Kutadi'));
    await cloud.sync();
    expect(cloud.status, CloudStatus.waiting);
    server.offline = false;
    await cloud.sync();
    expect(stored().name, 'Kutadi');
  });

  test('a running session stays on its phone', () async {
    final app = await open(mine);
    auth.current = someone;
    await app.startSession();
    await cloud.sync();
    expect(stored().active, isNull);
    expect(app.data.active, isNotNull);
    expect(native.session, isNotNull);
  });

  test('a damaged copy in the account does not harm the phone', () async {
    final app = await open(const AppData());
    server.put('u', '{"oops"');
    auth.current = someone;
    await cloud.sync();
    expect(app.data.blocked, isEmpty);
    expect(cloud.conflict, isNotNull);
    expect(await cloud.resolve(useAccount: false), isTrue);
    expect(stored().blocked, isEmpty);
  });

  test('deleting the account removes the server’s copy, not the phone’s', () async {
    final app = await open(mine);
    auth.current = someone;
    await cloud.sync();
    await cloud.deleteAccount();
    expect(server.copies, isEmpty);
    expect(auth.calls.last, 'delete');
    expect(app.data.name, 'Men');
  });

  test('without internet an account is not half deleted', () async {
    await open(mine);
    auth.current = someone;
    server.offline = true;
    await expectLater(cloud.deleteAccount(), throwsException);
    expect(auth.calls, isNot(contains('delete')));
  });

  test('another user on the same phone does not silently inherit the data', () async {
    final app = await open(mine);
    auth.current = someone;
    await cloud.sync();
    await cloud.signOut();
    auth.current = const Account(uid: 'v', email: 'b@example.com');
    await cloud.sync();
    expect(server.copies.keys, ['u']);
    expect(cloud.conflict, isNotNull);
    expect(await cloud.resolve(useAccount: true), isTrue);
    expect(AppData.decode(server.copies['v']!.data).name, isEmpty);
    expect(app.data.blocked, isEmpty);
    expect(stored().name, 'Men');
  });

  test('changes made while the sign-in had lapsed are not overwritten', () async {
    final app = await open(mine);
    auth.current = someone;
    await cloud.sync();
    auth.current = null;
    await app.update(app.data.copyWith(name: 'Orada'));
    server.put('u', theirs.encode());
    auth.current = someone;
    await cloud.sync();
    expect(app.data.name, 'Orada');
    expect(cloud.conflict, isNotNull);
  });

  test('an account deleted on another phone is not filled again', () async {
    final app = await open(mine);
    auth.current = someone;
    await cloud.sync();
    server.copies.clear();
    auth.failure = 'failed'; // the server no longer knows the user
    await app.update(app.data.copyWith(name: 'X'));
    await cloud.sync();
    expect(server.copies, isEmpty);
  });

  test('signing out offline does not hide unsent changes', () async {
    final app = await open(mine);
    auth.current = someone;
    await cloud.sync();
    server.offline = true;
    await app.update(app.data.copyWith(name: 'X'));
    expect(await cloud.signOut(), isFalse);
    expect(cloud.account, isNotNull);
    expect(await cloud.signOut(anyway: true), isTrue);
    expect(cloud.account, isNull);
  });

  test('every failure has a text', () {
    for (final code in ['wrong-password', 'email-already-in-use', 'invalid-email', 'weak-password', 'user-disabled', 'too-many-requests', 'network-request-failed', '?', 'account-exists-with-different-credential']) {
      expect(texts, contains(failureKey(code)));
    }
  });

  test('a gift opens PRO, and goes when it is taken back or on signing out', () async {
    auth
      ..current = someone
      ..gift = DateTime.now().add(const Duration(days: 30)).millisecondsSinceEpoch;
    final app = await open(mine);
    await cloud.sync();
    expect(app.pro && app.gifted, isTrue);

    app.setPro(true); // also bought: the subscription is what the profile shows
    expect(app.pro && !app.gifted, isTrue);
    app.setPro(false);
    expect(app.pro, isTrue);

    auth.gift = 0;
    await cloud.sync();
    expect(app.pro, isFalse);

    auth.gift = DateTime.now().add(const Duration(days: 1)).millisecondsSinceEpoch;
    await cloud.sync();
    expect(app.pro, isTrue);
    await cloud.signOut();
    expect(app.pro, isFalse);
  });

  test('a gift that has run out does not open PRO', () async {
    auth
      ..current = someone
      ..gift = DateTime.now().millisecondsSinceEpoch - 1;
    final app = await open(mine);
    await cloud.sync();
    expect(app.pro, isFalse);
  });
}
