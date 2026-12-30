import 'package:flutter/material.dart';

import '../core/account.dart';
import '../core/app_state.dart';
import '../core/cloud.dart';
import '../core/i18n.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';
import 'auth.dart';

/// Runs [action] behind a spinner that keeps the page in place, and explains failures.
/// False when it failed or [action] itself says so.
Future<bool> _tell(BuildContext context, Future<bool> Function() action) async {
  final navigator = Navigator.of(context);
  final spinner = DialogRoute<void>(
    context: context,
    barrierDismissible: false,
    builder: (_) => const PopScope(canPop: false, child: Center(child: CircularProgressIndicator())),
  );
  navigator.push(spinner);
  var done = false;
  await guarded(context, () async {
    try {
      done = await action();
    } on AuthFailure catch (e) {
      if (context.mounted) showNote(context, t(e.key));
    } finally {
      navigator.removeRoute(spinner);
    }
  });
  return done;
}

/// The account and this phone hold different data: the user says which one stays.
Future<void> askWhichCopy(BuildContext context) async {
  final app = AppScope.read(context);
  final picked = await choose(
    context,
    title: t('copyAsk'),
    values: {'account': t('copyAccount'), 'phone': t('copyPhone')},
    icons: const {'account': Icons.cloud_done_rounded, 'phone': Icons.phone_android_rounded},
  );
  if (picked == null || !context.mounted) return;
  if (picked == 'account' && blockedByStrict(context)) return;
  await guarded(context, () => app.cloud!.resolve(useAccount: picked == 'account'));
}

class AccountScreen extends StatelessWidget {
  const AccountScreen({super.key});

  Future<bool> _checkVerified(BuildContext context, CloudSync cloud) => _tell(context, () async {
    await cloud.auth.reload();
    if (cloud.account?.verified ?? true) {
      cloud.refreshed();
      return true;
    }
    await cloud.auth.sendVerification();
    if (context.mounted) showNote(context, t('verifySent', {'email': cloud.account!.email}));
    return true;
  });

  Future<void> _password(BuildContext context, CloudSync cloud, String email) async {
    if (!await confirm(context, title: t('changePassword'), body: t('changePasswordBody', {'email': email}), yes: t('sendLink'))) return;
    if (!context.mounted) return;
    await _tell(context, () async {
      await cloud.auth.sendReset(email);
      if (context.mounted) showNote(context, t('resetSent', {'email': email}));
      return true;
    });
  }

  Future<void> _signOut(BuildContext context, CloudSync cloud) async {
    if (!await confirm(context, title: t('signOut'), body: t('signOutBody'), yes: t('signOut'))) return;
    if (!context.mounted) return;
    final navigator = Navigator.of(context);
    var out = await _tell(context, cloud.signOut);
    if (!out && cloud.account != null && context.mounted) {
      if (!await confirm(context, title: t('signOut'), body: t('signOutUnsent'), yes: t('signOut'), danger: true)) return;
      if (!context.mounted) return;
      out = await _tell(context, () => cloud.signOut(anyway: true));
    }
    if (out) navigator.pop();
  }

  Future<void> _delete(BuildContext context, CloudSync cloud, Account account) async {
    if (!await confirm(context, title: t('deleteAccount'), body: t('deleteAccountBody'), yes: t('delete'), danger: true)) return;
    if (!context.mounted) return;
    String? password;
    if (account.hasPassword) {
      password = await showDialog<String>(context: context, builder: (_) => const _PasswordDialog());
      if (password == null || !context.mounted) return;
    }
    final navigator = Navigator.of(context);
    final gone = await _tell(context, () async {
      if (!await cloud.auth.confirmIdentity(password: password)) return false;
      await cloud.deleteAccount();
      return true;
    });
    if (!gone) return;
    if (context.mounted) showNote(context, t('accountDeleted'));
    navigator.pop();
  }

