/// How far one person has a room, as seqs: on their phone ([delivered]) and looked at ([seen]).
class Receipt {
  /// See each field.
  const Receipt({this.delivered = 0, this.seen = 0});

  /// Up to this seq is on their phone.
  final int delivered;

  /// Up to this seq they have seen.
  final int seen;

  /// Each the further of the two: a receipt never goes back.
  Receipt merge(Receipt other) => Receipt(delivered: other.delivered > delivered ? other.delivered : delivered, seen: other.seen > seen ? other.seen : seen);

  /// Where message [seq] is for them; [seenShown] false: never further than delivered (the user's receipts are off).
  ReceiptStatus statusOf(int seq, {bool seenShown = true}) {
    if (seenShown && seen >= seq) return ReceiptStatus.seen;
    // Seen means it is on their phone too.
    if (delivered >= seq || seen >= seq) return ReceiptStatus.delivered;
    return ReceiptStatus.sent;
  }

  @override
  bool operator ==(Object other) => other is Receipt && other.delivered == delivered && other.seen == seen;

  @override
  int get hashCode => Object.hash(delivered, seen);
}

/// Where one of the user's messages is.
enum ReceiptStatus {
  /// On the server, not yet on the partner's phone.
  sent,

  /// On the partner's phone.
  delivered,

  /// Seen by the partner.
  seen,
}
