import 'dart:async';
import 'dart:math';

import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:flutter/foundation.dart';

import '../models/game.dart';
import '../models/player.dart';
import '../models/quiz.dart';

class _CodeTaken implements Exception {}

class GameProvider extends ChangeNotifier {
  final FirebaseFirestore _db = FirebaseFirestore.instance;

  Timer? _heartbeat;
  String? _roomCode;

  String? get roomCode => _roomCode;

  // --------------------------------------------------------------- streams

  Stream<Game?> watchGame(String code) => _db
      .collection('games')
      .doc(code)
      .snapshots()
      .map((s) => s.exists ? Game.fromDoc(s) : null);

  Stream<List<Player>> watchPlayers(String code) =>
      _db.collection('games').doc(code).collection('players').snapshots().map((s) {
        final list = s.docs.map(Player.fromDoc).toList()..sort(Player.compare);
        return list;
      });

  Stream<GameQuestion?> watchGameQuestion(String code, int index) => _db
      .collection('games')
      .doc(code)
      .collection('questions')
      .doc('$index')
      .snapshots()
      .map((s) => s.exists ? GameQuestion.fromDoc(index, s) : null);

  Stream<int> watchAnswerCount(String code, int index) => _db
      .collection('games')
      .doc(code)
      .collection('answers')
      .where('questionIndex', isEqualTo: index)
      .snapshots()
      .map((s) => s.docs.length);

  // ---------------------------------------------------------------- host io

  /// Call from the host screen's initState so the heartbeat keeps running
  /// even if the host navigates back into an existing room.
  void attachHost(String code) {
    _roomCode = code;
    _heartbeat?.cancel();
    _heartbeat = Timer.periodic(const Duration(seconds: 10), (_) {
      _db.collection('games').doc(code).update({
        'hostHeartbeat': FieldValue.serverTimestamp(),
      }).catchError((_) {});
    });
    _db.collection('games').doc(code).update({
      'hostHeartbeat': FieldValue.serverTimestamp(),
    }).catchError((_) {});
  }

  void detachHost() {
    _heartbeat?.cancel();
    _heartbeat = null;
    _roomCode = null;
  }

  // ------------------------------------------------------------- creating

  /// Creates a room, mirroring the questions into the game document tree
  /// (without the answer key) so players never read `correctIndex`.
  Future<String> createRoom({
    required Quiz quiz,
    required String hostId,
  }) async {
    final qSnap = await _db
        .collection('quizzes')
        .doc(quiz.id)
        .collection('questions')
        .get();
    final questions = qSnap.docs.map(Question.fromDoc).toList()
      ..sort((a, b) => a.order.compareTo(b.order));

    if (questions.isEmpty) {
      throw StateError('This quiz has no questions.');
    }

    for (var attempt = 0; attempt < 8; attempt++) {
      final code = _randomCode();
      try {
        await _db.runTransaction((tx) async {
          final gameRef = _db.collection('games').doc(code);
          final existing = await tx.get(gameRef);
          if (existing.exists) throw _CodeTaken();

          tx.set(gameRef, {
            'quizId': quiz.id,
            'quizTitle': quiz.title,
            'hostId': hostId,
            'phase': 'lobby',
            'currentIndex': 0,
            'totalQuestions': questions.length,
            'questionStartedAt': null,
            'questionTimeLimitSec': 0,
            'revealCorrectIndex': -1,
            'scoredIndex': -1,
            'hostHeartbeat': FieldValue.serverTimestamp(),
            'createdAt': FieldValue.serverTimestamp(),
          });

          for (var i = 0; i < questions.length; i++) {
            tx.set(gameRef.collection('questions').doc('$i'), {
              'order': i,
              'text': questions[i].text,
              'options': questions[i].options,
              'timeLimitSec': questions[i].timeLimitSec,
            });
          }
        });
        return code;
      } on _CodeTaken {
        continue;
      }
    }
    throw StateError('Could not allocate a room code. Please try again.');
  }

  String _randomCode() {
    // Ambiguous characters (0/O, 1/I/L) removed.
    const chars = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';
    final rnd = Random.secure();
    return List.generate(6, (_) => chars[rnd.nextInt(chars.length)]).join();
  }

