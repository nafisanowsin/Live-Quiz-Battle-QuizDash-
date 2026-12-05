import 'package:cloud_firestore/cloud_firestore.dart';

class AppUser {
  const AppUser({
    required this.uid,
    required this.name,
    required this.email,
    this.gamesPlayed = 0,
    this.gamesWon = 0,
  });

  final String uid;
  final String name;
  final String email;
  final int gamesPlayed;
  final int gamesWon;

  factory AppUser.fromDoc(DocumentSnapshot<Map<String, dynamic>> doc) {
    final d = doc.data() ?? const <String, dynamic>{};
    return AppUser(
      uid: doc.id,
      name: (d['name'] as String?) ?? 'Player',
      email: (d['email'] as String?) ?? '',
      gamesPlayed: (d['gamesPlayed'] as num?)?.toInt() ?? 0,
      gamesWon: (d['gamesWon'] as num?)?.toInt() ?? 0,
    );
  }
}