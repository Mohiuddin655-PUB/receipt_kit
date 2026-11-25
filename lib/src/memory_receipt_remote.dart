import 'dart:async';

import 'receipt.dart';
import 'receipt_remote.dart';

/// A backend in memory, for tests and demos: every phone in the process shares it.
class MemoryReceiptRemote implements ReceiptRemote {
  final _receipts = <String, Receipt>{};
  final _changes = StreamController<String>.broadcast();

  /// [uid]'s receipt in [room] now.
  Receipt of(String room, String uid) => _receipts['$room/$uid'] ?? const Receipt();

  void _put(String room, String uid, Receipt receipt) {
    final key = '$room/$uid';
    final merged = of(room, uid).merge(receipt);
    if (merged == _receipts[key]) return;
    _receipts[key] = merged;
    _changes.add(key);
  }

  @override
  Future<void> seen(String uid, String room, int seq, {required bool tell}) async {
    if (tell) _put(room, uid, Receipt(seen: seq));
  }

  @override
  Future<void> delivered(String uid, String room, int seq) async => _put(room, uid, Receipt(delivered: seq));

  @override
  Stream<Receipt> watch(String room, String uid) async* {
    yield of(room, uid);
    yield* _changes.stream.where((key) => key == '$room/$uid').map((_) => of(room, uid));
  }
}
