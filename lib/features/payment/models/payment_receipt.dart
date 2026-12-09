import '../../reservation/models/reservation.dart';

/// Confirmed payment receipt + pickup QR token returned after simulated checkout.
class PaymentReceipt {
  final Reservation reservation;
  final String transactionReference;
  final String paymentMethod;
  final double amount;
  final DateTime paidAt;
  final String qrCodeToken;

  const PaymentReceipt({
    required this.reservation,
    required this.transactionReference,
    required this.paymentMethod,
    required this.amount,
    required this.paidAt,
    required this.qrCodeToken,
  });

  String get amountLabel =>
      amount == 0 ? 'FREE' : 'RM ${amount.toStringAsFixed(2)}';
}
