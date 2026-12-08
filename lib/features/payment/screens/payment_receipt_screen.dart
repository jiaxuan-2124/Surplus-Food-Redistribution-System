import 'package:flutter/material.dart';
import '../../pickup_qr/services/pickup_reminder_service.dart';
import '../../pickup_qr/widgets/pickup_qr_card.dart';
import '../../role/screens/customer_main_screen.dart';
import '../models/payment_receipt.dart';

/// E-Receipt & Pickup QR screen shown immediately after a successful payment.
/// Automatically schedules a local pickup reminder and offers a 10s test button.
class PaymentReceiptScreen extends StatefulWidget {
  final PaymentReceipt receipt;

  const PaymentReceiptScreen({super.key, required this.receipt});

  @override
  State<PaymentReceiptScreen> createState() => _PaymentReceiptScreenState();
}

class _PaymentReceiptScreenState extends State<PaymentReceiptScreen> {
  static const _green = Color(0xFF1B5E37);
  static const _mintBg = Color(0xFFD5EFDF);
  static const _dark = Color(0xFF111827);

  static const _months = [
    'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
    'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
  ];

  List<DateTime> _reminderTimes = const [];
  bool _testScheduled = false;

  PaymentReceipt get receipt => widget.receipt;

  @override
  void initState() {
    super.initState();
    _scheduleAutomaticReminder();
  }

  Future<void> _scheduleAutomaticReminder() async {
    final scheduled = await PickupReminderService.schedulePickupReminder(
      receipt.reservation,
    );
    if (mounted) {
      setState(() => _reminderTimes = scheduled);
    }
  }

  Future<void> _triggerTestReminder() async {
    setState(() => _testScheduled = true);
    await PickupReminderService.scheduleTestReminder(
      receipt.reservation,
      seconds: 10,
    );
    if (!mounted) return;
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(
        const SnackBar(
          content: Text('Pickup reminder scheduled! Watch your notification bar in 10 seconds.'),
          backgroundColor: _green,
        ),
      );
    Future.delayed(const Duration(seconds: 10), () {
      if (mounted) setState(() => _testScheduled = false);
    });
  }

  String _formatDateTime(DateTime d) {
    final hm =
        '${d.hour.toString().padLeft(2, '0')}:${d.minute.toString().padLeft(2, '0')}';
    return '${d.day} ${_months[d.month - 1]} ${d.year}, $hm';
  }

