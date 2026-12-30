import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../core/account.dart';
import '../core/app_state.dart';
import '../core/blocker.dart';
import '../core/i18n.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';
import 'account.dart';
import 'settings.dart';

final _emailShape = RegExp(r'^[^\s@]+@[^\s@]+\.[^\s@]{2,}$');

/// The complaint about [value] as an address, or null.
String? checkEmail(String? value) => _emailShape.hasMatch(value?.trim() ?? '') ? null : t('authEmail');

/// Sign-up and sign-in. Closes with true when an account is in place, with
/// false when the user goes on without one ([skippable] only).
class AuthScreen extends StatefulWidget {
  const AuthScreen({super.key, this.signUp = true, this.skippable = false});

  final bool signUp;
  final bool skippable;

  @override
  State<AuthScreen> createState() => _AuthScreenState();
}

class _AuthScreenState extends State<AuthScreen> {
  final _form = GlobalKey<FormState>();
  final _email = TextEditingController();
  final _password = TextEditingController();
  late bool _signUp = widget.signUp;
  bool _hidden = true;
  bool _busy = false;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    _password.dispose();
    super.dispose();
  }

  Future<void> _run(Future<bool> Function(AuthService auth) signIn) async {
    if (_busy) return;
    final cloud = AppScope.read(context).cloud!;
    FocusScope.of(context).unfocus();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      if (!await signIn(cloud.auth)) return;
      TextInput.finishAutofillContext();
      await cloud.sync();
      if (!mounted) return;
      if (cloud.conflict != null) await askWhichCopy(context);
      if (mounted) Navigator.pop(context, true);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = t(e.key));
    } on Exception catch (e) {
      debugPrint('sign-in: $e');
      if (mounted) setState(() => _error = t('failed'));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  void _submit() {
    if (!_form.currentState!.validate()) return;
    final email = _email.text.trim(), password = _password.text;
    _run((auth) async {
      await (_signUp ? auth.signUp(email, password) : auth.signIn(email, password));
      return true;
    });
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final pal = context.pal;
    return PopScope(
      canPop: !_busy,
      child: AppPage(
        title: t(_signUp ? 'signUp' : 'signIn'),
        child: AbsorbPointer(
          absorbing: _busy,
          child: ListView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            padding: EdgeInsets.fromLTRB(24, 8, 24, 24 + MediaQuery.paddingOf(context).bottom),
            children: [
              Center(child: Image.asset('assets/images/icon.png', width: 76, excludeFromSemantics: true)),
              const SizedBox(height: 16),
              Text(
                t(_signUp ? 'signUpHead' : 'signInHead'),
                textAlign: TextAlign.center,
                style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.25),
              ),
              const SizedBox(height: 8),
              Text(t('authWhy'), textAlign: TextAlign.center, style: TextStyle(fontSize: 15, height: 1.45, color: pal.muted)),
              const SizedBox(height: 22),
              if (isIos) ...[
                _ProviderButton(
                  label: t('withApple'),
                  icon: Icon(Icons.apple, size: 26, color: pal.dark ? Colors.black : Colors.white),
                  background: pal.dark ? Colors.white : Colors.black,
                  foreground: pal.dark ? Colors.black : Colors.white,
                  onPressed: () => _run((auth) => auth.apple()),
                ),
                const SizedBox(height: 12),
              ],
              _ProviderButton(
                label: t('withGoogle'),
                icon: const CustomPaint(size: Size.square(20), painter: _GoogleMark()),
                background: Colors.white,
                foreground: const Color(0xFF1F1F1F),
                onPressed: () => _run((auth) => auth.google()),
              ),
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 20),
                child: Row(
                  children: [
                    Expanded(child: Divider(color: pal.line)),
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 14),
                      child: Text(t('or'), style: TextStyle(color: pal.muted)),
                    ),
                    Expanded(child: Divider(color: pal.line)),
                  ],
                ),
              ),
              _fields(),
              if (_error != null)
                Padding(
                  padding: const EdgeInsets.only(top: 14),
                  child: Semantics(
                    liveRegion: true,
                    child: Text(_error!, style: TextStyle(fontSize: 15, height: 1.4, color: pal.danger)),
                  ),
                ),
              const SizedBox(height: 20),
              _busy
                  ? const SizedBox(height: 56, child: Center(child: CircularProgressIndicator()))
                  : BigButton(t(_signUp ? 'signUp' : 'signIn'), onPressed: _submit),
              const SizedBox(height: 8),
              TextButton(
                onPressed: () => setState(() {
                  _signUp = !_signUp;
                  _error = null;
                }),
                style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                child: Text(t(_signUp ? 'haveAccount' : 'noAccount'), textAlign: TextAlign.center),
              ),
              if (widget.skippable)
                TextButton(
                  onPressed: () => Navigator.pop(context, false),
                  style: TextButton.styleFrom(foregroundColor: pal.muted, minimumSize: const Size(0, 48)),
                  child: Text(t('withoutAccount'), textAlign: TextAlign.center),
                ),
              TextButton(
                onPressed: () => openPrivacy(context),
                style: TextButton.styleFrom(foregroundColor: pal.muted, minimumSize: const Size(0, 48)),
                child: Text(t('privacy')),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _fields() => Form(
    key: _form,
    child: AutofillGroup(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          TextFormField(
            controller: _email,
            keyboardType: TextInputType.emailAddress,
            textInputAction: TextInputAction.next,
            autocorrect: false,
            autofillHints: const [AutofillHints.email],
            validator: checkEmail,
            decoration: InputDecoration(labelText: t('email')),
          ),
          const SizedBox(height: 12),
          TextFormField(
            controller: _password,
            obscureText: _hidden,
            autocorrect: false,
            enableSuggestions: false,
            textInputAction: TextInputAction.done,
            autofillHints: [_signUp ? AutofillHints.newPassword : AutofillHints.password],
            onFieldSubmitted: (_) => _submit(),
            validator: (v) => (v ?? '').length >= (_signUp ? minPassword : 1) ? null : t(_signUp ? 'authWeak' : 'passwordEmpty'),
            decoration: InputDecoration(
              labelText: t('password'),
              helperText: _signUp ? t('passwordRule') : null,
              suffixIcon: IconButton(
                onPressed: () => setState(() => _hidden = !_hidden),
                tooltip: t(_hidden ? 'showPassword' : 'hidePassword'),
                icon: Icon(_hidden ? Icons.visibility_outlined : Icons.visibility_off_outlined),
              ),
            ),
          ),
          if (!_signUp)
            Align(
              alignment: Alignment.centerRight,
              child: TextButton(
                onPressed: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => ResetScreen(email: _email.text.trim()))),
                style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
                child: Text(t('forgot')),
              ),
            ),
        ],
      ),
    ),
  );
}

