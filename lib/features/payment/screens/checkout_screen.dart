import 'dart:async';
import 'package:flutter/material.dart';
import '../../reservation/models/reservation.dart';
import '../../reservation/services/reservation_service.dart';
import '../services/payment_service.dart';
import 'card_payment_screen.dart';
import 'ewallet_pin_screen.dart';
import 'fpx_bank_screen.dart';
import 'payment_receipt_screen.dart';

enum _MethodType { fpx, ewallet, card }

/// Checkout screen handed off from the Reservation module.
/// Displays Order Summary, 10-minute payment countdown, and simulated payment
/// methods (FPX Online Banking, e-Wallet, Debit/Credit Card — no cash).
class CheckoutScreen extends StatefulWidget {
  final Reservation reservation;

  const CheckoutScreen({super.key, required this.reservation});

  @override
  State<CheckoutScreen> createState() => _CheckoutScreenState();
}

class _CheckoutScreenState extends State<CheckoutScreen> {
  static const _green = Color(0xFF1B5E37);
  static const _dark = Color(0xFF111827);

  final _paymentSvc = PaymentService();
  final _reservationSvc = ReservationService();

  _MethodType _selectedMethod = _MethodType.fpx;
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

  bool get _timeUp => DateTime.now().isAfter(r.paymentDeadline);

  String get _countdown {
    final left = r.paymentDeadline.difference(DateTime.now());
    if (left.isNegative) return '00:00';
    final m = left.inMinutes.toString().padLeft(2, '0');
    final s = (left.inSeconds % 60).toString().padLeft(2, '0');
    return '$m:$s';
  }

  double get _unitPrice => r.quantity > 0 ? r.totalPrice / r.quantity : r.totalPrice;

