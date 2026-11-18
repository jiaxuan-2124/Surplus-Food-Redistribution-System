import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/food_listing.dart';

class ListingService {
  final _db = Supabase.instance.client;
  static const _t = 'food_listings';

  String get _uid => _db.auth.currentUser!.id;

  // ---------- CUSTOMER ----------
  Stream<List<FoodListing>> watchActiveListings() => _db
      .from(_t)
      .stream(primaryKey: ['listing_id'])
      .map((rows) => rows
      .where((r) =>
  r['listing_status'] == 'active' ||
      r['listing_status'] == 'low_stock')
      .map(FoodListing.fromMap)
      .where((l) => !l.isExpired)
      .toList());

  Future<void> reserve(String listingId, {int qty = 1}) => _db.rpc(
      'reserve_listing',
      params: {'p_listing_id': listingId, 'p_qty': qty});

  // ---------- MERCHANT ----------
  /// Listings go live immediately (the DB trigger sets 'active' / 'low_stock').
  /// Only approved merchants can insert (enforced by RLS).
  Future<void> createListing(FoodListing l) =>
      _db.from(_t).insert(l.toInsertMap());

  Future<void> updateListing(String id, FoodListing l) =>
      _db.from(_t).update(l.toUpdateMap()).eq('listing_id', id);

  Stream<List<FoodListing>> watchMyListings() => _db
      .from(_t)
      .stream(primaryKey: ['listing_id'])
      .eq('merchant_id', _uid)
      .map((rows) => rows
      .where((r) => r['listing_status'] != 'deleted')
      .map(FoodListing.fromMap)
      .toList());

  Future<void> updateStock(String id, int qty) =>
      _db.from(_t).update({'quantity_available': qty}).eq('listing_id', id);

  Future<void> deleteListing(String id) => // soft delete
  _db.from(_t).update({'listing_status': 'deleted'}).eq('listing_id', id);

  // ---------- ADMIN (moderation = delete only) ----------
  Stream<List<FoodListing>> watchAllListings() => _db
      .from(_t)
      .stream(primaryKey: ['listing_id'])
      .map((rows) => rows
      .where((r) => r['listing_status'] != 'deleted')
      .map(FoodListing.fromMap)
      .toList());

  Future<void> adminDelete(String id) => deleteListing(id);
}