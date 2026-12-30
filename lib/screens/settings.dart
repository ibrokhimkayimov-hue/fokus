import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:url_launcher/url_launcher.dart';

import '../core/app_state.dart';
import '../core/i18n.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';
import 'backup.dart';
import 'permissions.dart';
import 'welcome.dart';

/// Apple's standard licence agreement, which App Store apps use unless they bring their own.
final termsUrl = Uri.parse('https://www.apple.com/legal/internet-services/itunes/dev/stdeula/');

void openPrivacy(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PrivacyScreen()));

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  Future<void> _theme(BuildContext context) async {
    final app = AppScope.read(context);
    final picked = await choose(
      context,
      title: t('theme'),
      values: {for (final v in const ['dark', 'light', 'system']) v: t('theme_$v')},
      selected: app.data.theme,
    );
    if (picked != null && context.mounted) await guarded(context, () => app.update(app.data.copyWith(theme: picked)));
  }

  Future<void> _backup(BuildContext context) async {
    final picked = await choose(
      context,
      title: t('backup'),
      values: {'save': t('backupSave'), 'load': t('backupLoad')},
      icons: const {'save': Icons.save_alt_rounded, 'load': Icons.restore_rounded},
    );
    if (picked == null || !context.mounted) return;
    await (picked == 'save' ? saveBackup(context) : loadBackup(context));
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final data = app.data;
    final rows = <Widget>[
      SwitchPanel(
        icon: Icons.lock_rounded,
        title: t('strict'),
        subtitle: t('strictBody'),
        value: data.strict,
        onChanged: (v) {
          if (!v && blockedByStrict(context)) return;
          guarded(context, () => app.update(data.copyWith(strict: v)));
        },
      ),
      SwitchPanel(
        icon: Icons.format_quote_rounded,
        title: t('motivation'),
        subtitle: t('motivationBody'),
        value: data.motivation,
        onChanged: (v) => guarded(context, () => app.update(data.copyWith(motivation: v))),
      ),
      _link(
        Icons.verified_user_rounded,
        'permissions',
        () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PermissionsScreen())),
      ),
      _link(Icons.language_rounded, 'lang', () => pickLanguage(context), value: languages[data.lang]),
      _link(Icons.dark_mode_rounded, 'theme', () => _theme(context), value: t('theme_${data.theme}')),
      _link(Icons.cloud_download_rounded, 'backup', () => _backup(context)),
      _link(Icons.privacy_tip_rounded, 'privacy', () => openPrivacy(context)),
    ];
    return AppPage(
      title: t('settings'),
      child: ListView.separated(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 28 + MediaQuery.paddingOf(context).bottom),
        itemCount: rows.length,
        separatorBuilder: (_, _) => const SizedBox(height: 12),
        itemBuilder: (_, i) => rows[i],
      ),
    );
  }

  Widget _link(IconData icon, String key, VoidCallback onTap, {String? value}) => Panel(
    padding: const EdgeInsets.all(14),
    onTap: onTap,
    child: Line(icon: icon, title: t(key), trailing: Chevron(label: value)),
  );
}

class PrivacyScreen extends StatelessWidget {
  const PrivacyScreen({super.key});

  @override
  Widget build(BuildContext context) => AppPage(
    title: t('privacy'),
    child: FutureBuilder(
      future: rootBundle.loadString('assets/legal/privacy${languageCode == 'uz' ? '' : '_$languageCode'}.txt'),
      builder: (context, snap) => ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 28 + MediaQuery.paddingOf(context).bottom),
        children: [SelectableText(inScript(snap.data ?? ''), style: TextStyle(fontSize: 16, height: 1.55, color: context.pal.text))],
      ),
    ),
  );
}

Future<void> openTerms(BuildContext context) =>
    guarded(context, () async => launchUrl(termsUrl, mode: LaunchMode.externalApplication));
