/// Where the app keeps, on the phone, how far each room was told delivered, so a launch doesn't tell it again.
abstract interface class ReceiptStore {
  /// [uid]'s rooms as last kept; empty when none are.
  Map<String, int> delivered(String uid);

  /// [rooms] kept for [uid], in place of what was.
  void keepDelivered(String uid, Map<String, int> rooms);
}
