import 'dart:io';

import 'package:fokus/core/account.dart';
import 'package:fokus/core/cloud.dart';

class FakeAuth implements AuthService {
  @override
  Account? current;
  final calls = <String>[];
  String? failure;
  bool cancelled = false;

  void _call(String what) {
    calls.add(what);
    if (failure != null) throw AuthFailure(failure!);
  }

  bool _enter(String what, Account account) {
    _call(what);
    if (cancelled) return false;
    current = account;
    return true;
  }

  @override
  Future<bool> google() async => _enter('google', const Account(uid: 'g', email: 'a@example.com', name: 'Ali'));
  @override
  Future<bool> apple() async => _enter('apple', const Account(uid: 'p', email: ''));
  @override
  Future<void> signUp(String email, String password) async =>
      _enter('signUp $email', Account(uid: 'e', email: email, verified: false, hasPassword: true));
  @override
  Future<void> signIn(String email, String password) async =>
      _enter('signIn $email', Account(uid: 'e', email: email, hasPassword: true));
  @override
  Future<void> sendReset(String email) async => _call('reset $email');
  @override
  Future<void> sendVerification() async => _call('verify');
  @override
  Future<void> reload() async => _call('reload');
  @override
  Future<String?> token() async => 'token';
  int gift = 0;
  @override
  Future<int> giftUntil() async => gift;
  @override
  Future<void> signOut() async {
    _call('signOut');
    current = null;
  }

  @override
  Future<bool> confirmIdentity({String? password}) async {
    _call('confirm $password');
    return !cancelled;
  }

  @override
  Future<void> delete() async {
    _call('delete');
    current = null;
  }
}

/// The server: one text per user, a new version for every write.
class FakeCloud implements CloudStore {
  final copies = <String, CloudCopy>{};
  int _version = 0;
  bool offline = false;

  void put(String uid, String data) => copies[uid] = CloudCopy(data, '${++_version}');

  void _reach() {
    if (offline) throw const SocketException('offline');
  }

  @override
  Future<CloudCopy?> read(String uid) async {
    _reach();
    return copies[uid];
  }

  @override
  Future<String> write(String uid, String data, String? version) async {
    _reach();
    if (copies[uid]?.version != version) throw const CloudChanged();
    put(uid, data);
    return copies[uid]!.version!;
  }

  @override
  Future<void> delete(String uid) async {
    _reach();
    copies.remove(uid);
  }

  @override
  dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
