import 'package:flutter/foundation.dart';
import 'package:flutter/widgets.dart';
import 'package:visibility_detector/visibility_detector.dart';

import 'receipt.dart';
import 'receipts.dart';

/// Builds message [seq] of [room] with its receipt (auto). Someone else's ([mine] false) is seen once over half of it
/// is on screen. The user's own is built with where it is for [partner]: their receipt is listened to while over half
/// of it is on screen, and stays as last heard when it goes. [listen] false: only what the app already gave
/// (Receipts.heard, such as a list's row), no listener. Seen is never shown while the user's receipts are off.
class ReceiptBuilder extends StatefulWidget {
  /// See each field.
  const ReceiptBuilder({
    super.key,
    required this.room,
    required this.seq,
    required this.mine,
    this.partner,
    this.listen = true,
    required this.builder,
    this.child,
  });

  /// Which room.
  final String room;

  /// The message's seq; 0 or less: not on the server yet, so no receipt.
  final int seq;

  /// The user's own message.
  final bool mine;

  /// Whose receipt the user's own message shows (a 1:1 chat's partner); null: none is shown.
  final String? partner;

  /// The partner's receipt is listened to while on screen; false: only what Receipts.heard gave.
  final bool listen;

  /// What it builds: [status] is the user's own message's, null for someone else's; [child] is passed through.
  final Widget Function(BuildContext context, ReceiptStatus? status, Widget? child) builder;

  /// A part that doesn't depend on the receipt.
  final Widget? child;

  @override
  State<ReceiptBuilder> createState() => _ReceiptBuilderState();
}

class _ReceiptBuilderState extends State<ReceiptBuilder> {
  /// Seen when over half of it is on screen.
  static const _seenFraction = 0.5;

  /// Keeps the detector apart from another builder of the same message.
  late final _key = UniqueKey();

  bool _visible = false;

  /// The room and partner listened to now; null while not listening.
  (String, String)? _watching;
  ValueListenable<Receipt>? _receipt;
  ReceiptStatus? _status;

  bool get _shows => widget.mine && widget.partner != null && widget.seq > 0;

  @override
  void initState() {
    super.initState();
    Receipts.i.allowedChanges?.addListener(_changed);
    _follow();
  }

  @override
  void didUpdateWidget(ReceiptBuilder old) {
    super.didUpdateWidget(old);
    if (old.room != widget.room || old.partner != widget.partner || old.mine != widget.mine || old.listen != widget.listen) {
      _unwatch();
      _receipt?.removeListener(_changed);
      _follow();
    } else if (old.seq != widget.seq) {
      _status = _statusNow();
    }
    _look();
  }

  @override
  void dispose() {
    Receipts.i.allowedChanges?.removeListener(_changed);
    _receipt?.removeListener(_changed);
    _unwatch();
    super.dispose();
  }

  /// The partner's receipt as last heard, listened to again when it should be.
  void _follow() {
    final partner = widget.partner;
    _receipt = _shows && partner != null ? (Receipts.i.receiptOf(widget.room, partner)..addListener(_changed)) : null;
    _status = _statusNow();
  }

  ReceiptStatus? _statusNow() => _receipt?.value.statusOf(widget.seq, seenShown: Receipts.i.allowed(widget.room));

  void _changed() {
    if (!mounted) return;
    final status = _statusNow();
    if (status == _status) return;
    setState(() => _status = status);
    // Seen can't go back: nothing more to listen for.
    if (status == ReceiptStatus.seen) _unwatch();
  }

  /// On screen: someone else's is seen; the user's own listens, unless it is seen already (it can't go back).
  void _look() {
    if (!_visible) return _unwatch();
    if (!widget.mine && widget.seq > 0) return Receipts.i.saw(widget.room, widget.seq);
    final partner = widget.partner;
    if (!_shows || !widget.listen || partner == null || _status == ReceiptStatus.seen) return _unwatch();
    if (_watching != null) return;
    _watching = (widget.room, partner);
    Receipts.i.watch(widget.room, partner);
  }

  void _unwatch() {
    final watching = _watching;
    if (watching == null) return;
    _watching = null;
    Receipts.i.unwatch(watching.$1, watching.$2);
  }

  void _visibilityChanged(VisibilityInfo info) {
    // The detector may still tell after dispose.
    if (!mounted) return;
    final visible = info.visibleFraction > _seenFraction;
    if (visible == _visible) return;
    _visible = visible;
    _look();
  }

  @override
  Widget build(BuildContext context) {
    final built = widget.builder(context, _status, widget.child);
    return _settled ? built : VisibilityDetector(key: _key, onVisibilityChanged: _visibilityChanged, child: built);
  }

  /// Nothing left to do on screen: someone else's already seen, or the user's own already shown Seen (neither goes back).
  bool get _settled => widget.seq > 0 && (widget.mine ? _status == ReceiptStatus.seen : widget.seq <= Receipts.i.seenUpTo(widget.room));
}
