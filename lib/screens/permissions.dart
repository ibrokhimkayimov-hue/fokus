import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/blocker.dart';
import '../core/i18n.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';

/// Says what each permission is for before the system asks for it.
class PermissionsScreen extends StatelessWidget {
  const PermissionsScreen({super.key, this.first = false});

  /// Part of the onboarding: shows a button that goes on without the permissions.
  final bool first;

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final p = app.permissions;
    final rows = [
      if (isIos)
        (kind: 'screenTime', icon: Icons.hourglass_bottom_rounded, key: 'permScreenTime', granted: p.screenTime)
      else ...[
        (kind: 'usage', icon: Icons.query_stats_rounded, key: 'permUsage', granted: p.usage),
        (kind: 'overlay', icon: Icons.layers_rounded, key: 'permOverlay', granted: p.overlay),
      ],
      (kind: 'notifications', icon: Icons.notifications_rounded, key: 'permNotify', granted: p.notifications),
      if (!isIos) (kind: 'app', icon: Icons.battery_saver_rounded, key: 'permApp', granted: null),
    ];
    return AppPage(
      title: t('permissions'),
      child: ListView(
        padding: EdgeInsets.fromLTRB(20, 8, 20, 24 + MediaQuery.paddingOf(context).bottom),
        children: [
          Text(t('permTitle'), style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800, height: 1.25)),
          const SizedBox(height: 10),
          Text(t('permBody'), style: TextStyle(fontSize: 16, height: 1.5, color: context.pal.muted)),
          const SizedBox(height: 20),
          for (final r in rows)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Panel(
                child: Column(
                  children: [
                    Line(
                      icon: r.granted == true ? Icons.check_rounded : r.icon,
                      color: r.granted == true ? context.pal.good : null,
                      title: t(r.key),
                      subtitle: t('${r.key}Body'),
                    ),
                    const SizedBox(height: 10),
                    Align(
                      alignment: Alignment.centerRight,
                      child: r.granted == true
                          ? Padding(
                              padding: const EdgeInsets.all(12),
                              child: Text(t('allowed'), style: TextStyle(color: context.pal.good, fontWeight: FontWeight.w600)),
                            )
                          : FilledButton(
                              style: FilledButton.styleFrom(minimumSize: const Size(0, 48)),
                              onPressed: () => guarded(context, () async {
                                await app.blocker.requestPermission(r.kind);
                                await app.sync();
                              }),
                              child: Text(t(r.granted == null ? 'open' : 'allow')),
                            ),
                    ),
                  ],
                ),
              ),
            ),
          if (first) ...[
            const SizedBox(height: 8),
            BigButton(t(p.canBlock ? 'continue' : 'skip'), onPressed: () => Navigator.pop(context)),
          ],
        ],
      ),
    );
  }
}
