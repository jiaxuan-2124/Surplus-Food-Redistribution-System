import 'dart:async';
import 'package:flutter/material.dart';
import '../models/food_listing.dart';
import '../services/listing_service.dart';
import '../services/campus_preference_service.dart';
import '../widgets/listing_card.dart';
import '../../reservation/services/reservation_service.dart';
import '../../reservation/widgets/quantity_picker.dart';
import '../../reservation/widgets/cancellation_policy_dialog.dart';
import '../../reservation/widgets/payment_handoff.dart';
import '../../pickup_qr/services/pickup_reminder_service.dart';

class CustomerHomeScreen extends StatefulWidget {
  const CustomerHomeScreen({super.key});

  @override
  State<CustomerHomeScreen> createState() => _CustomerHomeScreenState();
}

class _CustomerHomeScreenState extends State<CustomerHomeScreen> {
  static const _green = Color(0xFF1B5E37);
  static const _mint = Color(0xFFBFEBD0);
  static const _categories = [
    'All',
    'Cooked Meals & Rice',
    'Bakery & Pastry',
    'Snacks & Bites',
  ];

  final _svc = ListingService();
  final _reservations = ReservationService();
  late Stream<List<FoodListing>> _stream = _svc.watchActiveListings();

  Future<void> _refresh() async {
    await _reservations.releaseExpired();
    if (!mounted) return;
    setState(() {
      _stream = _svc.watchActiveListings();
    });
    await Future.delayed(const Duration(milliseconds: 300));
  }

  String _query = '';
  String _category = 'All';
  bool _donationOnly = false; // ADDED: Donation filter
  bool _halalOnly = false; // ADDED: Halal filter
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    CampusPreferenceService.start();
    _reservations.releaseExpired(); // give back stock of late unpaid reservations
    // Re-check every 10 s: food disappears when its pickup time ends, and
    // stock of unpaid reservations whose payment time is over comes back.
    _tick = Timer.periodic(const Duration(seconds: 10), (_) {
      if (!mounted) return;
      setState(() {});
      _reservations.releaseExpired();
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    CampusPreferenceService.stop();
    super.dispose();
  }

  // ---------- actions ----------
  bool _isSoldOut(FoodListing l) =>
      l.status == ListingStatus.soldOut || l.quantityAvailable < 1;

  void _soldOutHint() {
    ScaffoldMessenger.of(context)
      ..clearSnackBars()
      ..showSnackBar(const SnackBar(content: Text('Sold out')));
  }

  // CHANGED: shows the Cancellation Policy first. Only if the customer taps
  // "Go to Payment" is the food reserved (held while the customer pays), then the
  // payment page opens. The pass appears in My Passes after payment.
  Future<void> _reserve(FoodListing l, int qty) async {
    final agreed = await showCancellationPolicy(context, free: l.isFree);
    if (!agreed || !mounted) return;
    try {
      final id = await _reservations.reserve(l.listingId, qty: qty);
      final reservation = await _reservations.reservationById(id);
      if (!mounted || reservation == null) return;

      // Free food is confirmed straight away (no payment): the pass is
      // already in My Passes. Schedule the pickup reminder too.
      if (reservation.status == 'confirmed') {
        PickupReminderService.schedulePickupReminder(reservation);
        ScaffoldMessenger.of(context)
          ..clearSnackBars()
          ..showSnackBar(SnackBar(
            backgroundColor: _green,
            content: Text(
                'Reserved $qty portion${qty == 1 ? '' : 's'} of ${l.foodName}! See it in My Passes.'),
          ));
        return;
      }
      await openPayment(context, reservation);
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context)
        ..clearSnackBars()
        ..showSnackBar(SnackBar(
          backgroundColor: Colors.red.shade700,
          content: Text(ReservationService.friendlyError(e)),
        ));
    }
  }

