import 'package:flutter/material.dart';

import '../core/theme.dart';

enum OptionState { idle, selected, correct, wrong, dimmed }

class OptionTile extends StatelessWidget {
  const OptionTile({
    super.key,
    required this.index,
    required this.text,
    this.state = OptionState.idle,
    this.onTap,
  });

  final int index;
  final String text;
  final OptionState state;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final base = optionColors[index % optionColors.length];
    Color background = base;
    IconData? trailing;

    switch (state) {
      case OptionState.idle:
        break;
      case OptionState.selected:
        background = base.withValues(alpha: 0.75);
        trailing = Icons.check_circle;
      case OptionState.correct:
        background = Colors.green.shade600;
        trailing = Icons.check_circle;
      case OptionState.wrong:
        background = Colors.red.shade600;
        trailing = Icons.cancel;
      case OptionState.dimmed:
        background = base.withValues(alpha: 0.35);
    }

    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 6),
      child: Material(
        color: background,
        borderRadius: BorderRadius.circular(14),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
            child: Row(
              children: [
                CircleAvatar(
                  radius: 14,
                  backgroundColor: Colors.white24,
                  child: Text(
                    String.fromCharCode(65 + index),
                    style: const TextStyle(
                      color: Colors.white,
                      fontWeight: FontWeight.bold,
                      fontSize: 13,
                    ),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Text(
                    text,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 16,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                ),
                if (trailing != null)
                  Icon(trailing, color: Colors.white, size: 20),
              ],
            ),
          ),
        ),
      ),
    );
  }
}