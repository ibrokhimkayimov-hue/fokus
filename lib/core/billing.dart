import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:in_app_purchase/in_app_purchase.dart';
import 'package:in_app_purchase_android/in_app_purchase_android.dart';

import 'blocker.dart';

const monthlyId = 'fokus_pro_monthly';
const yearlyId = 'fokus_pro_yearly';
const _ids = {monthlyId, yearlyId};

/// FOKUS PRO through Google Play Billing and StoreKit.
///
/// shortcut: the store on the phone is the only check, there is no server
/// validation; add one together with the Click / Payme build, which needs it anyway.
class Billing {
  Billing(this._blocker, {required this.onChanged, required this.onError});

  final Blocker _blocker;

  /// Called with the new state after the store answered.
  final void Function(bool pro) onChanged;
  final VoidCallback onError;

  /// A store that is missing or signed out may never answer at all.
  static const _patience = Duration(seconds: 15);

  InAppPurchase get _store => InAppPurchase.instance;
  StreamSubscription<List<PurchaseDetails>>? _updates;

  bool get started => _updates != null;

  Future<void> start() async {
    _updates = _store.purchaseStream.listen(_onPurchases, onError: (_) => onError());
    await refresh();
  }

  void dispose() => _updates?.cancel();

  /// Asks the store what is active. Without an answer the last known state stays.
  Future<void> refresh() async {
    try {
      if (isIos) {
        onChanged(await _blocker.hasStoreKitSubscription(_ids));
        return;
      }
      if (!await _store.isAvailable().timeout(_patience)) return;
      final android = _store.getPlatformAddition<InAppPurchaseAndroidPlatformAddition>();
      final past = await android.queryPastPurchases().timeout(_patience);
      if (past.error != null) return;
      final active = past.pastPurchases.where((p) => _ids.contains(p.productID) && p.status != PurchaseStatus.pending);
      // Google refunds a purchase that is not acknowledged within three days.
      for (final p in active.where((p) => p.pendingCompletePurchase)) {
        await _store.completePurchase(p);
      }
      onChanged(active.isNotEmpty);
    } on Exception catch (e) {
      debugPrint('billing refresh failed: $e');
    }
  }

  /// The two plans with the store's own localized prices; empty when the store has none.
  Future<Map<String, ProductDetails>> products() async {
    try {
      if (!await _store.isAvailable().timeout(_patience)) return const {};
      final found = await _store.queryProductDetails(_ids).timeout(_patience);
      final out = <String, ProductDetails>{};
      // Google Play lists a subscription once per offer, the base plan included: keep the first.
      for (final p in found.productDetails) {
        out.putIfAbsent(p.id, () => p);
      }
      return out;
    } on Exception catch (e) {
      debugPrint('billing products failed: $e');
      return const {};
    }
  }

  Future<void> buy(ProductDetails product) async {
    try {
      await _store.buyNonConsumable(purchaseParam: PurchaseParam(productDetails: product));
    } on Exception catch (e) {
      debugPrint('purchase failed to open: $e');
      onError();
    }
  }

  Future<void> restore() async {
    try {
      await _store.restorePurchases().timeout(_patience);
    } on Exception catch (e) {
      debugPrint('restore failed: $e');
      onError();
    }
    await refresh();
  }

  Future<void> _onPurchases(List<PurchaseDetails> purchases) async {
    for (final p in purchases) {
      if (p.status == PurchaseStatus.error) onError();
      if (p.pendingCompletePurchase) await _store.completePurchase(p);
    }
    if (purchases.any((p) => p.status == PurchaseStatus.purchased || p.status == PurchaseStatus.restored)) await refresh();
  }
}
