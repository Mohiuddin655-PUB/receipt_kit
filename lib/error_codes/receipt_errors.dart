/// Where a failure happened, as told to ReceiptConfig.onError.
abstract final class ReceiptErrors {
  /// Telling the backend how far the user has seen a room.
  static const seen = 'receipt seen';

  /// Telling the backend how far a room is on this phone.
  static const delivered = 'receipt delivered';

  /// A partner's receipt listener.
  static const watch = 'receipt watch';
}
