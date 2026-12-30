import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../core/app_state.dart';
import '../core/billing.dart';
import '../core/blocker.dart';
import '../core/i18n.dart';
import '../core/models.dart';
import '../ui/palette.dart';
import '../ui/widgets.dart';
import 'settings.dart';

Future<void> openPaywall(BuildContext context) =>
    Navigator.push(context, MaterialPageRoute<void>(fullscreenDialog: true, builder: (_) => const PaywallScreen()));

class PaywallScreen extends StatefulWidget {
  const PaywallScreen({super.key});

  @override
  State<PaywallScreen> createState() => _PaywallScreenState();
}

class _PaywallScreenState extends State<PaywallScreen> {
  late final AppState _app = AppScope.read(context);
  late Future<Map<String, ProductDetails>> _products = _app.billing.products();
  bool _closing = false;

  @override
  void initState() {
    super.initState();
    _app.purchaseFailed.addListener(_failed);
  }

  @override
  void dispose() {
    _app.purchaseFailed.removeListener(_failed);
    super.dispose();
  }

  void _failed() => showNote(context, t('purchaseFailed'));

  Future<void> _restore() async {
    await _app.billing.restore();
    if (mounted && !_app.pro) showNote(context, t('nothingToRestore'));
  }

  @override
  Widget build(BuildContext context) {
    if (AppScope.of(context).pro && !_closing) {
      _closing = true;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        // By route: the privacy page may be open on top.
        if (mounted) Navigator.removeRoute(context, ModalRoute.of(context)!);
      });
    }
    return AppPage(
      title: t('proTitle'),
      child: ListView(
        padding: EdgeInsets.fromLTRB(24, 12, 24, 20 + MediaQuery.paddingOf(context).bottom),
        children: [
          Center(child: Image.asset('assets/images/icon.png', width: 88, excludeFromSemantics: true)),
          const SizedBox(height: 20),
          Text(t('proHead'), textAlign: TextAlign.center, style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800, height: 1.25)),
          const SizedBox(height: 22),
          const _WeekOnPhone(),
          const _Compare(),
          const SizedBox(height: 10),
          FutureBuilder(
            future: _products,
            builder: (context, snap) {
              if (snap.connectionState != ConnectionState.done) {
                return const SizedBox(height: 160, child: Center(child: CircularProgressIndicator()));
              }
              final products = snap.data ?? const {};
              return products.isEmpty ? _storeDown() : _plans(products);
            },
          ),
          const SizedBox(height: 12),
          TextButton(
            onPressed: _restore,
            style: TextButton.styleFrom(foregroundColor: context.pal.accent, minimumSize: const Size(0, 48)),
            child: Text(t('restore')),
          ),
          Wrap(
            alignment: WrapAlignment.center,
            children: [
              TextButton(
                onPressed: () => openPrivacy(context),
                style: TextButton.styleFrom(foregroundColor: context.pal.muted, minimumSize: const Size(0, 48)),
                child: Text(t('privacy')),
              ),
              if (isIos)
                TextButton(
                  onPressed: () => openTerms(context),
                  style: TextButton.styleFrom(foregroundColor: context.pal.muted, minimumSize: const Size(0, 48)),
                  child: Text(t('terms')),
                ),
            ],
          ),
        ],
      ),
    );
  }

  Widget _storeDown() => Column(
    children: [
      Text(t('storeDown'), textAlign: TextAlign.center, style: TextStyle(fontSize: 16, height: 1.45, color: context.pal.muted)),
      const SizedBox(height: 14),
      BigButton(t('retry'), onPressed: () => setState(() => _products = _app.billing.products())),
    ],
  );

  Widget _plans(Map<String, ProductDetails> products) => PlanPicker(products, onBuy: _app.billing.buy);
}

/// The plans the store offers; the yearly one is chosen first.
class PlanPicker extends StatefulWidget {
  const PlanPicker(this.products, {super.key, required this.onBuy});

  final Map<String, ProductDetails> products;
  final void Function(ProductDetails) onBuy;

  @override
  State<PlanPicker> createState() => _PlanPickerState();
}

class _PlanPickerState extends State<PlanPicker> {
  String _picked = yearlyId;

  static const _daysInMonth = 365 / 12;

  String _name(String id, int months) => switch (id) {
    monthlyId => t('monthly'),
    yearlyId => t('yearly'),
    _ => t('nMonths', {'n': months}),
  };

