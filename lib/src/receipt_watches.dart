import 'dart:async';

import 'package:flutter/foundation.dart';

import '../error_codes/receipt_errors.dart';
import 'receipt.dart';
import 'receipt_config.dart';

/// One partner's receipt in one room: what was heard, and the listener while a screen asks for it.
class _Watch {
  final value = ValueNotifier<Receipt>(const Receipt());
  int listeners = 0;
  StreamSubscription<Receipt>? updates;
  Timer? grace;

  /// Stops listening; what was heard stays.
  void close() {
    grace?.cancel();
    grace = null;
    unawaited(updates?.cancel());
    updates = null;
  }
}

/// The partners' receipts: one shared listener for each partner on screen, closed [ReceiptConfig.unwatchGrace] after
/// the last; what was heard stays, so a message back on screen shows at once.
class ReceiptWatches {
  /// For [Receipts] only.
  ReceiptWatches(this._config);

  final ReceiptConfig _config;
  final _watched = <String, _Watch>{};

  _Watch _of(String room, String uid) => _watched.putIfAbsent('$room/$uid', _Watch.new);

  /// [uid]'s receipt in [room] as last heard; nothing is listened to.
  ValueListenable<Receipt> valueOf(String room, String uid) => _of(room, uid).value;

  /// What the app already has from the backend (a list's row): no listener needed for it.
  void heard(String room, String uid, Receipt receipt) => _merge(_of(room, uid), receipt);

  /// Listens to [uid]'s receipt in [room] until [unwatch].
  ValueListenable<Receipt> watch(String room, String uid) {
    final watch = _of(room, uid);
    watch.grace?.cancel();
    watch.grace = null;
    watch.listeners++;
    watch.updates ??= _config.remote
        .watch(room, uid)
        .listen(
          (receipt) => _merge(watch, receipt),
          onError: (Object error, StackTrace stack) {
            _config.onError?.call(error, stack, ReceiptErrors.watch);
            // The next watch listens again.
            watch.close();
          },
        );
    return watch.value;
  }

  /// One screen less asks for [uid]'s receipt in [room].
  void unwatch(String room, String uid) {
    final watch = _watched['$room/$uid'];
    if (watch == null || watch.listeners == 0) return;
    if (--watch.listeners > 0) return;
    watch.grace = Timer(_config.unwatchGrace, watch.close);
  }

  /// Only a real change rebuilds.
  void _merge(_Watch watch, Receipt receipt) {
    final merged = watch.value.value.merge(receipt);
    if (merged != watch.value.value) watch.value.value = merged;
  }

  /// Signed out: every listener closed, nothing heard kept.
  void clear() {
    for (final watch in _watched.values) {
      // Not disposed: a screen still built may still let go of it.
      watch.close();
    }
    _watched.clear();
  }
}
