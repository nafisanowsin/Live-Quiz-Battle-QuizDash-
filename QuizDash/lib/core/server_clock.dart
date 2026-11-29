import 'dart:async';

import 'package:cloud_firestore/cloud_firestore.dart';

class ServerClock {
  ServerClock._();

  static Duration _offset = Duration.zero;
  static Timer? _timer;
  static bool _synced = false;

  static bool get isSynced => _synced;

  /// Best-effort "now" on the Firestore server.
  static DateTime get now => DateTime.now().add(_offset);

  static Future<void> start() async {
    await sync();
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(minutes: 2), (_) => sync());
  }

  static Future<void> sync() async {
    try {
      final ref = FirebaseFirestore.instance.collection('clock').doc();
      final t0 = DateTime.now();
      await ref.set({'ts': FieldValue.serverTimestamp()});
      final snap = await ref.get();
      final t1 = DateTime.now();
      unawaited(ref.delete());

      final data = snap.data();
      if (data == null || data['ts'] is! Timestamp) return;

      final serverAtWrite = (data['ts'] as Timestamp).toDate();
      final rtt = t1.difference(t0);
      final serverAtRead = serverAtWrite.add(Duration(microseconds: rtt.inMicroseconds ~/ 2));
      _offset = serverAtRead.difference(t1);
      _synced = true;
    } catch (_) {
      // Keep the previous offset; never crash the app over clock sync.
    }
  }

  static int elapsedMsSince(DateTime? start) =>
      start == null ? 0 : now.difference(start).inMilliseconds;
}