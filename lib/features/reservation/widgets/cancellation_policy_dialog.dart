import 'package:flutter/material.dart';
import '../models/reservation.dart';

const _dark = Color(0xFF111827);

/// Shown when the customer taps Reserve.
/// Returns true for "Go to Payment" and false for "Cancel" (or tapping
/// outside). Nothing is reserved until the customer agrees here.
/// For free food ([free] = true) there is no payment: the button reads
/// "Confirm Reservation" and the payment-time rule is not shown.
Future<bool> showCancellationPolicy(BuildContext context,
    {bool free = false}) async {
  Widget point(IconData icon, String text) => Padding(
        padding: const EdgeInsets.only(bottom: 10),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Icon(icon, size: 18, color: Colors.black54),
            const SizedBox(width: 10),
            Expanded(
              child: Text(text, style: const TextStyle(fontSize: 13, height: 1.35)),
            ),
          ],
        ),
      );

  final agreed = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      backgroundColor: Colors.white,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      title: const Text(
        'Cancellation Policy',
        style: TextStyle(fontSize: 18, fontWeight: FontWeight.w800),
      ),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            if (free) ...[
              point(Icons.undo_outlined,
                  'This food is free. You can cancel your reservation any time before pickup so others can take it.'),
              point(Icons.person_off_outlined,
                  'Please collect it in time. Repeated no-show pickups can lead to your account being suspended.'),
              point(Icons.storefront_outlined,
                  'If the merchant moves the pickup to a different time, you will get a notice and your reservation may be cancelled.'),
            ] else ...[
              point(Icons.timer_outlined,
                  'Your food is held for ${Reservation.paymentWindowLabel} while you pay. If you do not pay in time, the reservation is released.'),
              point(Icons.undo_outlined,
                  'You can cancel any time before your payment is completed.'),
              point(Icons.payments_outlined,
                  'After payment, you can request a refund until the pickup time ends or the merchant scans your pass.'),
              point(Icons.storefront_outlined,
                  'If the merchant moves the pickup time, an unpaid reservation is cancelled. A paid one stays, and you can request a refund if the new time does not suit you.'),
              point(Icons.person_off_outlined,
                  'Missed pickups are not refunded.'),
            ],
          ],
        ),
      ),
      actionsPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
      actions: [
        Row(children: [
          Expanded(
            child: OutlinedButton(
              style: OutlinedButton.styleFrom(
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel'),
            ),
          ),
          const SizedBox(width: 10),
          Expanded(
            child: FilledButton(
              style: FilledButton.styleFrom(
                backgroundColor: _dark,
                minimumSize: const Size.fromHeight(46),
                shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10)),
              ),
              onPressed: () => Navigator.pop(ctx, true),
              child: Text(free ? 'Confirm Reservation' : 'Go to Payment'),
            ),
          ),
        ]),
      ],
    ),
  );

  return agreed == true;
}