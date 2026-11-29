import 'package:flutter/material.dart';

import '../models/player.dart';

class LeaderboardList extends StatelessWidget {
  const LeaderboardList({
    super.key,
    required this.players,
    this.highlightPlayerId,
  });

  final List<Player> players;
  final String? highlightPlayerId;

  @override
  Widget build(BuildContext context) {
    if (players.isEmpty) {
      return const Padding(
        padding: EdgeInsets.all(16),
        child: Text('No players yet.'),
      );
    }
    return ListView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      itemCount: players.length,
      itemBuilder: (context, i) {
        final p = players[i];
        final isMe = p.id == highlightPlayerId;
        return ListTile(
          dense: true,
          tileColor: isMe ? Theme.of(context).colorScheme.primaryContainer : null,
          leading: CircleAvatar(
            radius: 16,
            child: Text('${i + 1}', style: const TextStyle(fontSize: 13)),
          ),
          title: Text(p.name),
          trailing: Text(
            '${p.score}',
            style: const TextStyle(fontWeight: FontWeight.bold),
          ),
        );
      },
    );
  }
}