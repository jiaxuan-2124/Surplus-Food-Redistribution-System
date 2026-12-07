import 'dart:async';
import 'package:flutter/material.dart';
import '../models/reservation.dart';
import '../services/reservation_service.dart';

const _dark = Color(0xFF111827);

/// PAYMENT TEAMMATE: this is the one place where the reservation module hands
/// over to payment. Replace [PaymentPlaceholderScreen] with the real payment
/// page (keep the same [reservation] input).
///
/// What the payment page must do:
///  - The customer has until `reservation.paymentDeadline` (10 min after
///    reserving). After that the database cancels the reservation and returns
///    the stock, so do not take payment after the deadline.
///  - On success set reservations.reservation_status = 'confirmed'.
///    The paid pass then appears in My Passes (QR is added by the QR module).
Future<void> openPayment(BuildContext context, Reservation reservation) {
  return Navigator.of(context).push(
    MaterialPageRoute(
      builder: (_) => PaymentPlaceholderScreen(reservation: reservation),
    ),
  );
}

/// Temporary screen until the real payment page is ready.
class PaymentPlaceholderScreen extends StatefulWidget {
  final Reservation reservation;
  const PaymentPlaceholderScreen({super.key, required this.reservation});

  @override
  State<PaymentPlaceholderScreen> createState() =>
      _PaymentPlaceholderScreenState();
}

class _PaymentPlaceholderScreenState extends State<PaymentPlaceholderScreen> {
  final _svc = ReservationService();
  Timer? _tick;
  bool _busy = false;

  Reservation get r => widget.reservation;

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

  String get _countdown {
    final left = r.paymentDeadline.difference(DateTime.now());
    if (left.isNegative) return '00:00';
    final m = left.inMinutes.toString().padLeft(2, '0');
    final s = (left.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  Future<void> _cancel() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Cancel reservation?'),
        content: Text(
          '${r.portionsLabel} of "${r.foodName ?? 'this food'}" will be '
          'returned so other customers can reserve it.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(ctx, false),
            child: const Text('Keep it'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: const Text('Cancel reservation',
                style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await _svc.cancel(r.reservationId);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text(ReservationService.friendlyError(e)),
        ));
    }
  }

  @override
  Widget build(BuildContext context) {
    final timeUp = DateTime.now().isAfter(r.paymentDeadline);

    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: const Text('Payment'),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: ListView(
        padding: const EdgeInsets.all(20),
        children: [
          Container(
            padding: const EdgeInsets.all(16),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: Colors.grey.shade300),
            ),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(r.foodName ?? 'Your order',
                    style: const TextStyle(
                        fontSize: 17, fontWeight: FontWeight.w800)),
                const SizedBox(height: 4),
                Text('${r.portionsLabel}  ·  ${r.priceLabel}',
                    style: TextStyle(color: Colors.grey.shade700)),
                const SizedBox(height: 4),
                Text('Pickup: ${r.pickupLabel}',
                    style: TextStyle(color: Colors.grey.shade700)),
              ],
            ),
          ),
          const SizedBox(height: 16),
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: const Color(0xFFFEF3C7),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(children: [
              const Icon(Icons.timer_outlined, color: Color(0xFF92400E)),
              const SizedBox(width: 10),
              Expanded(
                child: Text(
                  timeUp
                      ? 'Time is up. This reservation will be released.'
                      : 'Pay within $_countdown to keep your food.',
                  style: const TextStyle(
                      color: Color(0xFF92400E), fontWeight: FontWeight.w600),
                ),
              ),
            ]),
          ),
          const SizedBox(height: 16),
          Text(
            'Payment is not available yet. It is still under development.',
            style: TextStyle(color: Colors.grey.shade700, height: 1.4),
          ),
          const SizedBox(height: 24),
          if (_busy)
            const Center(child: CircularProgressIndicator())
          else ...[
            SizedBox(
              height: 46,
              child: OutlinedButton(
                style: OutlinedButton.styleFrom(
                  side: BorderSide(color: Colors.red.shade300),
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: _cancel,
                child: Text('Cancel Reservation',
                    style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: Colors.red.shade700)),
              ),
            ),
            const SizedBox(height: 10),
            SizedBox(
              height: 46,
              child: ElevatedButton(
                style: ElevatedButton.styleFrom(
                  backgroundColor: _dark,
                  shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(10)),
                ),
                onPressed: () => Navigator.pop(context),
                child: const Text('Back',
                    style: TextStyle(
                        color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ),
          ],
        ],
      ),
    );
  }
}