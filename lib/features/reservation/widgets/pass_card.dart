import 'package:flutter/material.dart';
import '../../pickup_qr/services/pickup_reminder_service.dart';
import '../../pickup_qr/widgets/pickup_qr_card.dart';
import '../models/reservation.dart';

const _green = Color(0xFF1B5E37);
const _dark = Color(0xFF111827);

/// (background, text colour, icon) for each status.
(Color, Color, IconData) _statusStyle(String s) => switch (s) {
      'completed' => (Colors.green.shade50, _green, Icons.check_circle_outline),
      'confirmed' => (Colors.green.shade50, _green, Icons.verified_outlined),
      'cancelled' =>
        (Colors.red.shade50, Colors.red.shade700, Icons.cancel_outlined),
      'expired' => (Colors.grey.shade200, Colors.grey.shade700, Icons.history),
      'missed' => (Colors.grey.shade200, Colors.grey.shade700, Icons.history),
      _ => (
          Colors.orange.shade50,
          Colors.orange.shade800,
          Icons.hourglass_top_rounded
        ), // pending
    };

/// One collection pass in the list. Tap it (or its link) to open the details
/// popup:  "View Pass" for an active pass, "View Receipt" for history.
class PassCard extends StatelessWidget {
  final Reservation reservation;
  final bool busy;
  final VoidCallback? onView;

  const PassCard({
    super.key,
    required this.reservation,
    this.busy = false,
    this.onView,
  });

  @override
  Widget build(BuildContext context) {
    final r = reservation;
    final (_, fg, icon) = _statusStyle(r.displayStatus);
    final isActive = r.isActive;

    final subtitle = [
      if (r.merchantName != null) r.merchantName!,
      r.portionsLabel,
    ].join(' · ');

    return GestureDetector(
      behavior: HitTestBehavior.opaque,
      onTap: busy ? null : onView,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(14),
        decoration: BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: Colors.grey.shade400),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            // Code + status
            Row(children: [
              Text(r.passCode,
                  style: TextStyle(fontSize: 13, color: Colors.grey.shade600)),
              const SizedBox(width: 8),
              Icon(icon, size: 15, color: fg),
              const SizedBox(width: 3),
              Text(r.statusLabel,
                  style: TextStyle(
                      fontSize: 13, fontWeight: FontWeight.w600, color: fg)),
            ]),
            const SizedBox(height: 6),

            // Food name + price + link
            Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Expanded(
                  child: Text(
                    r.foodName ?? 'Listing no longer available',
                    maxLines: 2,
                    overflow: TextOverflow.ellipsis,
                    style: const TextStyle(
                        fontSize: 16, fontWeight: FontWeight.w800, height: 1.2),
                  ),
                ),
                const SizedBox(width: 8),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.end,
                  children: [
                    Text(r.priceLabel,
                        style: const TextStyle(
                            fontSize: 16, fontWeight: FontWeight.w800)),
                    const SizedBox(height: 4),
                    if (busy)
                      const SizedBox(
                        width: 16,
                        height: 16,
                        child: CircularProgressIndicator(
                            strokeWidth: 2, color: _green),
                      )
                    else
                      Text(
                        isActive ? 'View Pass' : 'View Receipt',
                        style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: _green),
                      ),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 6),
            Text(subtitle,
                style: TextStyle(fontSize: 11, color: Colors.grey.shade700)),

            if (r.notice != null) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.info_outline,
                    size: 14, color: Color(0xFFD97706)),
                const SizedBox(width: 4),
                const Text('You have a notice',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: Color(0xFFB45309))),
              ]),
            ],

            if (isActive) ...[
              const SizedBox(height: 8),
              Row(children: [
                const Icon(Icons.schedule, size: 14, color: Color(0xFFD97706)),
                const SizedBox(width: 4),
                Expanded(
                  child: Text(
                    'Pickup window: ${r.pickupLabel}',
                    style:
                        TextStyle(fontSize: 12, color: Colors.grey.shade700),
                  ),
                ),
              ]),
            ],
          ],
        ),
      ),
    );
  }
}

