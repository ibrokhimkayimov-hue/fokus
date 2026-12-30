import 'dart:typed_data';

import 'package:flutter/material.dart';

import '../core/app_state.dart';
import '../core/blocker.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';
import 'paywall.dart';
import 'permissions.dart';

const _limitChoices = [0, 15, 30, 45, 60, 90, 120, 180];

Map<int, String> _limitLabels() => {
  for (final m in _limitChoices) m: m == 0 ? t('noLimit') : t('perDay', {'time': duration(m * 60000)}),
};

class AppsScreen extends StatelessWidget {
  const AppsScreen({super.key});

  @override
  Widget build(BuildContext context) => isIos ? const _IosApps() : const _AndroidApps();
}

/// Popular time sinks that Android files under other categories.
const _recommended = {
  'com.instagram.android',
  'com.zhiliaoapp.musically',
  'com.ss.android.ugc.trill',
  'com.google.android.youtube',
  'org.telegram.messenger',
  'org.telegram.messenger.web',
  'com.facebook.katana',
  'com.twitter.android',
  'com.snapchat.android',
  'com.pinterest',
  'com.reddit.frontpage',
};

class _AndroidApps extends StatefulWidget {
  const _AndroidApps();

  @override
  State<_AndroidApps> createState() => _AndroidAppsState();
}

class _AndroidAppsState extends State<_AndroidApps> {
  late Future<List<InstalledApp>> _apps = AppScope.read(context).blocker.apps();
  bool _all = false;
  String _query = '';

  static bool _isRecommended(InstalledApp a) => _recommended.contains(a.id) || a.category != 'other';

  Future<void> _toggle(InstalledApp a, bool on) async {
    final app = AppScope.read(context);
    final data = app.data;
    if (!on) {
      if (blockedByStrict(context)) return;
      return guarded(context, () => app.update(data.copyWith(blocked: data.blocked.where((id) => id != a.id).toList())));
    }
    if (!app.pro && data.blocked.length >= freeBlockedApps) return openPaywall(context);
    return guarded(context, () => app.update(data.copyWith(blocked: [...data.blocked, a.id])));
  }

