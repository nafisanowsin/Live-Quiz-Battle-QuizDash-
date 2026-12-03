import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/history_entry.dart';

class HistoryProvider extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Stream<List<HistoryEntry>> watchHistory(String uid) => _db
      .collection('users')
      .doc(uid)
      .collection('history')
      .orderBy('playedAt', descending: true)
      .limit(50)
      .snapshots()
      .map((s) => s.docs.map(HistoryEntry.fromDoc).toList());
}