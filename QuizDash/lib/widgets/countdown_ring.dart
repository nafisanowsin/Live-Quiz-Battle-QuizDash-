import 'dart:async';

import 'package:flutter/material.dart';

import '../core/server_clock.dart';

/// Circular countdown driven by the server clock, never by a local timer.
class CountdownRing extends StatefulWidget {
  const CountdownRing({
    super.key,
    required this.startedAt,
    required this.limitSec,
    this.size = 64,
  });

  final DateTime? startedAt;
  final int limitSec;
  final double size;

  @override
  State<CountdownRing> createState() => _CountdownRingState();
}

class _CountdownRingState extends State<CountdownRing> {
  Timer? _ticker;

  @override
  void initState() {
    super.initState();
    _ticker = Timer.periodic(const Duration(milliseconds: 100), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final totalMs = widget.limitSec * 1000;
    var leftMs = totalMs;
    if (widget.startedAt != null) {
      leftMs = totalMs - ServerClock.elapsedMsSince(widget.startedAt);
    }
    leftMs = leftMs.clamp(0, totalMs);

    final fraction = totalMs == 0 ? 0.0 : leftMs / totalMs;
    final seconds = (leftMs / 1000).ceil();
    final colour = fraction > 0.5
        ? Colors.green
        : fraction > 0.2
            ? Colors.orange
            : Colors.red;

    return SizedBox(
      width: widget.size,
      height: widget.size,
      child: Stack(
        alignment: Alignment.center,
        children: [
          SizedBox(
            width: widget.size,
            height: widget.size,
            child: CircularProgressIndicator(
              value: fraction,
              strokeWidth: 6,
              backgroundColor: Colors.black12,
              valueColor: AlwaysStoppedAnimation<Color>(colour),
            ),
          ),
          Text(
            '$seconds',
            style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
          ),
        ],
      ),
    );
  }
}