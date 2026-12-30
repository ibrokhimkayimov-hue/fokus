import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../ui/palette.dart';
import '../ui/scenes.dart';
import '../ui/widgets.dart';
import 'auth.dart';
import 'backup.dart';
import 'permissions.dart';

class WelcomeScreen extends StatelessWidget {
  const WelcomeScreen({super.key});

  /// A returning user: everything comes back from the account, only the permissions are this phone's.
  static Future<void> _signIn(BuildContext context) async {
    final app = AppScope.read(context);
    final navigator = Navigator.of(context);
    final done = await navigator.push(MaterialPageRoute<bool>(builder: (_) => const AuthScreen(signUp: false)));
    if (done != true) return;
    await navigator.push(MaterialPageRoute<void>(builder: (_) => const PermissionsScreen(first: true)));
    navigator.popUntil((r) => r.isFirst);
    final name = app.data.name.isEmpty ? app.cloud?.account?.name : null;
    await app.update(app.data.copyWith(name: name, onboarded: true));
  }

  @override
  Widget build(BuildContext context) {
    final accounts = AppScope.of(context).cloud != null;
    return Scaffold(
      body: Stack(
        fit: StackFit.expand,
        children: [
          const MountainScene(),
          SafeArea(
            child: LayoutBuilder(
              builder: (context, box) => SingleChildScrollView(
                child: ConstrainedBox(
                  constraints: BoxConstraints(minHeight: box.maxHeight),
                  child: Padding(
                    padding: const EdgeInsets.fromLTRB(28, 8, 28, 16),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Column(
                          children: [
                            const Align(alignment: Alignment.centerRight, child: _LanguageButton()),
                            SizedBox(height: box.maxHeight * 0.05),
                            Image.asset('assets/images/icon.png', width: 104, excludeFromSemantics: true),
                            const SizedBox(height: 22),
                            Image.asset('assets/images/wordmark_dark.png', width: 196, semanticLabel: 'FOKUS'),
                            const SizedBox(height: 16),
                            Text(
                              t('tagline'),
                              textAlign: TextAlign.center,
                              style: const TextStyle(fontSize: 18, height: 1.45, color: Colors.white),
                            ),
                          ],
                        ),
                        Column(
                          children: [
                            const SizedBox(height: 40),
                            BigButton(
                              t('start'),
                              light: true,
                              icon: Icons.arrow_forward_rounded,
                              onPressed: () => Navigator.push(context, MaterialPageRoute(builder: (_) => const OnboardingScreen())),
                            ),
                            const SizedBox(height: 6),
                            TextButton(
                              onPressed: () => accounts ? _signIn(context) : loadBackup(context),
                              style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(0, 48)),
                              child: Text(t(accounts ? 'haveAccount' : 'restoreBackup'), style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600)),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _LanguageButton extends StatelessWidget {
  const _LanguageButton();

  @override
  Widget build(BuildContext context) => TextButton.icon(
    onPressed: () => pickLanguage(context),
    style: TextButton.styleFrom(foregroundColor: Colors.white, minimumSize: const Size(48, 48)),
    icon: const Icon(Icons.language_rounded, size: 20),
    label: Text(languages[language]!, style: const TextStyle(fontWeight: FontWeight.w600)),
  );
}

Future<void> pickLanguage(BuildContext context) async {
  final picked = await choose(context, title: t('lang'), values: languages, selected: language);
  if (picked == null || !context.mounted) return;
  final app = AppScope.read(context);
  await guarded(context, () => app.update(app.data.copyWith(lang: picked)));
}

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final _pages = PageController();
  final _name = TextEditingController();
  int _page = 0;

  static const _art = [
    OnboardingArt(main: Icons.menu_book_rounded, left: Icons.school_rounded, right: Icons.diversity_1_rounded),
    OnboardingArt(main: Icons.lock_clock_rounded, left: Icons.play_disabled_rounded, right: Icons.call_rounded),
    OnboardingArt(main: Icons.insights_rounded, left: Icons.emoji_events_rounded, right: Icons.shield_rounded),
  ];
  static const _last = 3;

  @override
  void dispose() {
    _pages.dispose();
    _name.dispose();
    super.dispose();
  }

  void _go(int page) => _pages.animateToPage(page, duration: const Duration(milliseconds: 320), curve: Curves.easeOutCubic);

  Future<void> _finish() async {
    final app = AppScope.read(context);
    final navigator = Navigator.of(context);
    final typed = _name.text.trim();
    if (app.cloud != null && app.cloud!.account == null) {
      final answer = await navigator.push(MaterialPageRoute<bool>(builder: (_) => const AuthScreen(skippable: true)));
      if (answer == null) return; // the back arrow
    }
    await navigator.push(MaterialPageRoute<void>(builder: (_) => const PermissionsScreen(first: true)));
    // Back to the root first: it turns from the welcome screen into the app.
    navigator.popUntil((r) => r.isFirst);
    await app.update(app.data.copyWith(name: [typed, app.data.name, app.cloud?.account?.name ?? ''].firstWhere((n) => n.isNotEmpty, orElse: () => ''), onboarded: true));
  }

  @override
  Widget build(BuildContext context) {
    AppScope.of(context);
    return AppPage(
      child: Column(
        children: [
          SizedBox(
            height: 56,
            child: Align(
              alignment: Alignment.centerRight,
              child: _page == _last
                  ? null
                  : TextButton(
                      onPressed: () => _go(_last),
                      style: TextButton.styleFrom(foregroundColor: context.pal.muted, minimumSize: const Size(64, 48)),
                      child: Text(t('skip')),
                    ),
            ),
          ),
          Expanded(
            child: PageView(
              controller: _pages,
              onPageChanged: (i) => setState(() => _page = i),
              children: [
                for (var i = 0; i < _art.length; i++) _Slide(art: _art[i], title: t('ob${i + 1}Title'), body: t('ob${i + 1}Body')),
                _nameSlide(),
              ],
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              for (var i = 0; i <= _last; i++)
                AnimatedContainer(
                  duration: const Duration(milliseconds: 220),
                  margin: const EdgeInsets.all(4),
                  width: i == _page ? 24 : 8,
                  height: 8,
                  decoration: BoxDecoration(
                    color: i == _page ? context.pal.accent : context.pal.line,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
            ],
          ),
          Padding(
            padding: EdgeInsets.fromLTRB(24, 20, 24, 20 + MediaQuery.paddingOf(context).bottom),
            child: BigButton(t('continue'), onPressed: () => _page == _last ? _finish() : _go(_page + 1)),
          ),
        ],
      ),
    );
  }

  Widget _nameSlide() => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: Column(
        children: [
          Image.asset('assets/images/icon.png', width: 92, excludeFromSemantics: true),
          const SizedBox(height: 28),
          Text(t('nameTitle'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
          const SizedBox(height: 24),
          TextField(
            controller: _name,
            maxLength: 30,
            textCapitalization: TextCapitalization.words,
            textInputAction: TextInputAction.done,
            autofillHints: const [AutofillHints.givenName],
            onSubmitted: (_) => _finish(),
            decoration: InputDecoration(labelText: t('nameHint'), counterText: ''),
          ),
        ],
      ),
    ),
  );
}

class _Slide extends StatelessWidget {
  const _Slide({required this.art, required this.title, required this.body});
  final Widget art;
  final String title;
  final String body;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.symmetric(horizontal: 28),
      child: Column(
        children: [
          SizedBox(height: 300, child: ExcludeSemantics(child: art)),
          const SizedBox(height: 28),
          Text(title, textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.25)),
          const SizedBox(height: 14),
          Text(body, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.5, color: context.pal.muted)),
        ],
      ),
    ),
  );
}