/// Details popup for a pass. Closed with the X button (there is no Done button).
///  - Confirmed pass : paid. Shows the QR and a Refund button.
///  - History pass   : details only
/// A notice (pickup time changed, expired, ...) is shown under the details.
/// A FREE active pass also has a "Cancel Reservation" button; [onCancel] is
/// called after the popup closes (it asks for confirmation).
/// A PAID active pass has a "Request Refund" button; [onRefund] is called
/// after the popup closes (it asks for confirmation).
Future<void> showPassDetails(
  BuildContext context,
  Reservation r, {
  VoidCallback? onCancel,
  VoidCallback? onRefund,
}) {
  var (bg, fg, icon) = _statusStyle(r.displayStatus);

  final pillText = switch (r.displayStatus) {
    'pending' => 'Awaiting Payment',
    'confirmed' => 'Ready for In-Store Pickup',
    'completed' => 'Collected & Verified',
    _ => r.statusLabel,
  };
  if (r.displayStatus == 'confirmed') {
    bg = const Color(0xFFFEF3C7);
    fg = const Color(0xFF92400E);
    icon = Icons.schedule;
  }

  Widget row(String label, String value) => Padding(
        padding: const EdgeInsets.symmetric(vertical: 6),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(label,
                style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
            const SizedBox(width: 12),
            Expanded(
              child: Text(
                value,
                textAlign: TextAlign.end,
                style: const TextStyle(
                    fontSize: 12, fontWeight: FontWeight.w700),
              ),
            ),
          ],
        ),
      );

  return showDialog<void>(
    context: context,
    builder: (ctx) => Dialog(
      backgroundColor: Colors.white,
      insetPadding: const EdgeInsets.symmetric(horizontal: 20, vertical: 24),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
      child: Padding(
        padding: const EdgeInsets.fromLTRB(20, 14, 20, 20),
        child: SingleChildScrollView(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              // Status pill in the middle, X button on the right
              Row(children: [
                const SizedBox(width: 32),
                Expanded(
                  child: Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                          horizontal: 12, vertical: 5),
                      decoration: BoxDecoration(
                        color: bg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Row(mainAxisSize: MainAxisSize.min, children: [
                        Icon(icon, size: 14, color: fg),
                        const SizedBox(width: 4),
                        Flexible(
                          child: Text(pillText,
                              style: TextStyle(
                                  fontSize: 12,
                                  fontWeight: FontWeight.bold,
                                  color: fg)),
                        ),
                      ]),
                    ),
                  ),
                ),
                InkWell(
                  onTap: () => Navigator.pop(ctx),
                  customBorder: const CircleBorder(),
                  child: Container(
                    width: 32,
                    height: 32,
                    decoration: const BoxDecoration(
                      color: Color(0xFFF3F4F6),
                      shape: BoxShape.circle,
                    ),
                    child: const Icon(Icons.close,
                        size: 18, color: Colors.black54),
                  ),
                ),
              ]),
              const SizedBox(height: 12),
              Text(
                r.foodName ?? 'Listing no longer available',
                textAlign: TextAlign.center,
                style: const TextStyle(
                    fontSize: 17, fontWeight: FontWeight.w800),
              ),
              const SizedBox(height: 2),
              Text('${r.portionsLabel} reserved',
                  style: TextStyle(fontSize: 12, color: Colors.grey.shade600)),
              const SizedBox(height: 14),

              // Scannable QR pass for confirmed active passes, or pass code pill for history
              if (r.displayStatus == 'confirmed')
                PickupQrCard(
                  reservationId: r.reservationId,
                  passCode: r.passCode,
                  qrSize: 175,
                )
              else
                Container(
                  padding:
                      const EdgeInsets.symmetric(horizontal: 18, vertical: 8),
                  decoration: BoxDecoration(
                    color: _dark,
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: Text(
                    r.passCode,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        letterSpacing: 1.2),
                  ),
                ),
              const SizedBox(height: 14),

              // Details
              Container(
                width: double.infinity,
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
                decoration: BoxDecoration(
                  color: const Color(0xFFF3F4F6),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Column(children: [
                  if (r.merchantName != null) row('Merchant', r.merchantName!),
                  row('Pickup window', r.pickupLabel),
                  row('Total', r.priceLabel),
                  row('Payment Status', r.paymentLabel),
                  row('Reserved on', r.reservedLabel),
                ]),
              ),

              // Notice from the system
              if (r.notice != null) ...[
                const SizedBox(height: 12),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: const Color(0xFFFEF3C7),
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(Icons.info_outline,
                          size: 16, color: Color(0xFF92400E)),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          r.notice!,
                          style: const TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color: Color(0xFF92400E)),
                        ),
                      ),
                    ],
                  ),
                ),
              ],

              if (r.displayStatus == 'confirmed') ...[
                const SizedBox(height: 14),
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: _green,
                      side: BorderSide(color: Colors.grey.shade300),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      PickupReminderService.scheduleTestReminder(r, seconds: 10);
                      ScaffoldMessenger.of(context)
                        ..clearSnackBars()
                        ..showSnackBar(
                          const SnackBar(
                            backgroundColor: _green,
                            content: Text(
                              'Pickup reminder scheduled! Watch your notification bar in 10 seconds.',
                            ),
                          ),
                        );
                    },
                    icon: const Icon(Icons.notifications_active_outlined, size: 17),
                    label: const Text(
                      'Test reminder (10 s)',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],

              if (r.canRefund && onRefund != null) ...[
                const SizedBox(height: 10),
                SizedBox(
                  width: double.infinity,
                  height: 42,
                  child: OutlinedButton.icon(
                    style: OutlinedButton.styleFrom(
                      foregroundColor: Colors.red.shade700,
                      side: BorderSide(color: Colors.red.shade300),
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10),
                      ),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      onRefund();
                    },
                    icon: const Icon(Icons.currency_exchange, size: 17),
                    label: const Text(
                      'Request Refund',
                      style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700),
                    ),
                  ),
                ),
              ],

              if (r.canCancelPass) ...[
                const SizedBox(height: 16),
                SizedBox(
                  width: double.infinity,
                  height: 46,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: BorderSide(color: Colors.red.shade300),
                      shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(10)),
                    ),
                    onPressed: () {
                      Navigator.pop(ctx);
                      onCancel?.call();
                    },
                    child: Text(
                      'Cancel Reservation',
                      style: TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.bold,
                          color: Colors.red.shade700),
                    ),
                  ),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}