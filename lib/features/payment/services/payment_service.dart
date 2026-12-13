import 'package:supabase_flutter/supabase_flutter.dart';
import '../../reservation/models/reservation.dart';
import '../models/payment_receipt.dart';

/// Handles completing a simulated payment through the Supabase `complete_payment` RPC.
/// Credentials (bank passwords, PINs, card numbers, OTPs) are NEVER sent or stored.
class PaymentService {
  final SupabaseClient _db = Supabase.instance.client;

  Future<PaymentReceipt> completePayment({
    required Reservation reservation,
    required String paymentMethod,
  }) async {
    final raw = await _db.rpc(
      'complete_payment',
      params: {
        'p_reservation_id': reservation.reservationId,
        'p_payment_method': paymentMethod,
      },
    );

    final map = Map<String, dynamic>.from(raw as Map);
    return PaymentReceipt(
      reservation: reservation,
      transactionReference:
          (map['transaction_reference'] ?? 'TXN-CONFIRMED').toString(),
      paymentMethod: (map['payment_method'] ?? paymentMethod).toString(),
      amount: (map['amount'] as num?)?.toDouble() ?? reservation.totalPrice,
      paidAt: map['paid_at'] != null
          ? DateTime.parse(map['paid_at'].toString()).toLocal()
          : DateTime.now(),
      qrCodeToken: (map['qr_code_token'] ?? reservation.passCode).toString(),
    );
  }

  Future<void> requestRefund(String reservationId) => _db.rpc(
        'request_refund',
        params: {'p_reservation_id': reservationId},
      );

  static String friendlyError(Object e) {
    final raw = e is PostgrestException ? e.message : e.toString();
    final lower = raw.toLowerCase();

    if (lower.contains('payment time has expired')) {
      return 'Your 10-minute payment window has expired. Please reserve again.';
    }
    if (lower.contains('pickup window has already ended')) {
      return 'The pickup window for this item has already ended.';
    }
    if (lower.contains('no longer be paid')) {
      return 'This reservation can no longer be paid.';
    }
    if (lower.contains('reservation not found')) {
      return 'Reservation not found. It may have been cancelled.';
    }
    if (lower.contains('function') && lower.contains('request_refund')) {
      return 'Refund is not set up in Supabase yet (run 03_payment_and_pickup_qr.sql).';
    }
    if (lower.contains('cannot be refunded')) {
      return 'This order can no longer be refunded.';
    }
    if (lower.contains('function') && lower.contains('complete_payment')) {
      return 'Payment RPC is not set up in Supabase yet (run 03_payment_and_pickup_qr.sql).';
    }
    return 'Payment failed: $raw';
  }
}
