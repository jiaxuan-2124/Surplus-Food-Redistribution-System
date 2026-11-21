import 'package:flutter/material.dart';
import '../models/food_listing.dart';
import 'status_chip.dart';

class MerchantListingTile extends StatelessWidget {
  final FoodListing listing;
  final VoidCallback onEdit, onDelete;
  final ValueChanged<int> onStockChanged;
  final VoidCallback? onTap;

  const MerchantListingTile({
    super.key,
    required this.listing,
    required this.onEdit,
    required this.onDelete,
    required this.onStockChanged,
    this.onTap,
  });

  bool get _canAdjustStock {
    final s = listing.displayStatus;
    return s == ListingStatus.active ||
        s == ListingStatus.lowStock ||
        s == ListingStatus.soldOut;
  }

  @override
  Widget build(BuildContext context) {
    final l = listing;
    final qty = l.quantityAvailable;
    final expired = l.displayStatus == ListingStatus.expired;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        margin: const EdgeInsets.only(bottom: 12),
        padding: const EdgeInsets.all(12),
        decoration: BoxDecoration(
          color: expired ? const Color(0xFFFEF2F2) : Colors.white,
          borderRadius: BorderRadius.circular(12),
          border: Border.all(
              color: expired ? const Color(0xFFFCA5A5) : const Color(0xFFE5E7EB)),
        ),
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
              StatusChip(l.displayStatus),
              const Spacer(),
              if (l.hasDiscount) ...[
                Text(l.originalPriceLabel,
                    style: const TextStyle(
                        fontSize: 12,
                        color: Colors.black45,
                        decoration: TextDecoration.lineThrough)),
                const SizedBox(width: 6),
              ],
              Text(l.priceLabel, style: const TextStyle(fontWeight: FontWeight.w800)),
            ]),
            const SizedBox(height: 6),
            Text(l.foodName,
                style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
            const SizedBox(height: 8),
            Row(children: [
              Icon(Icons.schedule,
                  size: 14, color: expired ? const Color(0xFFB91C1C) : Colors.black54),
              const SizedBox(width: 4),
              Expanded(
                child: Text(l.pickupLabel,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                        fontSize: 12,
                        color: expired ? const Color(0xFFB91C1C) : Colors.black54)),
              ),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.remove_circle_outline),
                onPressed:
                _canAdjustStock && qty > 0 ? () => onStockChanged(qty - 1) : null,
              ),
              Text('$qty', style: const TextStyle(fontWeight: FontWeight.w700)),
              IconButton(
                visualDensity: VisualDensity.compact,
                icon: const Icon(Icons.add_circle_outline),
                onPressed:
                _canAdjustStock && qty < FoodListing.maxPortions
                    ? () => onStockChanged(qty + 1)
                    : null,
              ),
              IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.edit_outlined),
                  onPressed: onEdit),
              IconButton(
                  visualDensity: VisualDensity.compact,
                  icon: const Icon(Icons.delete_outline, color: Colors.red),
                  onPressed: onDelete),
            ]),
          ],
        ),
      ),
    );
  }
}