import 'package:flutter/material.dart';
import '../models/food_listing.dart';
import '../services/listing_service.dart';
import '../services/campus_preference_service.dart';
import '../widgets/listing_card.dart';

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
  late final Stream<List<FoodListing>> _stream = _svc.watchActiveListings();

  String _query = '';
  String _category = 'All';
<<<<<<< Updated upstream
=======
  bool _donationOnly = false; // ADDED: Donation filter
  Timer? _tick;

  @override
  void initState() {
    super.initState();
    CampusPreferenceService.start();
    // Re-check every 30 s so food disappears when its pickup time ends.
    _tick = Timer.periodic(const Duration(seconds: 30), (_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _tick?.cancel();
    CampusPreferenceService.stop();
    super.dispose();
  }
>>>>>>> Stashed changes

  // ---------- actions ----------
  Future<void> _reserve(FoodListing l) async {
    try {
      await _svc.reserve(l.listingId);
      if (!mounted) return;
      ScaffoldMessenger.of(context)
          .showSnackBar(const SnackBar(content: Text('Reserved successfully!')));
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Could not reserve. It may be sold out.\n$e')));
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

  void _openDetails(FoodListing l) {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(20))),
<<<<<<< Updated upstream
      builder: (sheetContext) => SingleChildScrollView(
        child: Padding(
          padding: const EdgeInsets.fromLTRB(20, 20, 20, 28),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              _sheetImage(l),
              Text(l.category,
                  style: const TextStyle(fontSize: 12, color: Colors.black54)),
              const SizedBox(height: 4),
              Text(l.foodName,
                  style: const TextStyle(fontSize: 20, fontWeight: FontWeight.w800)),
              if (l.description != null && l.description!.isNotEmpty) ...[
                const SizedBox(height: 8),
                Text(l.description!, style: const TextStyle(color: Colors.black54)),
              ],
              const SizedBox(height: 14),
              Row(children: [
                const Icon(Icons.schedule, size: 18, color: Color(0xFFD97706)),
                const SizedBox(width: 6),
                Text('Pickup: ${l.pickupLabel}'),
              ]),
              const SizedBox(height: 6),
              Row(children: [
                const Icon(Icons.inventory_2_outlined, size: 18, color: Colors.black54),
                const SizedBox(width: 6),
                Text('${l.quantityAvailable} portions left'),
              ]),
              const SizedBox(height: 14),
              Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
                Text(l.priceLabel,
                    style: const TextStyle(fontSize: 24, fontWeight: FontWeight.w800)),
                if (l.hasDiscount) ...[
                  const SizedBox(width: 8),
                  Text(l.originalPriceLabel,
                      style: const TextStyle(
                          color: Colors.black45,
                          decoration: TextDecoration.lineThrough)),
                  const SizedBox(width: 8),
                  Text('-${l.discountPercent}%',
                      style: const TextStyle(
                          fontWeight: FontWeight.w700, color: Color(0xFFD97706))),
=======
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
                            'Primary Campus Hub: ${Campus.label(l.campus)}')),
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
>>>>>>> Stashed changes
                ],
              ]),
              const SizedBox(height: 16),
              SizedBox(
                width: double.infinity,
                height: 48,
                child: FilledButton(
                  style: FilledButton.styleFrom(backgroundColor: _green),
                  onPressed: () {
                    Navigator.pop(sheetContext);
                    _reserve(l);
                  },
                  child: const Text('Reserve'),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

<<<<<<< Updated upstream
  List<FoodListing> _filter(List<FoodListing> all) => all.where((l) {
    final q = _query.toLowerCase();
    final matchSearch = q.isEmpty ||
        l.foodName.toLowerCase().contains(q) ||
        l.category.toLowerCase().contains(q);
    final matchCat = _category == 'All' || l.category == _category;
    return matchSearch && matchCat;
  }).toList();
=======
  List<FoodListing> _filter(List<FoodListing> all, String campus) {
    final filtered = all.where((l) {
      if (l.isExpired) return false;
      final q = _query.toLowerCase();
      final matchSearch = q.isEmpty ||
          l.foodName.toLowerCase().contains(q) ||
          l.category.toLowerCase().contains(q);
      final matchCat = _category == 'All' || l.category == _category;
      final matchFree = !_donationOnly || l.isFree;
      return matchSearch && matchCat && matchFree;
    }).toList();
    return [
      ...filtered.where((l) => l.campus == campus),
      ...filtered.where((l) => l.campus != campus),
    ];
  }
>>>>>>> Stashed changes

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

<<<<<<< Updated upstream
=======
  // "Donation only" switch, shown on the right of the list heading
  Widget _donationSwitch() => Row(mainAxisSize: MainAxisSize.min, children: [
    const Icon(Icons.volunteer_activism_outlined,
        size: 16, color: _green),
    const SizedBox(width: 4),
    const Text('Donation only',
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

>>>>>>> Stashed changes
  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
<<<<<<< Updated upstream
        child: StreamBuilder<List<FoodListing>>(
          stream: _stream,
          builder: (context, snap) {
            final items = snap.hasData ? _filter(snap.data!) : <FoodListing>[];
            return ListView(
              padding: const EdgeInsets.all(16),
              children: [
                _banner(snap.data?.length ?? 0),
                const SizedBox(height: 12),
                _searchBar(),
                const SizedBox(height: 10),
                SingleChildScrollView(
                  scrollDirection: Axis.horizontal,
                  child: Row(children: _categories.map(_chip).toList()),
                ),
                const SizedBox(height: 14),
                if (snap.hasError)
                  Center(child: Text('Error: ${snap.error}'))
                else if (!snap.hasData)
                  const Padding(
                      padding: EdgeInsets.only(top: 40),
                      child: Center(child: CircularProgressIndicator()))
                else if (items.isEmpty)
=======
        child: ValueListenableBuilder<String>(
          valueListenable: CampusPreferenceService.notifier,
          builder: (context, campus, _) => StreamBuilder<List<FoodListing>>(
            stream: _stream,
            builder: (context, snap) {
              final items =
              snap.hasData ? _filter(snap.data!, campus) : <FoodListing>[];
              final nearCount = snap.data
                  ?.where((l) => !l.isExpired && l.campus == campus)
                  .length ??
                  0;
              return ListView(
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
                    child: _donationSwitch(),
                  ),
                  const SizedBox(height: 6),
                  if (snap.hasError)
                    Center(child: Text('Error: ${snap.error}'))
                  else if (!snap.hasData)
>>>>>>> Stashed changes
                    const Padding(
                        padding: EdgeInsets.only(top: 40),
                        child: Center(child: CircularProgressIndicator()))
                  else if (items.isEmpty)
                      const Padding(
                          padding: EdgeInsets.only(top: 40),
                          child: Center(
                              child: Text('No surplus food available right now.')))
                    else
                      ...items.map((l) =>
                          ListingCard(listing: l, onTap: () => _openDetails(l))),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}