import 'package:flutter/material.dart';
import '../models/food_listing.dart';
import '../services/listing_service.dart';
import '../widgets/status_chip.dart';

class AdminListingModerationScreen extends StatefulWidget {
  const AdminListingModerationScreen({super.key});

  @override
  State<AdminListingModerationScreen> createState() =>
      _AdminListingModerationScreenState();
}

class _AdminListingModerationScreenState
    extends State<AdminListingModerationScreen> {
  final _svc = ListingService();
  late Stream<List<FoodListing>> _stream = _svc.watchAllListings();

  Future<void> _refresh() async {
    if (!mounted) return;
    setState(() {
      _stream = _svc.watchAllListings();
    });
    await Future.delayed(const Duration(milliseconds: 300));
  }

  String _query = '';
  bool _newestFirst = true;

  int _byDateAdded(FoodListing a, FoodListing b) {
    final none = DateTime.fromMillisecondsSinceEpoch(0);
    final result = (a.createdAt ?? none).compareTo(b.createdAt ?? none);
    return _newestFirst ? -result : result;
  }

  Future<void> _delete(FoodListing l) async {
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
      await _svc.adminDelete(l.listingId);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Listing deleted')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Failed: $e')));
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF7F8F7),
      appBar: AppBar(title: const Text('Campus Listing Moderation')),
      body: StreamBuilder<List<FoodListing>>(
        stream: _stream,
        builder: (context, snap) {
          if (snap.hasError) return Center(child: Text('Error: ${snap.error}'));
          if (!snap.hasData) return const Center(child: CircularProgressIndicator());

          final q = _query.toLowerCase();
          final items = snap.data!.where((l) =>
          q.isEmpty ||
              l.foodName.toLowerCase().contains(q) ||
              l.category.toLowerCase().contains(q)).toList()
            ..sort(_byDateAdded);

          return RefreshIndicator(
            color: const Color(0xFF1B5E37),
            onRefresh: _refresh,
            child: ListView(
              physics: const AlwaysScrollableScrollPhysics(),
              padding: const EdgeInsets.all(16),
              children: [
              const Text(
                  'Monitor all active food postings and enforce food safety collection deadlines.',
                  style: TextStyle(color: Colors.black54, fontSize: 13)),
              const SizedBox(height: 12),
              TextField(
                onChanged: (v) => setState(() => _query = v),
                decoration: InputDecoration(
                  hintText: 'Search listings...',
                  prefixIcon: const Icon(Icons.search),
                  filled: true,
                  fillColor: Colors.white,
                  contentPadding: EdgeInsets.zero,
                  border: OutlineInputBorder(
                      borderRadius: BorderRadius.circular(10),
                      borderSide: const BorderSide(color: Color(0xFFE5E7EB))),
                ),
              ),
              const SizedBox(height: 12),
              Wrap(spacing: 8, children: [
                ChoiceChip(
                  label: const Text('Newest first'),
                  selected: _newestFirst,
                  onSelected: (_) => setState(() => _newestFirst = true),
                ),
                ChoiceChip(
                  label: const Text('Oldest first'),
                  selected: !_newestFirst,
                  onSelected: (_) => setState(() => _newestFirst = false),
                ),
              ]),
              const SizedBox(height: 12),
              if (items.isEmpty)
                const Padding(
                    padding: EdgeInsets.only(top: 40),
                    child: Center(child: Text('No listings found.'))),
              ...items.map(_tile),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _tile(FoodListing l) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: const Color(0xFFE5E7EB)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(children: [
                  Flexible(
                    child: Text(l.category,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(fontSize: 11, color: Colors.black54)),
                  ),
                  const SizedBox(width: 8),
                  StatusChip(l.status),
                ]),
                const SizedBox(height: 4),
                Text(l.foodName,
                    style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
                if (l.description != null) ...[
                  const SizedBox(height: 2),
                  Text(l.description!,
                      maxLines: 2,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(fontSize: 12, color: Colors.black54)),
                ],
                const SizedBox(height: 6),
                Text('${l.pickupLabel}  ·  ${l.quantityAvailable} portions',
                    style: const TextStyle(fontSize: 12, color: Colors.black54)),
                const SizedBox(height: 2),
                Text(l.addedLabel,
                    style: const TextStyle(fontSize: 11, color: Colors.black45)),
              ],
            ),
          ),
          const SizedBox(width: 8),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(l.priceLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.delete_outline, color: Colors.red),
                onPressed: () => _delete(l),
              ),
            ],
          ),
        ],
      ),
    );
  }
}