  // ------------------------------------------------------- phase machine

  Future<void> startGame(String code) async {
    final gameRef = _db.collection('games').doc(code);
    final limit = await _timeLimitFor(code, 0);
    await gameRef.update({
      'phase': 'question',
      'currentIndex': 0,
      'questionStartedAt': FieldValue.serverTimestamp(),
      'questionTimeLimitSec': limit,
      'revealCorrectIndex': -1,
      'scoredIndex': -1,
    });
  }

  /// Scores the current question (idempotent) and switches to `reveal`.
  Future<void> revealAndScore(String code) async {
  final gameRef = _db.collection('games').doc(code);
  final snap = await gameRef.get();
  if (!snap.exists) return;

  final g = snap.data()!;
  if (g['phase'] != 'question') return;

  final index = (g['currentIndex'] as num).toInt();
  final correctAnswers = await _loadCorrectAnswers(g['quizId'] as String);
  if (index >= correctAnswers.length) return;
  final correctIndex = correctAnswers[index];

  // Fetched OUTSIDE the transaction: Transaction.get() only accepts a
  // single DocumentReference in this cloud_firestore version.
  final answersSnap = await gameRef
      .collection('answers')
      .where('questionIndex', isEqualTo: index)
      .get();
  final playersSnap = await gameRef.collection('players').get();

  await _db.runTransaction((tx) async {
    final gameSnap = await tx.get(gameRef);
    if (!gameSnap.exists) return;

    final data = gameSnap.data()!;
    // Idempotency guards
    if (data['phase'] != 'question') return;
    if ((data['currentIndex'] as num).toInt() != index) return;
    if (((data['scoredIndex'] as num?)?.toInt() ?? -1) >= index) return;

    final startedAt = (data['questionStartedAt'] as Timestamp?)?.toDate();
    final limitMs = ((data['questionTimeLimitSec'] as num).toInt()) * 1000;

    final pointsByPlayer = <String, int>{};
    final timeByPlayer = <String, int>{};

    for (final answerDoc in answersSnap.docs) {
      final a = answerDoc.data();
      final playerId = a['playerId'] as String;
      final selected = (a['selectedIndex'] as num).toInt();
      final answeredAt =
          (a['answeredAt'] as Timestamp?)?.toDate() ?? startedAt;

      var elapsed = (startedAt == null || answeredAt == null)
          ? 0
          : answeredAt.difference(startedAt).inMilliseconds;
      elapsed = elapsed.clamp(0, limitMs);

      final isCorrect = selected == correctIndex;
      final points = isCorrect
          ? (1000 * (1 - elapsed / limitMs)).round().clamp(0, 1000)
          : 0;

      tx.update(answerDoc.reference, {
        'correct': isCorrect,
        'pointsEarned': points,
        'elapsedMs': elapsed,
      });

      pointsByPlayer[playerId] = (pointsByPlayer[playerId] ?? 0) + points;
      if (isCorrect) {
        timeByPlayer[playerId] = (timeByPlayer[playerId] ?? 0) + elapsed;
      }
    }

    for (final playerDoc in playersSnap.docs) {
      final addPoints = pointsByPlayer[playerDoc.id] ?? 0;
      final addTime = timeByPlayer[playerDoc.id] ?? 0;
      if (addPoints == 0 && addTime == 0) continue;

      final p = playerDoc.data();
      tx.update(playerDoc.reference, {
        'score': ((p['score'] as num?)?.toInt() ?? 0) + addPoints,
        'totalAnswerMs': ((p['totalAnswerMs'] as num?)?.toInt() ?? 0) + addTime,
      });
    }

    tx.update(gameRef, {
      'phase': 'reveal',
      'revealCorrectIndex': correctIndex,
      'scoredIndex': index,
    });
  });
}

  /// Skips the current question without scoring it.
  Future<void> skipQuestion(String code) async {
    final gameRef = _db.collection('games').doc(code);
    final snap = await gameRef.get();
    if (!snap.exists) return;
    final data = snap.data()!;
    final index = (data['currentIndex'] as num).toInt();

    await gameRef.update({
      'phase': 'reveal',
      'revealCorrectIndex': -1,
      'scoredIndex': index,
    });
  }

