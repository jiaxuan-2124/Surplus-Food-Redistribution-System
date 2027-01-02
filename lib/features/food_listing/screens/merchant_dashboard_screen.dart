import 'dart:async';
import 'package:flutter/material.dart';
import '../models/food_listing.dart';
import '../services/listing_service.dart';
import '../widgets/merchant_listing_tile.dart';
import '../widgets/stat_card.dart';
import 'post_food_screen.dart';

class MerchantDashboardScreen extends StatefulWidget {
  const MerchantDashboardScreen({super.key});

  @override
  State<MerchantDashboardScreen> createState() => _MerchantDashboardScreenState();
}

class _MerchantDashboardScreenState extends State<MerchantDashboardScreen> {
  static const _green = Color(0xFF1B5E3B);

  final _svc = ListingService();
  late Stream<List<FoodListing>> _stream = _svc.watchMyListings();
  late Stream<double> _revenueStream = _svc.watchMyRevenue();

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() {
      _stream = _svc.watchMyListings();
      _revenueStream = _svc.watchMyRevenue();
    });
    await Future.delayed(const Duration(milliseconds: 300));
  }

  // Re-checks expiry while the screen is open (the stream doesn't re-emit as time passes)
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    super.dispose();
  }

  void _snack(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _showExpiredDialog(FoodListing l) async {
    final edit = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Listing expired'),
        content: const Text(
          'This listing has expired. Please change the pickup start time '
              'and end time to a future time to make it active again.',
        ),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(ctx, false),
              child: const Text('Cancel')),
          FilledButton(
              style: FilledButton.styleFrom(backgroundColor: _green),
              onPressed: () => Navigator.pop(ctx, true),
              child: const Text('Change times')),
        ],
      ),
    );
    if (edit == true && mounted) {
      Navigator.push(context,
          MaterialPageRoute(builder: (_) => PostFoodScreen(existing: l)));
    }
  }

  Future<void> _confirmDelete(FoodListing l) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (_) => AlertDialog(
        title: const Text('Delete listing?'),
        content: Text('"${l.foodName}" will be removed from the display.'),
        actions: [
          TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('Cancel')),
          TextButton(
              onPressed: () => Navigator.pop(context, true),
              child: const Text('Delete', style: TextStyle(color: Colors.red))),
        ],
      ),
    );
    if (ok != true) return;
    try {
      await _svc.deleteListing(l.listingId);
      _snack('Listing deleted');
    } catch (e) {
      _snack('Failed: $e');
    }
  }

  Future<void> _changeStock(FoodListing l, int qty) async {
    try {
      await _svc.updateStock(l.listingId, qty);
    } catch (e) {
      _snack('Failed: $e');
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F7),
      appBar: AppBar(title: const Text('Merchant Dashboard')),
      body: StreamBuilder<List<FoodListing>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final items = snap.data!;
          final live = items.where((l) =>
          l.displayStatus == ListingStatus.active ||
              l.displayStatus == ListingStatus.lowStock);
          final portions = live.fold<int>(0, (s, l) => s + l.quantityAvailable);

          return RefreshIndicator(
            color: _green,
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
              Row(children: [
                Expanded(
                    child: StatCard(
                        value: '${live.length}', label: 'Active Listings')),
                const SizedBox(width: 8),
                Expanded(
                    child:
                    StatCard(value: '$portions', label: 'Portions Left')),
                const SizedBox(width: 8),
                Expanded(
                  child: StreamBuilder<double>(
                    stream: _revenueStream,
                    builder: (context, rev) => StatCard(
                      value: rev.hasError
                          ? '-'
                          : 'RM${(rev.data ?? 0).toStringAsFixed(2)}',
                      label: 'Revenue Saved',
                    ),
                  ),
                ),
              ]),
              const SizedBox(height: 20),
              Row(children: [
                const Text('Surplus Inventory Listings',
                    style: TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                const Spacer(),
                FilledButton.icon(
                  style: FilledButton.styleFrom(backgroundColor: _green),
                  icon: const Icon(Icons.add, size: 18),
                  label: const Text('Post Food'),
                  onPressed: () => Navigator.push(context,
                      MaterialPageRoute(builder: (_) => const PostFoodScreen())),
                ),
              ]),
              const SizedBox(height: 12),
              if (items.isEmpty)
                const Padding(
                  padding: EdgeInsets.only(top: 40),
                  child: Center(child: Text('No listings yet. Tap Post Food.')),
                ),
              ...items.map((l) => MerchantListingTile(
                listing: l,
                onTap: l.displayStatus == ListingStatus.expired
                    ? () => _showExpiredDialog(l)
                    : null,
                onEdit: () => Navigator.push(context,
                    MaterialPageRoute(builder: (_) => PostFoodScreen(existing: l))),
                onDelete: () => _confirmDelete(l),
                onStockChanged: (q) => _changeStock(l, q),
              )),
              ],
            ),
          );
        },
      ),
    );
  }
}