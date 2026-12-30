import 'package:flutter/material.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_state.dart';
import '../core/blocker.dart';
import '../core/i18n.dart';
import '../core/stats.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';
import 'account.dart';
import 'badges.dart';
import 'paywall.dart';
import 'settings.dart';

class ProfileScreen extends StatelessWidget {
  const ProfileScreen({super.key});

  Future<void> _rename(BuildContext context) async {
    final app = AppScope.read(context);
    final name = await showDialog<String>(context: context, builder: (_) => _NameDialog(app.data.name));
    if (name == null || !context.mounted) return;
    await guarded(context, () => app.update(app.data.copyWith(name: name.trim())));
  }

  static String _giftText(AppState app) {
    final until = DateTime.fromMillisecondsSinceEpoch(app.cloud!.giftUntil);
    // The panel's gift for good is a hundred years long.
    if (until.year > DateTime.now().year + 50) return t('proGift');
    String two(int n) => '$n'.padLeft(2, '0');
    return t('proGiftUntil', {'date': '${two(until.day)}.${two(until.month)}.${until.year}'});
  }

  static Future<void> _manage(BuildContext context) => guarded(context, () async {
    final url = isIos
        ? Uri.parse('https://apps.apple.com/account/subscriptions')
        : Uri.https('play.google.com', '/store/account/subscriptions', {'package': 'uz.fokus.app'});
    await launchUrl(url, mode: LaunchMode.externalApplication);
  });

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final history = app.data.history;
    final name = app.data.name.isEmpty ? t('friend') : app.data.name;
    return AppPage(
      title: t('tabProfile'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 8, 20, 28),
        children: [
          Panel(
            onTap: () => _rename(context),
            child: Line(
              leading: CircleAvatar(
                radius: 30,
                backgroundColor: indigo,
                child: Text(
                  name.characters.first.toUpperCase(),
                  style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, color: Colors.white),
                ),
              ),
              title: name,
              subtitle: t('editName'),
              trailing: Icon(Icons.edit_outlined, color: context.pal.muted),
            ),
          ),
          const SizedBox(height: 12),
          const AccountPanel(),
          Panel(
            border: amber.withValues(alpha: 0.6),
            onTap: app.gifted ? null : () => app.pro ? _manage(context) : openPaywall(context),
            child: Line(
              icon: Icons.workspace_premium_rounded,
              color: context.pal.dark ? amber : const Color(0xFF9A6200),
              title: t('proTitle'),
              subtitle: app.gifted ? _giftText(app) : t(app.pro ? 'proActive' : 'proTeaser'),
              trailing: app.gifted ? null : const Chevron(),
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Line(
              icon: Icons.local_fire_department_rounded,
              color: context.pal.dark ? amber : const Color(0xFF9A6200),
              title: t('nDays', {'n': currentStreak(history, DateTime.now())}),
              subtitle: t('streak'),
            ),
          ),
          const SizedBox(height: 12),
          Panel(
            child: Line(
              icon: Icons.timelapse_rounded,
              color: context.pal.good,
              title: duration(history.fold(0, (sum, r) => sum + r.ms)),
              subtitle: t('totalFocus'),
            ),
          ),
          const SizedBox(height: 24),
          Panel(
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const BadgesScreen())),
            child: Line(icon: Icons.emoji_events_rounded, title: t('badges'), trailing: const Chevron()),
          ),
          const SizedBox(height: 12),
          Panel(
            onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const SettingsScreen())),
            child: Line(icon: Icons.settings_rounded, title: t('settings'), trailing: const Chevron()),
          ),
        ],
      ),
    );
  }
}

class _NameDialog extends StatefulWidget {
  const _NameDialog(this.name);
  final String name;

  @override
  State<_NameDialog> createState() => _NameDialogState();
}

class _NameDialogState extends State<_NameDialog> {
  late final _controller = TextEditingController(text: widget.name);

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AlertDialog(
    title: Text(t('editName'), style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w700)),
    content: TextField(
      controller: _controller,
      autofocus: true,
      maxLength: 30,
      textCapitalization: TextCapitalization.words,
      onSubmitted: (v) => Navigator.pop(context, v),
      decoration: InputDecoration(labelText: t('nameHint'), counterText: ''),
    ),
    actions: [
      TextButton(onPressed: () => Navigator.pop(context), child: Text(t('cancel'))),
      TextButton(onPressed: () => Navigator.pop(context, _controller.text), child: Text(t('save'))),
    ],
  );
}