  Widget _gridItem(String label, String value, {Color? valueColor}) => Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(
            label.toUpperCase(),
            style: TextStyle(
              fontSize: 10,
              fontWeight: FontWeight.w700,
              letterSpacing: 0.7,
              color: Colors.grey.shade500,
            ),
          ),
          const SizedBox(height: 3),
          Text(
            value,
            style: TextStyle(
              fontSize: 13,
              fontWeight: FontWeight.w800,
              color: valueColor ?? _dark,
            ),
          ),
        ],
      );

  Widget _dashedDivider() => LayoutBuilder(
        builder: (context, constraints) {
          final dashCount = (constraints.maxWidth / 10).floor();
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              dashCount,
              (_) => Container(
                width: 5,
                height: 1.2,
                color: Colors.grey.shade300,
              ),
            ),
          );
        },
      );

  void _goToCustomerTab(BuildContext context, int tabIndex) {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(
        builder: (_) => CustomerMainScreen(initialIndex: tabIndex),
      ),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    final r = receipt.reservation;

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _goToCustomerTab(context, 1);
      },
      child: Scaffold(
        backgroundColor: const Color(0xFFF6F8F7),
        appBar: AppBar(
          backgroundColor: const Color(0xFFF6F8F7),
          elevation: 0,
          leading: IconButton(
            icon: const Icon(Icons.arrow_back, color: _dark),
            onPressed: () => _goToCustomerTab(context, 1),
          ),
          title: const Text(
            'Pickup Pass & Receipt',
            style: TextStyle(
              fontWeight: FontWeight.w800,
              fontSize: 18,
              color: _dark,
            ),
          ),
        ),
        body: SafeArea(
          child: ListView(
            padding: const EdgeInsets.fromLTRB(20, 4, 20, 28),
            children: [
              // Confirmation header
              const Center(
                child: Column(
                  children: [
                    CircleAvatar(
                      radius: 26,
                      backgroundColor: _mintBg,
                      child: Icon(
                        Icons.check_circle_rounded,
                        color: _green,
                        size: 34,
                      ),
                    ),
                    SizedBox(height: 10),
                    Text(
                      'Order Confirmed!',
                      style: TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.w800,
                        color: _green,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 18),

              // Main ticket / receipt card
              Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: Colors.grey.shade200),
                  boxShadow: const [
                    BoxShadow(
                      color: Color(0x0D000000),
                      blurRadius: 16,
                      offset: Offset(0, 6),
                    ),
                  ],
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      r.foodName ?? 'Surplus Food Order',
                      style: const TextStyle(
                        fontSize: 20,
                        fontWeight: FontWeight.w800,
                        color: _dark,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 10,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: _mintBg,
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: const Text(
                        'Ready for Pickup',
                        style: TextStyle(
                          fontSize: 11,
                          fontWeight: FontWeight.w800,
                          color: _green,
                        ),
                      ),
                    ),
                    const SizedBox(height: 18),

                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _gridItem('Pickup Window', r.pickupLabel),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _gridItem('Portions', r.portionsLabel),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _gridItem(
                            'Merchant',
                            r.merchantName ?? 'Campus Merchant',
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _gridItem(
                            'Paid At',
                            _formatDateTime(receipt.paidAt),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Expanded(
                          child: _gridItem(
                            'Paid',
                            receipt.amountLabel,
                            valueColor: _green,
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: _gridItem('Method', receipt.paymentMethod),
                        ),
                      ],
                    ),
                    const SizedBox(height: 14),
                    _gridItem('Transaction Ref', receipt.transactionReference),

                    const SizedBox(height: 20),
                    _dashedDivider(),
                    const SizedBox(height: 20),

                    Center(
                      child: PickupQrCard(
                        reservationId: r.reservationId,
                        passCode: r.passCode,
                        qrToken: receipt.qrCodeToken,
                        qrSize: 200,
                      ),
                    ),
                  ],
                ),
              ),
              const SizedBox(height: 16),

              // Pickup reminder info + Test reminder (10 s) button
              Row(
                children: [
                  const Icon(
                    Icons.notifications_active,
                    size: 18,
                    color: Color(0xFFD97706),
                  ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(
                      _reminderTimes.isNotEmpty
                          ? 'We\'ll remind you at ${_reminderTimes.map(_formatDateTime).join(' & ')}'
                          : 'Collect within ${r.pickupLabel}. Pass saved in My Passes.',
                      style: TextStyle(
                        fontSize: 12,
                        color: Colors.grey.shade700,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 44,
                child: OutlinedButton.icon(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _green,
                    side: BorderSide(color: Colors.grey.shade300),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(12),
                    ),
                  ),
                  onPressed: _testScheduled ? null : _triggerTestReminder,
                  icon: const Icon(Icons.notifications_none, size: 18),
                  label: Text(
                    _testScheduled
                        ? 'Reminder coming in 10 s...'
                        : 'Test reminder (10 s)',
                    style: const TextStyle(
                      fontSize: 13,
                      fontWeight: FontWeight.w700,
                    ),
                  ),
                ),
              ),
              const SizedBox(height: 14),

              // Primary & Secondary CTAs
              SizedBox(
                width: double.infinity,
                height: 50,
                child: FilledButton(
                  style: FilledButton.styleFrom(
                    backgroundColor: _green,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _goToCustomerTab(context, 1),
                  child: const Text(
                    'View in My Passes',
                    style: TextStyle(fontSize: 15, fontWeight: FontWeight.w800),
                  ),
                ),
              ),
              const SizedBox(height: 10),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: OutlinedButton(
                  style: OutlinedButton.styleFrom(
                    foregroundColor: _dark,
                    side: BorderSide(color: Colors.grey.shade400),
                    backgroundColor: Colors.white,
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(14),
                    ),
                  ),
                  onPressed: () => _goToCustomerTab(context, 0),
                  child: const Text(
                    'Back to Home',
                    style: TextStyle(fontSize: 14, fontWeight: FontWeight.w700),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