  @override
  Widget build(BuildContext context) {
    final cloud = AppScope.of(context).cloud!;
    final account = cloud.account;
    if (account == null) return const SizedBox.shrink(); // closing after a sign-out
    final pal = context.pal;
    final rows = <Widget>[
      Panel(
        child: Line(
          icon: Icons.account_circle_rounded,
          title: account.email.isEmpty ? t('appleAccount') : account.email,
          subtitle: t(account.verified ? 'verified' : 'notVerified'),
        ),
      ),
      if (!account.verified)
        Panel(
          border: amber.withValues(alpha: 0.6),
          onTap: () => _checkVerified(context, cloud),
          child: Line(
            icon: Icons.mark_email_unread_rounded,
            color: pal.dark ? amber : const Color(0xFF9A6200),
            title: t('verifyTitle'),
            subtitle: t('verifyBody'),
            trailing: const Chevron(),
          ),
        ),
      if (cloud.conflict != null)
        Panel(
          border: amber.withValues(alpha: 0.6),
          onTap: () => askWhichCopy(context),
          child: Line(
            icon: Icons.sync_problem_rounded,
            color: pal.dark ? amber : const Color(0xFF9A6200),
            title: t('copyAsk'),
            subtitle: t('copyWaiting'),
            trailing: const Chevron(),
          ),
        )
      else
        Panel(
          onTap: cloud.sync,
          child: Line(
            icon: cloud.status == CloudStatus.waiting ? Icons.cloud_off_rounded : Icons.cloud_done_rounded,
            color: cloud.status == CloudStatus.waiting ? null : pal.good,
            title: t('cloudTitle'),
            subtitle: t('cloud_${cloud.status.name}'),
          ),
        ),
      if (account.hasPassword)
        Panel(
          onTap: () => _password(context, cloud, account.email),
          child: Line(icon: Icons.lock_reset_rounded, title: t('changePassword'), trailing: const Chevron()),
        ),
      Panel(
        onTap: () => _signOut(context, cloud),
        child: Line(icon: Icons.logout_rounded, title: t('signOut'), trailing: const Chevron()),
      ),
      Panel(
        onTap: () => _delete(context, cloud, account),
        child: Line(icon: Icons.delete_forever_rounded, color: pal.danger, title: t('deleteAccount'), trailing: const Chevron()),
      ),
    ];
    return AppPage(
      title: t('account'),
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 28 + MediaQuery.paddingOf(context).bottom),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => rows[i],
      ),
    );
  }
}

/// The account line of the profile page; nothing while accounts are not set up.
class AccountPanel extends StatelessWidget {
  const AccountPanel({super.key});

  @override
  Widget build(BuildContext context) {
    final cloud = AppScope.of(context).cloud;
    if (cloud == null) return const SizedBox.shrink();
    final account = cloud.account;
    final attention = account != null && (cloud.conflict != null || !account.verified);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: Panel(
        border: attention ? amber.withValues(alpha: 0.6) : null,
        onTap: () => Navigator.push(
          context,
          MaterialPageRoute<void>(builder: (_) => account == null ? const AuthScreen() : const AccountScreen()),
        ),
        child: Line(
          icon: Icons.account_circle_rounded,
          title: t(account == null ? 'signUpOrIn' : 'account'),
          subtitle: account == null ? t('authWhy') : (account.email.isEmpty ? t('appleAccount') : account.email),
          trailing: const Chevron(),
        ),
      ),
    );
  }
}

class _PasswordDialog extends StatefulWidget {
  const _PasswordDialog();

  @override
  State<_PasswordDialog> createState() => _PasswordDialogState();
}

class _PasswordDialogState extends State<_PasswordDialog> {
  final _password = TextEditingController();

  @override
  void dispose() {
    _password.dispose();
    super.dispose();
  }

  void _done() {
    if (_password.text.isNotEmpty) Navigator.pop(context, _password.text);
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(t('passwordAsk'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
    content: TextField(
      controller: _password,
      autofocus: true,
      obscureText: true,
      autofillHints: const [AutofillHints.password],
      onSubmitted: (_) => _done(),
      decoration: InputDecoration(labelText: t('password')),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))),
      TextButton(onPressed: _done, child: Text(t('continue'))),
    ],
  );
}
