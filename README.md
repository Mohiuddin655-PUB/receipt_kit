# receipt_kit

Delivered and seen, as messengers show them, for any app and any backend.

- Seen: someone else's message is seen once over half of it is on screen with the app in front, in a chat or a list's
  row; not only when a chat opens. Told `tellAfter` later, the furthest of each room in one write, and only further
  than the backend already has (`Receipts.heard`).
- Delivered: `Receipts.i.delivered(room, seq)` when a room reaches the phone; told with seen's timer, left out when
  seen covers it, and only further than before, across launches too with a `ReceiptStore`.
- Both ways, as messengers do: with `allowed(room)` false the others aren't told what the user saw, and the user is
  shown no further than delivered.
- One shared listener for each partner whose message is on screen, closed `unwatchGrace` after the last, and none once
  a message is seen. `listen: false` builds only from what the app already has (`Receipts.heard`, a list's row), with no listener:
  enough when seen already comes that way and delivered isn't shown.

```dart
Receipts.init(ReceiptConfig(remote: myRemote, store: myStore, allowed: (room) => settings.readReceipts, allowedChanges: settings));
Receipts.i.start(uid);    // signed in
Receipts.i.stop();        // logout

Receipts.i.heard(room, seen: row.readSeq, partner: row.partner, theirs: Receipt(seen: row.seenSeq));  // a row came
Receipts.i.delivered(room, row.seq);                                                                    // it is here

ReceiptBuilder(
  room: room,
  seq: message.seq,
  mine: message.mine,
  partner: partner,
  builder: (context, status, child) => Bubble(message, seen: status == ReceiptStatus.seen),
);
```
