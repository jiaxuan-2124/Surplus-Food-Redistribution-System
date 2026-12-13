import 'package:flutter/material.dart';
import '../models/food_listing.dart';

/// Customer listing card
/// Tap the card to open the details sheet, where the customer can reserve.
class ListingCard extends StatelessWidget {
  final FoodListing listing;
  final VoidCallback onTap;

  /// No portions left: the card is faded and shows a "Sold out" badge.
  final bool soldOut;

  const ListingCard({
    super.key,
    required this.listing,
    required this.onTap,
    this.soldOut = false,
  });

  static const _orange = Color(0xFFD97706);

  Widget _fallback() => const Center(
    child: Icon(Icons.fastfood_outlined, size: 32, color: Colors.black26),
  );

  Widget _image(FoodListing l) {
    final url = l.imageUrl;
    if (url == null || url.isEmpty) return _fallback();
    return Image.network(
      url,
      fit: BoxFit.cover,
      cacheWidth: 252,
      loadingBuilder: (context, child, progress) => progress == null
          ? child
          : const Center(
          child: SizedBox(
              width: 20,
              height: 20,
              child: CircularProgressIndicator(strokeWidth: 2))),
      errorBuilder: (_, __, ___) => _fallback(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final l = listing;
    final card = Padding(
      padding: const EdgeInsets.only(bottom: 14),
      child: Material(
        color: Colors.white,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: const BorderSide(color: Color(0xFF6B7280), width: 0.8),
        ),
        child: InkWell(
          borderRadius: BorderRadius.circular(14),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(10),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                // Food photo
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 84,
                    height: 84,
                    color: const Color(0xFFE5E7EB),
                    child: _image(l),
                  ),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(children: [
                        Flexible(
                          child: Text(l.category,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(fontSize: 11, color: Colors.black87)),
                        ),
                        if (l.status == ListingStatus.lowStock) ...[
                          const SizedBox(width: 6),
                          // Customer wording: "Almost Sold Out"
                          // (the merchant screens still use StatusChip).
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFFFEDD5),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Text('Almost Sold Out',
                                style: TextStyle(
                                    fontSize: 10,
                                    fontWeight: FontWeight.w600,
                                    color: Color(0xFFC2410C))),
                          ),
                        ],
                        if (l.halal) ...[
                          const SizedBox(width: 6),
                          Container(
                            padding: const EdgeInsets.symmetric(
                                horizontal: 6, vertical: 2),
                            decoration: BoxDecoration(
                              color: const Color(0xFFDFF3E4),
                              borderRadius: BorderRadius.circular(6),
                            ),
                            child: const Row(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                Icon(Icons.verified_outlined,
                                    size: 11, color: Color(0xFF1B5E3B)),
                                SizedBox(width: 2),
                                Text('Halal',
                                    style: TextStyle(
                                        fontSize: 10,
                                        fontWeight: FontWeight.w600,
                                        color: Color(0xFF1B5E3B))),
                              ],
                            ),
                          ),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      Text(l.foodName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16, height: 1.2)),
                      const SizedBox(height: 4),
                      Row(children: [
                        const Icon(Icons.location_on_outlined,
                            size: 12, color: Colors.black54),
                        const SizedBox(width: 2),
                        Flexible(
                          child: Text(Campus.shortLabel(l.campus),
                              maxLines: 1,
                              overflow: TextOverflow.ellipsis,
                              style: const TextStyle(
                                  fontSize: 10, color: Colors.black54)),
                        ),
                      ]),
                      const SizedBox(height: 6),
                      const Divider(height: 1, color: Color(0xFFE5E7EB)),
                      const SizedBox(height: 6),
                      Row(children: [
                        const Icon(Icons.schedule, size: 20, color: _orange),
                        const SizedBox(width: 4),
                        Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(l.pickupDayLabel,
                                style: const TextStyle(fontSize: 9, color: Colors.black54)),
                            Text(l.pickupTimeRange,
                                style: const TextStyle(fontSize: 9, color: Colors.black54)),
                          ],
                        ),
                        Expanded(
                          child: Align(
                            alignment: Alignment.centerRight,
                            child: FittedBox(
                              fit: BoxFit.scaleDown,
                              child: Row(mainAxisSize: MainAxisSize.min, children: [
                                if (l.hasDiscount) ...[
                                  Text(l.originalPriceLabel,
                                      style: const TextStyle(
                                          fontSize: 10,
                                          color: Colors.black45,
                                          decoration: TextDecoration.lineThrough)),
                                  const SizedBox(width: 6),
                                ],
                                Text(l.priceLabel,
                                    style: const TextStyle(
                                        fontWeight: FontWeight.w800, fontSize: 18)),
                                if (l.hasDiscount) ...[
                                  const SizedBox(width: 6),
                                  Text('-${l.discountPercent}%',
                                      style: const TextStyle(
                                          fontSize: 11,
                                          fontWeight: FontWeight.w700,
                                          color: _orange)),
                                ],
                              ]),
                            ),
                          ),
                        ),
                      ]),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!soldOut) return card;
    return Stack(
      children: [
        Opacity(opacity: 0.45, child: card),
        Positioned(
          right: 12,
          top: 12,
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 3),
            decoration: BoxDecoration(
              color: const Color(0xFFFEE2E2),
              borderRadius: BorderRadius.circular(6),
            ),
            child: const Text('Sold out',
                style: TextStyle(
                    fontSize: 12,
                    fontWeight: FontWeight.w700,
                    color: Color(0xFFB91C1C))),
          ),
        ),
      ],
    );
  }
}