import 'package:flutter/material.dart';
import 'package:in_app_purchase/in_app_purchase.dart';

import '../core/app_state.dart';
import '../core/billing.dart';
import '../core/blocker.dart';
import '../core/i18n.dart';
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
  String _picked = yearlyId;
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
          for (final key in const ['pro1', 'pro2', 'pro3', 'pro4'])
            Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Icon(Icons.check_circle_rounded, color: context.pal.good),
                  const SizedBox(width: 12),
                  Expanded(child: Text(t(key), style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w500))),
                ],
              ),
            ),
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

  Widget _plans(Map<String, ProductDetails> products) {
    final picked = products[_picked] ?? products.values.first;
    return Column(
      children: [
        for (final id in const [yearlyId, monthlyId])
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
                    title: t(id == yearlyId ? 'yearly' : 'monthly'),
                    trailing: Text(
                      t(id == yearlyId ? 'perYear' : 'perMonth', {'price': p.price}),
                      style: const TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ),
            ),
        const SizedBox(height: 6),
        BigButton(t('subscribe'), onPressed: () => _app.billing.buy(picked)),
        const SizedBox(height: 14),
        Text(t('renews'), textAlign: TextAlign.center, style: TextStyle(fontSize: 13, height: 1.45, color: context.pal.muted)),
      ],
    );
  }
}
