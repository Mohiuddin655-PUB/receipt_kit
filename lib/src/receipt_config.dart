import 'package:flutter/foundation.dart';

import 'receipt_remote.dart';
import 'receipt_store.dart';

/// Something the package couldn't do, for the app to record: [where] is one of ReceiptErrors.
typedef ReceiptErrorReporter = void Function(Object error, StackTrace stack, String where);

/// What the app gives Receipts.init: its backend, the user's own switch, and how long the flow waits.
class ReceiptConfig {
  /// See each field.
  const ReceiptConfig({
    required this.remote,
    required this.allowed,
    this.allowedChanges,
    this.store,
    this.keptRooms = 200,
    this.tellAfter = const Duration(milliseconds: 500),
    this.unwatchGrace = const Duration(seconds: 8),
    this.writeTimeout = const Duration(seconds: 5),
    this.onError,
  });

  /// The backend.
  final ReceiptRemote remote;

  /// The user's read receipts in [room] are on: only then are the others told what the user saw, and the user shown
  /// what the others saw (both ways, as messengers do). Asked at each write and each build.
  final bool Function(String room) allowed;

  /// Tells when [allowed] may give another answer (the app's settings): every builder shows again.
  final Listenable? allowedChanges;

  /// Where what was told delivered is kept across launches; none: a launch tells each room's newest once again.
  final ReceiptStore? store;

  /// At most this many rooms are kept in [store], the newest.
  final int keptRooms;

  /// Seen and delivered are told this long after the first, each room in one write.
  final Duration tellAfter;

  /// No screen shows a partner's message: their listener closes only after this.
  final Duration unwatchGrace;

  /// The longest each write waits; one timed out counts as not written.
  final Duration writeTimeout;

  /// Told of each failure the flow carries on from.
  final ReceiptErrorReporter? onError;
}
