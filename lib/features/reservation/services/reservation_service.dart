import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/reservation.dart';

/// Reserve food, list my reservations, and cancel (returns the stock).
class ReservationService {
  final _db = Supabase.instance.client;

  String get _uid => _db.auth.currentUser!.id;

  /// Reserves [qty] portions. The database function lowers the stock
  /// safely, so two customers cannot take the last portion.
  /// Returns the new reservation_id (the QR / payment teammate needs it).
  Future<String> reserve(String listingId, {int qty = 1}) async {
    final id = await _db.rpc(
      'reserve_listing',
      params: {'p_listing_id': listingId, 'p_qty': qty},
    );
    return id.toString();
  }

  /// Gives back the stock of unpaid reservations whose payment time is over.
  /// Safe to call any time: the database only expires what is really late.
  /// Errors are ignored (the 1-minute cron job is the backup).
  Future<void> releaseExpired() async {
    try {
      await _db.rpc('release_expired_reservations');
    } catch (_) {}
  }

  /// Fires whenever one of my reservations is added or changed
  /// (reservations has Realtime enabled), so the passes list stays current.
  Stream<List<Map<String, dynamic>>> watchMyReservationRows() => _db
      .from('reservations')
      .stream(primaryKey: ['reservation_id']).eq('customer_id', _uid);

  /// All reservations of the logged-in customer, newest first.
  Future<List<Reservation>> myReservations() async {
    final rows = await _db
        .from('reservations')
        .select(
            '*, food_listings(food_name, image_url, pick_up_start_time, pick_up_end_time, merchant_id)')
        .eq('customer_id', _uid)
        .order('reserved_at', ascending: false);

    // Merchant business names (looked up separately; if the customer is not
    // allowed to read them, the pass simply shows no merchant name).
    final ids = <String>{};
    for (final r in rows) {
      final l = r['food_listings'];
      if (l is Map && l['merchant_id'] != null) {
        ids.add(l['merchant_id'].toString());
      }
    }
    final names = <String, String>{};
    if (ids.isNotEmpty) {
      try {
        final ms = await _db
            .from('merchants')
            .select('user_id, business_name')
            .inFilter('user_id', ids.toList());
        for (final m in ms) {
          final n = m['business_name']?.toString().trim();
          if (m['user_id'] != null && n != null && n.isNotEmpty) {
            names[m['user_id'].toString()] = n;
          }
        }
      } catch (_) {}
    }

    return rows
        .map((r) => Reservation.fromMap(
              Map<String, dynamic>.from(r),
              merchantNames: names,
            ))
        .toList();
  }

  /// One of my reservations by id (used right after reserving).
  Future<Reservation?> reservationById(String id) async {
    final all = await myReservations();
    for (final r in all) {
      if (r.reservationId == id) return r;
    }
    return null;
  }

  /// Cancels a reservation and returns its portions to the listing.
  Future<void> cancel(String reservationId) => _db.rpc(
        'cancel_reservation',
        params: {'p_reservation_id': reservationId},
      );

  /// Turns a database error into a short message a customer can understand.
  static String friendlyError(Object e) {
    final raw = (e is PostgrestException ? e.message : e.toString());
    final m = raw.toLowerCase();

    if (m.contains('out of stock')) {
      return 'Sorry, this food is no longer available. It may be sold out, or the pickup time has ended.';
    }
    if (m.contains('foreign key') || m.contains('reservations_customer_id_fkey')) {
      return 'Your customer profile is not set up. Please log in with a customer account.';
    }
    if (m.contains('pickup time has passed')) {
      return 'The pickup time for this food has ended.';
    }
    if (m.contains('paid reservations')) {
      return 'Paid reservations cannot be cancelled.';
    }
    if (m.contains('can no longer be cancelled')) {
      return 'This reservation can no longer be cancelled.';
    }
    if (m.contains('reservation not found')) {
      return 'Reservation not found.';
    }
    return 'Something went wrong. Please try again.';
  }
}