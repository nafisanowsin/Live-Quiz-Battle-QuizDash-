import 'package:flutter/material.dart';

import '../models/player.dart';

class Podium extends StatelessWidget {
  const Podium({super.key, required this.players});

  /// Players already sorted by [Player.compare].
  final List<Player> players;

  @override
  Widget build(BuildContext context) {
    final top = players.take(3).toList();
    if (top.isEmpty) {
      return const Center(child: Text('No players.'));
    }

    // Visual order: 2nd, 1st, 3rd
    final order = <int>[1, 0, 2].where((i) => i < top.length).toList();

    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.center,
      children: order.map((i) {
        final height = switch (i) {
          0 => 130.0,
          1 => 100.0,
          _ => 80.0,
        };
        final medal = switch (i) {
          0 => '🥇',
          1 => '🥈',
          _ => '🥉',
        };
        return Padding(
          padding: const EdgeInsets.symmetric(horizontal: 8),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(medal, style: const TextStyle(fontSize: 28)),
              const SizedBox(height: 4),
              SizedBox(
                width: 90,
                child: Text(
                  top[i].name,
                  textAlign: TextAlign.center,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                  style: const TextStyle(fontWeight: FontWeight.w600),
                ),
              ),
              Text('${top[i].score}'),
              const SizedBox(height: 6),
              Container(
                width: 90,
                height: height,
                decoration: BoxDecoration(
                  color: Theme.of(context).colorScheme.primaryContainer,
                  borderRadius: const BorderRadius.vertical(
                    top: Radius.circular(10),
                  ),
                ),
                alignment: Alignment.center,
                child: Text(
                  '${i + 1}',
                  style: const TextStyle(
                    fontSize: 26,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ),
            ],
          ),
        );
      }).toList(),
    );
  }
}