  Future<void> _proceedToPayment() async {
    if (_busy || _timeUp) return;

    final itemSummary = '${r.foodName ?? 'Surplus Meal'} × ${r.quantity}';
    String? confirmedMethod;

    switch (_selectedMethod) {
      case _MethodType.fpx:
        confirmedMethod = await Navigator.push<String>(
          context,
          MaterialPageRoute(
            builder: (_) => FpxBankScreen(
              amount: r.totalPrice,
              itemSummary: itemSummary,
              deadline: r.paymentDeadline,
            ),
          ),
        );
      case _MethodType.ewallet:
        confirmedMethod = await Navigator.push<String>(
          context,
          MaterialPageRoute(
            builder: (_) => EwalletPinScreen(
              amount: r.totalPrice,
              itemSummary: itemSummary,
              deadline: r.paymentDeadline,
            ),
          ),
        );
      case _MethodType.card:
        confirmedMethod = await Navigator.push<String>(
          context,
          MaterialPageRoute(
            builder: (_) => CardPaymentScreen(
              amount: r.totalPrice,
              itemSummary: itemSummary,
              deadline: r.paymentDeadline,
            ),
          ),
        );
    }

    if (confirmedMethod == null || !mounted) return;

    // Record simulated payment & confirm reservation in Supabase
    setState(() => _busy = true);
    try {
      final receipt = await _paymentSvc.completePayment(
        reservation: r,
        paymentMethod: confirmedMethod,
      );
      if (!mounted) return;
      Navigator.pushReplacement(
        context,
        MaterialPageRoute(
          builder: (_) => PaymentReceiptScreen(receipt: receipt),
        ),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            content: Text(PaymentService.friendlyError(e)),
            backgroundColor: Colors.red.shade700,
          ),
        );
    }
  }

  Future<void> _cancelReservation() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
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
            child: const Text(
              'Cancel reservation',
              style: TextStyle(color: Colors.red),
            ),
          ),
        ],
      ),
    );
    if (ok != true) return;

    setState(() => _busy = true);
    try {
      await _reservationSvc.cancel(r.reservationId);
      if (!mounted) return;
      Navigator.pop(context);
    } catch (e) {
      if (!mounted) return;
      setState(() => _busy = false);
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(
          SnackBar(
            backgroundColor: Colors.red.shade700,
            content: Text(ReservationService.friendlyError(e)),
          ),
        );
    }
  }

  Widget _foodThumb() {
    final url = r.imageUrl;
    return ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Container(
        width: 72,
        height: 72,
        color: const Color(0xFFE5E7EB),
        child: (url != null && url.isNotEmpty)
            ? Image.network(
                url,
                fit: BoxFit.cover,
                errorBuilder: (_, _, _) => const Icon(
                  Icons.fastfood_outlined,
                  color: Colors.black26,
                  size: 30,
                ),
              )
            : const Icon(
                Icons.fastfood_outlined,
                color: Colors.black26,
                size: 30,
              ),
      ),
    );
  }

  Widget _dashedDivider() => LayoutBuilder(
        builder: (context, constraints) {
          final count = (constraints.maxWidth / 10).floor();
          return Row(
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: List.generate(
              count,
              (_) => Container(
                width: 5,
                height: 1,
                color: Colors.grey.shade300,
              ),
            ),
          );
        },
      );

  Widget _methodTile({
    required _MethodType type,
    required IconData icon,
    required String title,
    required String subtitle,
  }) {
    final selected = _selectedMethod == type;
    return InkWell(
      onTap: _busy ? null : () => setState(() => _selectedMethod = type),
      borderRadius: BorderRadius.circular(14),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
        child: Row(
          children: [
            Icon(
              selected ? Icons.radio_button_checked : Icons.radio_button_off,
              color: selected ? _green : Colors.grey.shade500,
              size: 22,
            ),
            const SizedBox(width: 12),
            Container(
              width: 36,
              height: 36,
              decoration: BoxDecoration(
                color: selected
                    ? const Color(0xFFD5EFDF)
                    : const Color(0xFFF3F4F6),
                borderRadius: BorderRadius.circular(10),
              ),
              child: Icon(
                icon,
                size: 19,
                color: selected ? _green : Colors.black54,
              ),
            ),
            const SizedBox(width: 12),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(
                    title,
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w700,
                      color: _dark,
                    ),
                  ),
                  const SizedBox(height: 2),
                  Text(
                    subtitle,
                    style: TextStyle(fontSize: 11, color: Colors.grey.shade600),
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF6F8F7),
      appBar: AppBar(
        backgroundColor: Colors.white,
        elevation: 0.5,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: _dark),
          onPressed: _busy ? null : () => Navigator.pop(context),
        ),
        title: const Text(
          'Checkout',
          style: TextStyle(
            fontWeight: FontWeight.w800,
            fontSize: 18,
            color: _dark,
          ),
        ),
      ),
      body: Stack(
        children: [
          Column(
            children: [
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                  children: [
                    // 10-minute payment deadline countdown banner
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 14,
                        vertical: 11,
                      ),
                      decoration: BoxDecoration(
                        color: _timeUp
                            ? Colors.red.shade50
                            : const Color(0xFFFEF3C7),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Row(
                        children: [
                          Icon(
                            Icons.timer_outlined,
                            size: 20,
                            color: _timeUp
                                ? Colors.red.shade700
                                : const Color(0xFF92400E),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              _timeUp
                                  ? 'Payment time expired. This reservation will be released.'
                                  : 'Complete payment within $_countdown to keep your food.',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w700,
                                color: _timeUp
                                    ? Colors.red.shade700
                                    : const Color(0xFF92400E),
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 18),

                    // ORDER SUMMARY
                    const Text(
                      'ORDER SUMMARY',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              _foodThumb(),
                              const SizedBox(width: 14),
                              Expanded(
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Text(
                                      r.foodName ?? 'Surplus Meal',
                                      maxLines: 2,
                                      overflow: TextOverflow.ellipsis,
                                      style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: _dark,
                                      ),
                                    ),
                                    const SizedBox(height: 6),
                                    Row(
                                      children: [
                                        const Icon(
                                          Icons.schedule,
                                          size: 14,
                                          color: Color(0xFFD97706),
                                        ),
                                        const SizedBox(width: 5),
                                        Expanded(
                                          child: Text(
                                            r.pickupLabel,
                                            style: TextStyle(
                                              fontSize: 12,
                                              color: Colors.grey.shade700,
                                            ),
                                          ),
                                        ),
                                      ],
                                    ),
                                    if (r.merchantName != null) ...[
                                      const SizedBox(height: 4),
                                      Row(
                                        children: [
                                          Icon(
                                            Icons.storefront_outlined,
                                            size: 14,
                                            color: Colors.grey.shade600,
                                          ),
                                          const SizedBox(width: 5),
                                          Expanded(
                                            child: Text(
                                              r.merchantName!,
                                              overflow: TextOverflow.ellipsis,
                                              style: TextStyle(
                                                fontSize: 12,
                                                color: Colors.grey.shade700,
                                              ),
                                            ),
                                          ),
                                        ],
                                      ),
                                    ],
                                  ],
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 16),
                          _dashedDivider(),
                          const SizedBox(height: 14),
                          Row(
                            children: [
                              Expanded(
                                child: Text(
                                  '${r.portionsLabel}  (RM ${_unitPrice.toStringAsFixed(2)} each)',
                                  style: TextStyle(
                                    fontSize: 13,
                                    color: Colors.grey.shade700,
                                  ),
                                ),
                              ),
                              Text(
                                'RM ${r.totalPrice.toStringAsFixed(2)}',
                                style: TextStyle(
                                  fontSize: 13,
                                  fontWeight: FontWeight.w600,
                                  color: Colors.grey.shade800,
                                ),
                              ),
                            ],
                          ),
                          const SizedBox(height: 10),
                          Row(
                            children: [
                              const Text(
                                'Total',
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w800,
                                  color: _dark,
                                ),
                              ),
                              const Spacer(),
                              Text(
                                'RM ${r.totalPrice.toStringAsFixed(2)}',
                                style: const TextStyle(
                                  fontSize: 20,
                                  fontWeight: FontWeight.w900,
                                  color: _green,
                                ),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),

                    // PAYMENT METHOD (No cash option)
                    const Text(
                      'PAYMENT METHOD',
                      style: TextStyle(
                        fontSize: 11,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 0.8,
                        color: Colors.black54,
                      ),
                    ),
                    const SizedBox(height: 8),
                    Container(
                      decoration: BoxDecoration(
                        color: Colors.white,
                        borderRadius: BorderRadius.circular(16),
                        border: Border.all(color: Colors.grey.shade200),
                      ),
                      child: Column(
                        children: [
                          _methodTile(
                            type: _MethodType.fpx,
                            icon: Icons.account_balance_outlined,
                            title: 'FPX Online Banking',
                            subtitle: 'Maybank2u, CIMB Clicks, Public Bank & more',
                          ),
                          Divider(height: 1, color: Colors.grey.shade200),
                          _methodTile(
                            type: _MethodType.ewallet,
                            icon: Icons.account_balance_wallet_outlined,
                            title: 'e-Wallet',
                            subtitle: "Touch 'n Go, GrabPay, MAE, Boost (PIN)",
                          ),
                          Divider(height: 1, color: Colors.grey.shade200),
                          _methodTile(
                            type: _MethodType.card,
                            icon: Icons.credit_card_outlined,
                            title: 'Debit / Credit Card',
                            subtitle: 'Visa & Mastercard with 3-D Secure OTP',
                          ),
                        ],
                      ),
                    ),
                    const SizedBox(height: 14),

                    // Simulation disclaimer
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Icon(
                          Icons.info_outline,
                          size: 16,
                          color: Colors.grey.shade600,
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            'This is a simulated payment for the SecondPlate project. No real money or credentials are charged or stored.',
                            style: TextStyle(
                              fontSize: 12,
                              height: 1.4,
                              color: Colors.grey.shade600,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),

                    // Cancel reservation option
                    Center(
                      child: TextButton(
                        onPressed: _busy ? null : _cancelReservation,
                        child: Text(
                          'Cancel Reservation',
                          style: TextStyle(
                            color: Colors.red.shade700,
                            fontWeight: FontWeight.w700,
                            fontSize: 13,
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),

              // Sticky bottom Pay button
              Container(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 20),
                decoration: BoxDecoration(
                  color: Colors.white,
                  border: Border(top: BorderSide(color: Colors.grey.shade200)),
                ),
                child: SafeArea(
                  top: false,
                  child: SizedBox(
                    width: double.infinity,
                    height: 52,
                    child: FilledButton(
                      style: FilledButton.styleFrom(
                        backgroundColor: _green,
                        disabledBackgroundColor: Colors.grey.shade300,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(14),
                        ),
                      ),
                      onPressed: (_busy || _timeUp) ? null : _proceedToPayment,
                      child: Text(
                        _timeUp
                            ? 'Payment Window Expired'
                            : 'Pay RM ${r.totalPrice.toStringAsFixed(2)}',
                        style: const TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w800,
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),

          if (_busy)
            Container(
              color: Colors.black45,
              alignment: Alignment.center,
              child: Container(
                padding: const EdgeInsets.symmetric(
                  horizontal: 28,
                  vertical: 22,
                ),
                decoration: BoxDecoration(
                  color: Colors.white,
                  borderRadius: BorderRadius.circular(16),
                ),
                child: const Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    CircularProgressIndicator(color: _green),
                    SizedBox(height: 14),
                    Text(
                      'Confirming payment...',
                      style: TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                      ),
                    ),
                  ],
                ),
              ),
            ),
        ],
      ),
    );
  }
}