  @override
  Widget build(BuildContext context) {
    final products = widget.products;
    final picked = products[_picked] ?? products.values.first;
    return Column(
      children: [
        for (final MapEntry(key: id, value: months) in planMonths.entries)
          if (products[id] case final p?)
            Padding(
              padding: const EdgeInsets.only(bottom: 12),
              child: Semantics(
                selected: p.id == picked.id,
                child: Panel(
                  border: p.id == picked.id ? context.pal.accent : null,
                  onTap: () => setState(() => _picked = id),
                  child: Line(
                    leading: Icon(
                      p.id == picked.id ? Icons.radio_button_checked_rounded : Icons.radio_button_off_rounded,
                      color: p.id == picked.id ? context.pal.accent : context.pal.muted,
                    ),
                    title: _name(id, months),
                    subtitle: months == 1 ? null : t('perMonth', {'price': priceShare(p, months.toDouble())}),
                    trailing: Column(
                      crossAxisAlignment: CrossAxisAlignment.end,
                      children: [
                        Text(p.price, textAlign: TextAlign.end, style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800)),
                        if (savingPercent(p, products[monthlyId]) case final percent?)
                          Text(
                            [if (id == yearlyId) t('bestPlan'), t('saves', {'n': percent})].join('\n'),
                            textAlign: TextAlign.end,
                            style: TextStyle(fontSize: 13, height: 1.35, fontWeight: FontWeight.w600, color: context.pal.good),
                          ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
        const SizedBox(height: 6),
        BigButton(t('subscribe'), onPressed: () => widget.onBuy(picked)),
        const SizedBox(height: 10),
        Text(
          t('aDay', {'price': priceShare(picked, planMonths[picked.id]! * _daysInMonth)}),
          textAlign: TextAlign.center,
          style: const TextStyle(fontSize: 15, fontWeight: FontWeight.w600),
        ),
        const SizedBox(height: 10),
        Text(t('renews'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.45, color: context.pal.muted)),
      ],
    );
  }
}

/// The user's own week on the phone; nothing where the system does not tell (iOS, no permission).
class _WeekOnPhone extends StatefulWidget {
  const _WeekOnPhone();

  @override
  State<_WeekOnPhone> createState() => _WeekOnPhoneState();
}

class _WeekOnPhoneState extends State<_WeekOnPhone> {
  late final _week = isIos ? null : AppScope.read(context).blocker.usage(7);

  static const _hour = 3600000;

  @override
  Widget build(BuildContext context) => FutureBuilder(
    future: _week,
    builder: (context, snap) {
      final ms = snap.data?.days.fold(0, (sum, d) => sum + d.total) ?? 0;
      final daysAYear = ms * 365 ~/ 7 ~/ (24 * _hour);
      if (daysAYear < 1) return const SizedBox.shrink();
      return Padding(
        padding: const EdgeInsets.only(bottom: 18),
        child: Panel(
          border: amber.withValues(alpha: 0.6),
          child: Line(
            icon: Icons.hourglass_bottom_rounded,
            color: context.pal.dark ? amber : const Color(0xFF9A6200),
            title: t('proWeek', {'time': duration(ms)}),
            subtitle: t('proYear', {'n': daysAYear}),
          ),
        ),
      );
    },
  );
}

class _Compare extends StatelessWidget {
  const _Compare();

  @override
  Widget build(BuildContext context) {
    Widget cell(Widget child) => Padding(padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 8), child: Center(child: child));
    Widget free(int n) => Text(n == 0 ? '–' : '$n', style: TextStyle(fontSize: 16, color: context.pal.muted));
    return Table(
      columnWidths: const {0: FlexColumnWidth(), 1: IntrinsicColumnWidth(), 2: IntrinsicColumnWidth()},
      defaultVerticalAlignment: TableCellVerticalAlignment.middle,
      children: [
        TableRow(
          children: [
            const SizedBox.shrink(),
            cell(Text(t('free'), style: TextStyle(fontSize: 13, color: context.pal.muted))),
            cell(const ProBadge()),
          ],
        ),
        for (final (key, n) in const [('pro1', freeBlockedApps), ('pro2', freeLimits), ('pro3', 0), ('pro4', 0)])
          TableRow(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 8),
                child: Text(t(key), style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w500, height: 1.3)),
              ),
              cell(free(n)),
              cell(Icon(Icons.check_circle_rounded, color: context.pal.good, semanticLabel: 'PRO')),
            ],
          ),
      ],
    );
  }
}