  /// Full-screen photo viewer (pinch to zoom).
  void _openFullImage(String url) {
    Navigator.of(context).push(MaterialPageRoute(
      fullscreenDialog: true,
      builder: (_) => Scaffold(
        backgroundColor: Colors.black,
        appBar: AppBar(
          backgroundColor: Colors.black,
          foregroundColor: Colors.white,
          elevation: 0,
        ),
        body: Center(
          child: InteractiveViewer(
            minScale: 1,
            maxScale: 5,
            child: Image.network(
              url,
              fit: BoxFit.contain,
              loadingBuilder: (context, child, progress) => progress == null
                  ? child
                  : const Center(
                  child: CircularProgressIndicator(color: Colors.white)),
              errorBuilder: (_, __, ___) => const Icon(
                  Icons.broken_image_outlined,
                  color: Colors.white54,
                  size: 48),
            ),
          ),
        ),
      ),
    ));
  }

  Widget _sheetImage(FoodListing l) {
    final url = l.imageUrl;
    if (url == null || url.isEmpty) return const SizedBox.shrink();
    return Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: GestureDetector(
        onTap: () => _openFullImage(url),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(14),
          child: AspectRatio(
            aspectRatio: 4 / 3, // much taller than before (was a fixed 180 px)
            child: Stack(
              fit: StackFit.expand,
              children: [
                Image.network(
                  url,
                  fit: BoxFit.cover,
                  loadingBuilder: (context, child, progress) => progress == null
                      ? child
                      : Container(
                      color: const Color(0xFFE5E7EB),
                      alignment: Alignment.center,
                      child: const CircularProgressIndicator(strokeWidth: 2)),
                  errorBuilder: (_, __, ___) => Container(
                    color: const Color(0xFFE5E7EB),
                    alignment: Alignment.center,
                    child: const Icon(Icons.broken_image_outlined,
                        color: Colors.black38),
                  ),
                ),
                Positioned(
                  right: 8,
                  bottom: 8,
                  child: Container(
                    padding: const EdgeInsets.all(6),
                    decoration: const BoxDecoration(
                        color: Colors.black54, shape: BoxShape.circle),
                    child: const Icon(Icons.zoom_out_map,
                        size: 18, color: Colors.white),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  // CHANGED: StatefulBuilder so the quantity picker can update the sheet
  void _openDetails(FoodListing l) {
    int qty = 1;
    final maxQty = l.quantityAvailable;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheet) {
          final total = l.isFree
              ? 'FREE'
              : 'RM${(l.price * qty).toStringAsFixed(2)}';

          return SingleChildScrollView(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  _sheetImage(l),
                  Text(l.category,
                      style:
                      const TextStyle(fontSize: 12, color: Colors.black54)),
                  const SizedBox(height: 4),
                  Text(l.foodName,
                      style: const TextStyle(
                          fontSize: 20, fontWeight: FontWeight.w800)),
                  if (l.description != null && l.description!.isNotEmpty) ...[
                    const SizedBox(height: 8),
                    Text(l.description!,
                        style: const TextStyle(color: Colors.black54)),
                  ],
                  const SizedBox(height: 14),
                  Row(children: [
                    const Icon(Icons.schedule,
                        size: 18, color: Color(0xFFD97706)),
                    const SizedBox(width: 6),
                    Text('Pickup: ${l.pickupLabel}'),
                  ]),
                  const SizedBox(height: 6),
                  Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                    const Icon(Icons.apartment_outlined,
                        size: 18, color: _green),
                    const SizedBox(width: 6),
                    Expanded(
                        child: Text(
                            'Primary campus hub: ${Campus.label(l.campus)}')),
                  ]),
                  if (l.pickupLocation != null &&
                      l.pickupLocation!.trim().isNotEmpty) ...[
                    const SizedBox(height: 6),
                    Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
                      const Icon(Icons.location_on_outlined,
                          size: 18, color: _green),
                      const SizedBox(width: 6),
                      Expanded(
                          child:
                          Text('Pick up at: ${l.pickupLocation!.trim()}')),
                    ]),
                  ],
                  if (l.halal) ...[
                    const SizedBox(height: 6),
                    const Row(children: [
                      Icon(Icons.verified_outlined, size: 18, color: _green),
                      SizedBox(width: 6),
                      Text('This food is halal certified',
                          style: TextStyle(
                              fontWeight: FontWeight.w600, color: _green)),
                    ]),
                  ],
                  const SizedBox(height: 6),
                  Row(children: [
                    const Icon(Icons.inventory_2_outlined,
                        size: 18, color: Colors.black54),
                    const SizedBox(width: 6),
                    Text('${l.quantityAvailable} portions left'),
                  ]),
                  const SizedBox(height: 14),
                  Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                    Text(l.priceLabel,
                        style: const TextStyle(
                            fontSize: 24, fontWeight: FontWeight.w800)),
                    if (l.hasDiscount) ...[
                      const SizedBox(width: 8),
                      Text(l.originalPriceLabel,
                          style: const TextStyle(
                              color: Colors.black45,
                              decoration: TextDecoration.lineThrough)),
                      const SizedBox(width: 8),
                      Text('-${l.discountPercent}%',
                          style: const TextStyle(
                              fontWeight: FontWeight.w700,
                              color: Color(0xFFD97706))),
                    ],
                    const Text('  per portion',
                        style: TextStyle(fontSize: 12, color: Colors.black45)),
                  ]),
                  const SizedBox(height: 12),

                  // ADDED: quantity picker + total
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Portions',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      QuantityPicker(
                        value: qty,
                        max: maxQty,
                        onChanged: (v) => setSheet(() => qty = v),
                      ),
                    ],
                  ),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      const Text('Total',
                          style: TextStyle(fontWeight: FontWeight.w600)),
                      Text(total,
                          style: const TextStyle(
                              fontSize: 18, fontWeight: FontWeight.w800)),
                    ],
                  ),
                  const SizedBox(height: 16),
                  SizedBox(
                    width: double.infinity,
                    height: 48,
                    child: FilledButton(
                      style: FilledButton.styleFrom(backgroundColor: _green),
                      onPressed: maxQty < 1
                          ? null
                          : () {
                        Navigator.pop(sheetContext);
                        _reserve(l, qty);
                      },
                      child: Text(maxQty < 1
                          ? 'Sold out'
                          : 'Reserve $qty portion${qty == 1 ? '' : 's'}'),
                    ),
                  ),
                ],
              ),
            ),
          );
        },
      ),
    );
  }

  List<FoodListing> _filter(List<FoodListing> all, String campus) {
    final filtered = all.where((l) {
      if (l.isExpired) return false;
      final q = _query.toLowerCase();
      final matchSearch = q.isEmpty ||
          l.foodName.toLowerCase().contains(q) ||
          l.category.toLowerCase().contains(q);
      final matchCat = _category == 'All' || l.category == _category;
      final matchFree = !_donationOnly || l.isFree;
      final matchHalal = !_halalOnly || l.halal;
      return matchSearch && matchCat && matchFree && matchHalal;
    }).toList();
    final ordered = [
      ...filtered.where((l) => l.campus == campus),
      ...filtered.where((l) => l.campus != campus),
    ];
    // Sold-out food stays in the list (faded) but after the available food.
    return [
      ...ordered.where((l) => !_isSoldOut(l)),
      ...ordered.where(_isSoldOut),
    ];
  }

  // ---------- UI pieces ----------
  Widget _banner(int count, String campus) => Container(
    padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(
        color: _green, borderRadius: BorderRadius.circular(16)),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Row(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Icon(Icons.location_on_outlined, color: _mint, size: 20),
          const SizedBox(width: 6),
          Expanded(
            child: Text(Campus.label(campus).replaceFirst(', ', ',\n'),
                style: const TextStyle(
                    color: _mint,
                    fontWeight: FontWeight.w700,
                    fontSize: 15,
                    height: 1.25)),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: BoxDecoration(
                color: const Color(0xFFD5EFDF),
                borderRadius: BorderRadius.circular(6)),
            child: Text('$count Surplus\nMeals Near You',
                style: const TextStyle(
                    color: _green, fontSize: 10, fontWeight: FontWeight.w600)),
          ),
        ]),
        const SizedBox(height: 14),
        const Text('Rescue Surplus Food. Save Money.',
            style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.w800,
                height: 1.15)),
        const SizedBox(height: 8),
        const Text(
            'Connecting local F&B bakeries & campus cafeterias with UTeM students or staff to reduce landfill waste.',
            style: TextStyle(color: _mint, fontSize: 12)),
      ],
    ),
  );

  Widget _searchBar() => TextField(
    onChanged: (v) => setState(() => _query = v),
    decoration: InputDecoration(
      hintText: 'Search nasi lemak, egg tarts, sandwiches...',
      hintStyle: const TextStyle(fontSize: 13, color: Colors.black45),
      prefixIcon: const Icon(Icons.search, size: 20),
      filled: true,
      fillColor: Colors.white,
      contentPadding: const EdgeInsets.symmetric(vertical: 12),
      border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF9CA3AF))),
      enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(8),
          borderSide: const BorderSide(color: Color(0xFF9CA3AF))),
    ),
  );

  Widget _chip(String label) {
    final selected = _category == label;
    return Padding(
      padding: const EdgeInsets.only(right: 8),
      child: GestureDetector(
        onTap: () => setState(() => _category = label),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 7),
          decoration: BoxDecoration(
            color: selected ? Colors.black : Colors.white,
            borderRadius: BorderRadius.circular(6),
            border: Border.all(
                color: selected ? Colors.black : const Color(0xFF9CA3AF)),
          ),
          child: Text(label,
              style: TextStyle(
                  fontSize: 12,
                  fontWeight: selected ? FontWeight.w700 : FontWeight.w500,
                  color: selected ? Colors.white : Colors.black87)),
        ),
      ),
    );
  }

  // "Halal" switch, next to the Donation switch
  Widget _halalSwitch() => Row(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.verified_outlined, size: 16, color: _green),
    const SizedBox(width: 4),
    const Text('Halal',
        style: TextStyle(fontSize: 12, color: Colors.black87)),
    Transform.scale(
      scale: 0.75,
      child: Switch(
        value: _halalOnly,
        onChanged: (v) => setState(() => _halalOnly = v),
        activeTrackColor: _green,
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
  ]);

  // "Donation" switch, shown on the right of the list heading
  Widget _donationSwitch() => Row(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.volunteer_activism_outlined,
        size: 16, color: _green),
    const SizedBox(width: 4),
    const Text('Donation',
        style: TextStyle(fontSize: 12, color: Colors.black87)),
    Transform.scale(
      scale: 0.75,
      child: Switch(
        value: _donationOnly,
        onChanged: (v) => setState(() => _donationOnly = v),
        activeTrackColor: _green,
        thumbColor: const WidgetStatePropertyAll(Colors.white),
        materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
      ),
    ),
  ]);

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: ValueListenableBuilder<String>(
          valueListenable: CampusPreferenceService.notifier,
          builder: (context, campus, _) => StreamBuilder<List<FoodListing>>(
            stream: _stream,
            builder: (context, snap) {
              final items =
              snap.hasData ? _filter(snap.data!, campus) : <FoodListing>[];
              final nearCount = snap.data
                  ?.where((l) =>
                      !l.isExpired && !_isSoldOut(l) && l.campus == campus)
                  .length ??
                  0;
              return RefreshIndicator(
                color: _green,
                onRefresh: _refresh,
                child: ListView(
                  physics: const AlwaysScrollableScrollPhysics(),
                  padding: const EdgeInsets.all(16),
                  children: [
                  _banner(nearCount, campus),
                  const SizedBox(height: 12),
                  _searchBar(),
                  const SizedBox(height: 10),
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(children: _categories.map(_chip).toList()),
                  ),
                  const SizedBox(height: 10),
                  Align(
                    alignment: Alignment.centerRight,
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        _halalSwitch(),
                        const SizedBox(width: 8),
                        _donationSwitch(),
                      ],
                    ),
                  ),
                  const SizedBox(height: 6),
                  if (snap.hasError)
                    Center(child: Text('Error: ${snap.error}'))
                  else if (!snap.hasData)
                    const Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: Center(child: CircularProgressIndicator()))
                  else if (items.isEmpty)
                      const Padding(
                          padding: EdgeInsets.only(top: 40),
                          child: Center(
                              child: Text('No surplus food available right now.')))
                    else
                      ...items.map((l) => ListingCard(
                            listing: l,
                            soldOut: _isSoldOut(l),
                            onTap: () => _isSoldOut(l)
                                ? _soldOutHint()
                                : _openDetails(l),
                          )),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}