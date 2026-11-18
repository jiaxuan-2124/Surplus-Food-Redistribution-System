import 'package:flutter/material.dart';
import '../models/food_listing.dart';
import 'status_chip.dart';

/// Customer listing card (matches the "CustHome" Figma frame).
/// Tap the card to open the details sheet, where the customer can reserve.
class ListingCard extends StatelessWidget {
  final FoodListing listing;
  final VoidCallback onTap;

  const ListingCard({super.key, required this.listing, required this.onTap});

  static const _orange = Color(0xFFD97706);

  @override
  Widget build(BuildContext context) {
    final l = listing;
    return Padding(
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
                // Image placeholder
                ClipRRect(
                  borderRadius: BorderRadius.circular(8),
                  child: Container(
                    width: 84,
                    height: 84,
                    color: const Color(0xFFE5E7EB),
                    child: l.imageUrl != null
                        ? Image.network(l.imageUrl!,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => const SizedBox.shrink())
                        : null,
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
                          StatusChip(l.status),
                        ],
                      ]),
                      const SizedBox(height: 2),
                      Text(l.foodName,
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(
                              fontWeight: FontWeight.w800, fontSize: 16, height: 1.2)),
                      if (l.description != null && l.description!.isNotEmpty) ...[
                        const SizedBox(height: 4),
                        Text(l.description!,
                            maxLines: 1,
                            overflow: TextOverflow.ellipsis,
                            style: const TextStyle(fontSize: 10, color: Colors.black45)),
                      ],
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
  }
}