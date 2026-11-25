import 'receipt.dart';

/// The backend: where receipts are written and read. Each write only moves a receipt on; one further back is the
/// backend's to leave as it is.
abstract interface class ReceiptRemote {
  /// [uid] has seen [room] up to [seq] (their unread is gone); with [tell], the others are told.
  Future<void> seen(String uid, String room, int seq, {required bool tell});

  /// [room] is on [uid]'s phone up to [seq].
  Future<void> delivered(String uid, String room, int seq);

  /// [uid]'s receipt in [room], each time it changes.
  Stream<Receipt> watch(String room, String uid);
}