  Future<void> _limit(InstalledApp a) async {
    final app = AppScope.read(context);
    final current = app.data.limits[a.id] ?? 0;
    final minutes = await choose(context, title: t('limitFor', {'app': a.name}), values: _limitLabels(), selected: current);
    if (minutes == null || minutes == current || !mounted) return;
    final loosens = current > 0 && (minutes == 0 || minutes > current);
    if (loosens && blockedByStrict(context)) return;
    if (minutes > 0 && current == 0 && !app.pro && app.data.limits.length >= freeLimits) return openPaywall(context);
    final limits = {...app.data.limits};
    minutes == 0 ? limits.remove(a.id) : limits[a.id] = minutes;
    await guarded(context, () async {
      await app.update(app.data.copyWith(limits: limits));
      await app.sync();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    return AppPage(
      title: t('appsTitle'),
      child: FutureBuilder(
        future: _apps,
        builder: (context, snap) {
          if (snap.hasError) {
            return _Message(
              t('failed'),
              action: t('retry'),
              onAction: () => setState(() => _apps = AppScope.read(context).blocker.apps()),
            );
          }
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());
          final list = _visible(snap.data!, app.data);
          return CustomScrollView(
            keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
            slivers: [
              SliverPadding(
                padding: const EdgeInsets.fromLTRB(20, 4, 20, 0),
                sliver: SliverList.list(
                  children: [
                    Segments<bool>(
                      values: {false: t('recommended'), true: t('all')},
                      selected: _all,
                      onSelect: (v) => setState(() => _all = v),
                    ),
                    const SizedBox(height: 14),
                    if (_all)
                      TextField(
                        onChanged: (v) => setState(() => _query = v.trim().toLowerCase()),
                        decoration: InputDecoration(hintText: t('searchApps'), prefixIcon: const Icon(Icons.search_rounded)),
                      )
                    else
                      Text(t('appsHint'), style: TextStyle(fontSize: 14, height: 1.45, color: context.pal.muted)),
                    if (!app.pro) const _FreePlanNote(),
                    if (!app.permissions.canBlock) const _PermissionNote(),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
              if (list.isEmpty)
                SliverFillRemaining(hasScrollBody: false, child: _Message(t('noAppsFound')))
              else
                SliverPadding(
                  padding: const EdgeInsets.fromLTRB(20, 0, 20, 28),
                  sliver: SliverList.separated(
                    itemCount: list.length,
                    separatorBuilder: (_, _) => const SizedBox(height: 10),
                    itemBuilder: (context, i) => _row(app, list[i]),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }

  List<InstalledApp> _visible(List<InstalledApp> all, AppData data) {
    if (_all) return all.where((a) => a.name.toLowerCase().contains(_query)).toList();
    // What is already restricted stays in sight whatever its category.
    return all.where((a) => _isRecommended(a) || data.blocked.contains(a.id) || data.limits.containsKey(a.id)).toList();
  }

  Widget _row(AppState app, InstalledApp a) {
    final minutes = app.data.limits[a.id];
    final blocked = app.data.blocked.contains(a.id);
    // Chosen with PRO and over the free cap since: kept, but not enforced.
    final idle = (blocked && !app.activeBlocked.contains(a.id)) || (minutes != null && !app.activeLimits.containsKey(a.id));
    return Panel(
      key: ValueKey(a.id),
      padding: const EdgeInsets.fromLTRB(14, 10, 10, 10),
      onTap: () => _limit(a),
      child: Line(
        leading: _AppIcon(a.id),
        title: a.name,
        subtitle: app.exhausted.contains(a.id)
            ? t('limitUsed')
            : minutes == null
            ? t('noLimit')
            : t('perDay', {'time': duration(minutes * 60000)}),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (idle) const ProBadge(),
            Semantics(label: a.name, child: Switch(value: blocked, onChanged: (v) => _toggle(a, v))),
          ],
        ),
      ),
    );
  }
}

class _AppIcon extends StatefulWidget {
  const _AppIcon(this.id);
  final String id;

  @override
  State<_AppIcon> createState() => _AppIconState();
}

class _AppIconState extends State<_AppIcon> {
  static final _cache = <String, Future<Uint8List?>>{};

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _cache[widget.id] ??= AppScope.read(context).blocker.icon(widget.id),
    builder: (context, snap) => snap.data == null
        ? const IconTile(Icons.android_rounded)
        : Image.memory(snap.data!, width: 44, height: 44, gaplessPlayback: true, excludeFromSemantics: true),
  );
}

class AppIcon extends StatelessWidget {
  const AppIcon(this.id, {super.key});
  final String id;

  @override
  Widget build(BuildContext context) => _AppIcon(id);
}

class _FreePlanNote extends StatelessWidget {
  const _FreePlanNote();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 14),
    child: Panel(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      onTap: () => openPaywall(context),
      child: Line(title: t('freeApps'), trailing: const ProBadge()),
    ),
  );
}

class _PermissionNote extends StatelessWidget {
  const _PermissionNote();

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(top: 10),
    child: Panel(
      border: amber.withValues(alpha: 0.6),
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
      onTap: () => Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PermissionsScreen())),
      child: Line(title: t('permMissing'), trailing: const Chevron()),
    ),
  );
}

class _Message extends StatelessWidget {
  const _Message(this.text, {this.action, this.onAction});
  final String text;
  final String? action;
  final VoidCallback? onAction;

  @override
  Widget build(BuildContext context) => Center(
    child: Padding(
      padding: const EdgeInsets.all(32),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        children: [
          Text(text, textAlign: TextAlign.center, style: TextStyle(fontSize: 16, color: context.pal.muted)),
          if (action != null) TextButton(onPressed: onAction, child: Text(action!)),
        ],
      ),
    ),
  );
}

/// iOS keeps the list of installed apps to itself, so Apple's own picker does the choosing.
class _IosApps extends StatelessWidget {
  const _IosApps();

  Future<void> _pick(BuildContext context, String kind, String title, {int? max}) async {
    final app = AppScope.read(context);
    // In Apple's picker anything can be unticked, so it stays shut while strict mode holds.
    if (blockedByStrict(context)) return;
    if (!app.permissions.screenTime) {
      await Navigator.push(context, MaterialPageRoute<void>(builder: (_) => const PermissionsScreen()));
      return;
    }
    await guarded(context, () async {
      final n = await app.blocker.pickApps(kind, title: title, done: t('save'), cancel: t('cancel'), max: max);
      await app.sync();
      if (!context.mounted) return;
      if (n == -1) await openPaywall(context);
      if (n == -2 && context.mounted) showNote(context, t('iosTooMany'));
    });
  }

  Future<void> _limit(BuildContext context) async {
    final app = AppScope.read(context);
    final current = app.data.iosLimitMinutes;
    final minutes = await choose(context, title: t('setLimit'), values: _limitLabels(), selected: current);
    if (minutes == null || minutes == current || !context.mounted) return;
    if (current > 0 && (minutes == 0 || minutes > current) && blockedByStrict(context)) return;
    await guarded(context, () async {
      await app.update(app.data.copyWith(iosLimitMinutes: minutes));
      await app.sync();
    });
  }

  @override
  Widget build(BuildContext context) {
    final app = AppScope.of(context);
    final cap = app.pro ? null : freeBlockedApps;
    final minutes = app.data.iosLimitMinutes;
    Widget count(String kind) =>
        Chevron(label: (app.selections[kind] ?? 0) == 0 ? t('choose') : t('chosen', {'n': app.selections[kind]!}));
    return AppPage(
      title: t('appsTitle'),
      child: ListView(
        padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
        children: [
          Panel(
            onTap: () => _pick(context, 'blocked', t('iosBlocked'), max: cap),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Line(icon: Icons.lock_rounded, title: t('iosBlocked'), subtitle: t('iosBlockedBody')),
                const SizedBox(height: 10),
                count('blocked'),
              ],
            ),
          ),
          if (!app.pro) const _FreePlanNote(),
          const SizedBox(height: 14),
          Panel(
            onTap: () => _pick(context, 'limited', t('iosLimited'), max: app.pro ? null : freeLimits),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Line(
                  icon: Icons.hourglass_bottom_rounded,
                  title: t('iosLimited'),
                  subtitle: app.exhausted.isEmpty ? t('iosLimitedBody') : t('limitUsed'),
                ),
                const SizedBox(height: 10),
                count('limited'),
              ],
            ),
          ),
          const SizedBox(height: 10),
          Panel(
            onTap: () => _limit(context),
            child: Line(title: t('setLimit'), trailing: Chevron(label: _limitLabels()[minutes] ?? duration(minutes * 60000))),
          ),
          const SizedBox(height: 14),
          Panel(
            onTap: () => _pick(context, 'allowed', t('iosAllowed')),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Line(icon: Icons.call_rounded, color: context.pal.good, title: t('iosAllowed'), subtitle: t('iosAllowedBody')),
                const SizedBox(height: 10),
                count('allowed'),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
