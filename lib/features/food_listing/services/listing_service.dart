import 'dart:typed_data';
import 'package:supabase_flutter/supabase_flutter.dart';
import '../models/food_listing.dart';

class ListingService {
  final _db = Supabase.instance.client;
  static const _t = 'food_listings';
  static const _bucket = 'food-images';

  /// Max photo size (matches the bucket's 5 MB limit).
  static const maxImageBytes = 5 * 1024 * 1024;

  String get _uid => _db.auth.currentUser!.id;

  // ---------- CUSTOMER ----------
  Stream<List<FoodListing>> watchActiveListings() => _db
      .from(_t)
      .stream(primaryKey: ['listing_id'])
      .map((rows) => rows
      .where((r) =>
  r['listing_status'] == 'active' ||
      r['listing_status'] == 'low_stock' ||
      // shown faded as "Sold out" (e.g. last portion reserved, not paid yet)
      r['listing_status'] == 'sold_out')
      .map(FoodListing.fromMap)
      .where((l) => !l.isExpired)
      .toList());

  Future<void> reserve(String listingId, {int qty = 1}) => _db.rpc(
      'reserve_listing',
      params: {'p_listing_id': listingId, 'p_qty': qty});

  // ---------- IMAGES (Supabase Storage) ----------
  /// Uploads one photo to `food-images/<merchant uid>/<timestamp>.<ext>`
  /// and returns its public URL.
  Future<String> uploadImage(Uint8List bytes, String fileName) async {
    final ext = _extOf(fileName);
    final path = '$_uid/${DateTime.now().millisecondsSinceEpoch}.$ext';
    await _db.storage.from(_bucket).uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: _mimeOf(ext)),
    );
    return _db.storage.from(_bucket).getPublicUrl(path);
  }

  /// Deletes a photo given its public URL. Never throws (cleanup only).
  Future<void> deleteImage(String? url) async {
    if (url == null || url.isEmpty) return;
    final marker = '/$_bucket/';
    final i = url.indexOf(marker);
    if (i < 0) return;
    final path =
    Uri.decodeComponent(url.substring(i + marker.length).split('?').first);
    try {
      await _db.storage.from(_bucket).remove([path]);
    } catch (_) {}
  }

  String _extOf(String name) {
    final dot = name.lastIndexOf('.');
    final e = dot < 0 ? 'jpg' : name.substring(dot + 1).toLowerCase();
    return const ['jpg', 'jpeg', 'png', 'webp'].contains(e) ? e : 'jpg';
  }

  String _mimeOf(String ext) => switch (ext) {
    'png' => 'image/png',
    'webp' => 'image/webp',
    _ => 'image/jpeg',
  };

  // ---------- MERCHANT ----------
  /// Listings go live immediately (the DB trigger sets 'active' / 'low_stock').
  /// Only approved merchants can insert (enforced by RLS).
  Future<void> createListing(FoodListing l) {
    _checkQty(l.quantityAvailable);
    return _db.from(_t).insert(l.toInsertMap());
  }

  Future<void> updateListing(String id, FoodListing l) {
    _checkQty(l.quantityAvailable);
    return _db.from(_t).update(l.toUpdateMap()).eq('listing_id', id);
  }

  /// Portions must be within the allowed range when posting/editing.
  void _checkQty(int q) {
    if (q < FoodListing.minPortions || q > FoodListing.maxPortions) {
      throw ArgumentError(FoodListing.portionLimitMessage);
    }
  }

  Stream<List<FoodListing>> watchMyListings() => _db
      .from(_t)
      .stream(primaryKey: ['listing_id'])
      .eq('merchant_id', _uid)
      .map((rows) => rows
      .where((r) => r['listing_status'] != 'deleted')
      .map(FoodListing.fromMap)
      .toList());

  /// Live total revenue recovered by this merchant: the sum of every
  /// reservation's total_price (price x quantity, saved by reserve_listing),
  /// excluding cancelled ones. RLS only lets a merchant see reservations
  /// for their own listings, so no extra filter is needed.
  Stream<double> watchMyRevenue() => _db
      .from('reservations')
      .stream(primaryKey: ['reservation_id'])
      .map((rows) => rows
      .where((r) =>
          r['reservation_status'] == 'confirmed' ||
          r['reservation_status'] == 'completed' ||
          r['reservation_status'] == 'missed')
      .fold<double>(
      0, (sum, r) => sum + ((r['total_price'] as num?)?.toDouble() ?? 0)));

  Future<void> updateStock(String id, int qty) {
    // 0 is allowed here: it means sold out
    if (qty < 0 || qty > FoodListing.maxPortions) {
      throw ArgumentError(FoodListing.portionLimitMessage);
    }
    return _db.from(_t).update({'quantity_available': qty}).eq('listing_id', id);
  }

  /// Soft delete. Also removes the photo so it stops using storage space.
  /// Looks up the image itself, so existing callers don't need to change.
  Future<void> deleteListing(String id) async {
    String? url;
    try {
      final row = await _db
          .from(_t)
          .select('image_url')
          .eq('listing_id', id)
          .maybeSingle();
      url = row?['image_url'] as String?;
    } catch (_) {}

    await _db
        .from(_t)
        .update({'listing_status': 'deleted', 'image_url': null})
        .eq('listing_id', id);
    await deleteImage(url);
  }

  // ---------- ADMIN ----------
  Stream<List<FoodListing>> watchAllListings() => _db
      .from(_t)
      .stream(primaryKey: ['listing_id'])
      .map((rows) => rows
      .where((r) => r['listing_status'] != 'deleted')
      .map(FoodListing.fromMap)
      .toList());

  Future<void> adminDelete(String id) => deleteListing(id);
}