/// Asks for the address and mails a link for a new password.
class ResetScreen extends StatefulWidget {
  const ResetScreen({super.key, this.email = ''});
  final String email;

  @override
  State<ResetScreen> createState() => _ResetScreenState();
}

class _ResetScreenState extends State<ResetScreen> {
  final _form = GlobalKey<FormState>();
  late final _email = TextEditingController(text: widget.email);
  bool _busy = false;
  String? _sentTo;
  String? _error;

  @override
  void dispose() {
    _email.dispose();
    super.dispose();
  }

  Future<void> _send() async {
    if (_busy || !_form.currentState!.validate()) return;
    final email = _email.text.trim();
    setState(() {
      _busy = true;
      _error = null;
    });
    try {
      await AppScope.read(context).cloud!.auth.sendReset(email);
      if (mounted) setState(() => _sentTo = email);
    } on AuthFailure catch (e) {
      if (mounted) setState(() => _error = t(e.key));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    final sent = _sentTo != null;
    return AppPage(
      title: t('resetTitle'),
      child: ListView(
        padding: EdgeInsets.fromLTRB(24, 24, 24, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Center(
            child: IconTile(
              sent ? Icons.mark_email_read_rounded : Icons.lock_reset_rounded,
              size: 84,
              color: sent ? context.pal.good : null,
            ),
          ),
          const SizedBox(height: 22),
          Semantics(
            liveRegion: true,
            child: Text(
              sent ? t('resetSent', {'email': _sentTo!}) : t('resetBody'),
              textAlign: TextAlign.center,
              style: TextStyle(fontSize: 16, height: 1.5, color: context.pal.muted),
            ),
          ),
          const SizedBox(height: 24),
          Form(
            key: _form,
            child: TextFormField(
              controller: _email,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              autofillHints: const [AutofillHints.email],
              onFieldSubmitted: (_) => _send(),
              validator: checkEmail,
              decoration: InputDecoration(labelText: t('email')),
            ),
          ),
          if (_error != null)
            Padding(
              padding: const EdgeInsets.only(top: 14),
              child: Semantics(liveRegion: true, child: Text(_error!, style: TextStyle(fontSize: 15, color: context.pal.danger))),
            ),
          const SizedBox(height: 20),
          BigButton(t(sent ? 'sendAgain' : 'sendLink'), onPressed: _busy ? null : _send),
          if (sent) ...[
            const SizedBox(height: 8),
            TextButton(
              onPressed: () => Navigator.pop(context),
              style: TextButton.styleFrom(minimumSize: const Size(0, 48)),
              child: Text(t('backToSignIn')),
            ),
          ],
        ],
      ),
    );
  }
}

class _ProviderButton extends StatelessWidget {
  const _ProviderButton({
    required this.label,
    required this.icon,
    required this.background,
    required this.foreground,
    required this.onPressed,
  });

  final String label;
  final Widget icon;
  final Color background;
  final Color foreground;
  final VoidCallback onPressed;

  @override
  Widget build(BuildContext context) => FilledButton(
    onPressed: onPressed,
    style: FilledButton.styleFrom(
      minimumSize: const Size.fromHeight(54),
      padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 12),
      backgroundColor: background,
      foregroundColor: foreground,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(27),
        side: BorderSide(color: context.pal.line),
      ),
      textStyle: const TextStyle(fontFamily: 'Inter', fontSize: 16, fontWeight: FontWeight.w600),
    ),
    child: Row(
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        ExcludeSemantics(child: icon),
        const SizedBox(width: 12),
        Flexible(child: Text(label, textAlign: TextAlign.center)),
      ],
    ),
  );
}

/// Google's four-colour G, as its sign-in button rules ask for.
class _GoogleMark extends CustomPainter {
  const _GoogleMark();

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width, stroke = w * 0.2;
    final ring = Rect.fromCircle(center: Offset(w / 2, w / 2), radius: (w - stroke) / 2);
    void arc(double from, double to, int color) => canvas.drawArc(
      ring,
      from * math.pi / 180,
      (to - from) * math.pi / 180,
      false,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = stroke
        ..color = Color(color),
    );
    arc(0, 48, 0xFF4285F4);
    arc(48, 152, 0xFF34A853);
    arc(152, 208, 0xFFFBBC05);
    arc(208, 318, 0xFFEA4335);
    canvas.drawRect(Rect.fromLTRB(w / 2, w / 2 - stroke / 2, w, w / 2 + stroke / 2), Paint()..color = const Color(0xFF4285F4));
  }

  @override
  bool shouldRepaint(_GoogleMark old) => false;
}
