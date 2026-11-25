import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';

import '../error_codes/receipt_errors.dart';
import 'receipt.dart';
import 'receipt_config.dart';
import 'receipt_watches.dart';

/// Delivered and seen for the signed-in user: what they saw and what reached their phone, each told only further
/// than before, and the partners' receipts while on screen. Started once with [init]; [ReceiptBuilder] does the rest.
class Receipts {
  Receipts._(this._config) : _watches = ReceiptWatches(_config) {
    // Seen while the app was away is told once the user is back in front of it.
    _lifecycle = AppLifecycleListener(onResume: _schedule);
  }

  static Receipts? _instance;

  /// The one started by [init].
  static Receipts get i => _instance ?? (throw StateError('Receipts.init has not been called'));

  /// Starts the package with the app's [config]; once.
  static void init(ReceiptConfig config) {
    if (_instance != null) throw StateError('Receipts.init was called twice');
    _instance = Receipts._(config);
  }

  final ReceiptConfig _config;
  final ReceiptWatches _watches;
  // Kept for the app's life, as the package is.
  // ignore: unused_field
  late final AppLifecycleListener _lifecycle;
  String _uid = '';

  /// How far the user has seen each room, as the backend has it or was told.
  final _seen = <String, int>{};

  /// How far each room is on this phone, as the backend was told (kept in [ReceiptConfig.store] across launches).
  final _delivered = <String, int>{};

  /// Seen and delivered, still to tell: the furthest of each room.
  final _toSee = <String, int>{};
  final _toDeliver = <String, int>{};
  Timer? _tell;

  /// Who is signed in; empty while nobody is.
  String get uid => _uid;

  /// The user's read receipts in [room] are on.
  bool allowed(String room) => _config.allowed(room);

  /// Tells when [allowed] may have changed.
  Listenable? get allowedChanges => _config.allowedChanges;

  /// [uid] is signed in (a login, or a launch still signed in); another uid kept is signed out first.
  void start(String uid) {
    if (uid.isEmpty || uid == _uid) return;
    if (_uid.isNotEmpty) stop();
    _uid = uid;
    // What earlier launches told: not told again.
    _delivered.addAll(_config.store?.delivered(uid) ?? const {});
  }

  /// Signed out: nothing more is told, nothing kept. What still waits is dropped (the next login sees it again).
  void stop() {
    _tell?.cancel();
    _tell = null;
    _toSee.clear();
    _toDeliver.clear();
    _seen.clear();
    _delivered.clear();
    _watches.clear();
    _uid = '';
  }

  /// What the backend already has (a list's row), so nothing is told twice: the user has seen [room] up to [seen],
  /// and [partner]'s receipt there is [theirs].
  void heard(String room, {int seen = 0, String? partner, Receipt? theirs}) {
    _raise(_seen, room, seen);
    _raise(_delivered, room, seen);
    if (partner != null && theirs != null) _watches.heard(room, partner, theirs);
  }

  /// [room] is on this phone up to [seq]: told a moment later, unless seen covers it by then.
  void delivered(String room, int seq) {
    if (_uid.isEmpty || seq <= (_delivered[room] ?? 0) || seq <= (_toDeliver[room] ?? 0)) return;
    _toDeliver[room] = seq;
    _schedule();
  }

  /// Message [seq] of someone else's in [room] is on screen: told a moment later, with the rest of the room's seen by
  /// then, and only while the app is in front.
  void saw(String room, int seq) {
    if (_uid.isEmpty || seq <= (_seen[room] ?? 0) || seq <= (_toSee[room] ?? 0)) return;
    _toSee[room] = seq;
    _schedule();
  }

  void _schedule() {
    if (_toSee.isNotEmpty || _toDeliver.isNotEmpty) _tell ??= Timer(_config.tellAfter, _tellAll);
  }

  static bool get _inFront => WidgetsBinding.instance.lifecycleState == AppLifecycleState.resumed;

  /// One write per room: seen when the app is in front (it covers delivered when the others are told), else delivered.
  void _tellAll() {
    _tell = null;
    final uid = _uid;
    // Away: seen waits for the app to be in front again (onResume); delivered goes now.
    final seen = _inFront ? {..._toSee} : const <String, int>{};
    for (final room in seen.keys) {
      _toSee.remove(room);
    }
    final delivered = {..._toDeliver};
    _toDeliver.clear();
    for (final MapEntry(key: room, value: seq) in seen.entries) {
      final before = _seen[room] ?? 0;
      if (!_raise(_seen, room, seq)) continue;
      final tell = allowed(room);
      if (tell) _raise(_delivered, room, seq);
      _write(
        ReceiptErrors.seen,
        () => _config.remote.seen(uid, room, seq, tell: tell),
        failed: () {
          // Not told: a later look tells it again.
          if (_uid == uid && _seen[room] == seq) _seen[room] = before;
        },
      );
    }
    var changed = false;
    for (final MapEntry(key: room, value: seq) in delivered.entries) {
      final before = _delivered[room] ?? 0;
      if (!_raise(_delivered, room, seq)) continue;
      changed = true;
      _write(
        ReceiptErrors.delivered,
        () => _config.remote.delivered(uid, room, seq),
        failed: () {
          if (_uid == uid && _delivered[room] == seq) _delivered[room] = before;
        },
      );
    }
    if (changed || seen.isNotEmpty) _keep(uid);
  }

  /// What was told, for the next launch: the newest [ReceiptConfig.keptRooms] rooms only.
  void _keep(String uid) {
    final store = _config.store;
    if (store == null) return;
    final rooms = _delivered.entries.toList();
    final kept = rooms.length > _config.keptRooms ? rooms.sublist(rooms.length - _config.keptRooms) : rooms;
    store.keepDelivered(uid, Map.fromEntries(kept));
  }

  /// [partner]'s receipt in [room] as last heard, without listening.
  ValueListenable<Receipt> receiptOf(String room, String partner) => _watches.valueOf(room, partner);

  /// Listens to [partner]'s receipt in [room] until [unwatch] (ReceiptBuilder does both).
  ValueListenable<Receipt> watch(String room, String partner) => _watches.watch(room, partner);

  /// One screen less shows [partner]'s receipt in [room].
  void unwatch(String room, String partner) => _watches.unwatch(room, partner);

  /// [map]'s [room] moved on to [seq]; false when it was there already.
  static bool _raise(Map<String, int> map, String room, int seq) {
    if (seq <= (map[room] ?? 0)) return false;
    // Last in the map: the newest kept when it is cut.
    map
      ..remove(room)
      ..[room] = seq;
    return true;
  }

  void _write(String where, Future<void> Function() write, {VoidCallback? failed}) => unawaited(
    write().timeout(_config.writeTimeout).catchError((Object error, StackTrace stack) {
      failed?.call();
      _config.onError?.call(error, stack, where);
    }),
  );
}
