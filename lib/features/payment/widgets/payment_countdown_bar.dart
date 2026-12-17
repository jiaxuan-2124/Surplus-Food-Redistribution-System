import 'dart:async';
import 'package:flutter/material.dart';

class PaymentCountdownBar extends StatefulWidget {
  final DateTime deadline;

  const PaymentCountdownBar({super.key, required this.deadline});

  /// Use as `AppBar(bottom: PaymentCountdownBar.forAppBar(deadline))`.
  static PreferredSizeWidget forAppBar(DateTime deadline) => PreferredSize(
        preferredSize: const Size.fromHeight(38),
        child: PaymentCountdownBar(deadline: deadline),
      );

  @override
  State<PaymentCountdownBar> createState() => _PaymentCountdownBarState();
}

class _PaymentCountdownBarState extends State<PaymentCountdownBar> {
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 1), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final left = widget.deadline.difference(DateTime.now());
    final secs = left.isNegative ? 0 : left.inSeconds;
    final over = secs <= 0;
    final urgent = secs <= 10;
    final bg = urgent ? Colors.red.shade50 : const Color(0xFFFEF3C7);
    final fg = urgent ? Colors.red.shade700 : const Color(0xFF92400E);
    final m = (secs ~/ 60).toString().padLeft(2, '0');
    final s = (secs % 60).toString().padLeft(2, '0');

    return Container(
      width: double.infinity,
      height: 38,
      padding: const EdgeInsets.symmetric(horizontal: 16),
      color: bg,
      child: Row(
        children: [
          Icon(Icons.timer_outlined, size: 18, color: fg),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              over ? 'Time is up. Please reserve again.' : 'Time left to pay',
              style: TextStyle(
                  fontSize: 12, fontWeight: FontWeight.w700, color: fg),
            ),
          ),
          if (!over)
            Text('$m:$s',
                style: TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w800, color: fg)),
        ],
      ),
    );
  }
}