  Future<void> nextQuestion(String code) async {
    final gameRef = _db.collection('games').doc(code);
    final snap = await gameRef.get();
    if (!snap.exists) return;

    final data = snap.data()!;
    final total = (data['totalQuestions'] as num).toInt();
    final next = (data['currentIndex'] as num).toInt() + 1;

    if (next >= total) {
      await finishGame(code);
      return;
    }

    final limit = await _timeLimitFor(code, next);
    await gameRef.update({
      'phase': 'question',
      'currentIndex': next,
      'questionStartedAt': FieldValue.serverTimestamp(),
      'questionTimeLimitSec': limit,
      'revealCorrectIndex': -1,
    });
  }

  /// Ends the game, writes the podium into every player's history and
  /// bumps the global counters.
  Future<void> finishGame(String code) async {
    final gameRef = _db.collection('games').doc(code);
    final snap = await gameRef.get();
    if (!snap.exists) return;

    final data = snap.data()!;
    if (data['phase'] == 'finished') return;

    final playersSnap = await gameRef.collection('players').get();
    final players = playersSnap.docs.map(Player.fromDoc).toList()
      ..sort(Player.compare);

    final batch = _db.batch();
    batch.update(gameRef, {'phase': 'finished'});

    for (var i = 0; i < players.length; i++) {
      final player = players[i];
      final rank = i + 1;
      final userRef = _db.collection('users').doc(player.id);

      batch.set(userRef.collection('history').doc(), {
        'quizTitle': data['quizTitle'],
        'roomCode': code,
        'rank': rank,
        'score': player.score,
        'totalPlayers': players.length,
        'playedAt': FieldValue.serverTimestamp(),
      });

      final stats = <String, dynamic>{'gamesPlayed': FieldValue.increment(1)};
      if (rank == 1) stats['gamesWon'] = FieldValue.increment(1);
      batch.update(userRef, stats);
    }

    await batch.commit();
  }

  Future<void> playAgain(String code) async {
    final gameRef = _db.collection('games').doc(code);
    final players = await gameRef.collection('players').get();
    final answers = await gameRef.collection('answers').get();

    final batch = _db.batch();
    for (final p in players.docs) {
      batch.update(p.reference, {'score': 0, 'totalAnswerMs': 0});
    }
    for (final a in answers.docs) {
      batch.delete(a.reference);
    }
    batch.update(gameRef, {
      'phase': 'lobby',
      'currentIndex': 0,
      'questionStartedAt': null,
      'questionTimeLimitSec': 0,
      'revealCorrectIndex': -1,
      'scoredIndex': -1,
      'hostHeartbeat': FieldValue.serverTimestamp(),
    });
    await batch.commit();
  }

  Future<void> removePlayer(String code, String playerId) async {
    await _db
        .collection('games')
        .doc(code)
        .collection('players')
        .doc(playerId)
        .delete();
  }

  /// Called when the host confirms leaving: ends the game so nobody hangs.
  Future<void> endGameAsHost(String code) async {
    try {
      await finishGame(code);
    } catch (_) {/* best effort */}
    detachHost();
  }

  // -------------------------------------------------------------- helpers

  Future<int> _timeLimitFor(String code, int index) async {
    final snap = await _db
        .collection('games')
        .doc(code)
        .collection('questions')
        .doc('$index')
        .get();
    return (snap.data()?['timeLimitSec'] as num?)?.toInt() ?? 20;
  }

  /// The answer key lives in the quiz and is only readable by the quiz owner
  /// (the host), per the security rules.
  Future<List<int>> _loadCorrectAnswers(String quizId) async {
    final snap = await _db
        .collection('quizzes')
        .doc(quizId)
        .collection('questions')
        .get();

    final byOrder = <int, int>{};
    for (final doc in snap.docs) {
      final d = doc.data();
      byOrder[(d['order'] as num?)?.toInt() ?? 0] =
          (d['correctIndex'] as num?)?.toInt() ?? 0;
    }
    final keys = byOrder.keys.toList()..sort();
    return keys.map((k) => byOrder[k]!).toList();
  }

  @override
  void dispose() {
    _heartbeat?.cancel();
    super.dispose();
  }
}