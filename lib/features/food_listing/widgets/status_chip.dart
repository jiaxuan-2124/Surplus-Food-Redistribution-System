import 'package:flutter/material.dart';
import '../models/food_listing.dart';

class StatusChip extends StatelessWidget {
  final ListingStatus status;
  const StatusChip(this.status, {super.key});

  @override
  Widget build(BuildContext context) {
    final (label, bg, fg) = switch (status) {
      ListingStatus.active => ('Active', const Color(0xFFDFF3E4), const Color(0xFF1B5E3B)),
      ListingStatus.lowStock => ('Low Stock', const Color(0xFFFFF1CC), const Color(0xFF9A6700)),
      ListingStatus.pending => ('Pending', const Color(0xFFFFE8D1), const Color(0xFFB45309)),
      ListingStatus.soldOut => ('Sold Out', const Color(0xFFE5E7EB), const Color(0xFF4B5563)),
      ListingStatus.rejected => ('Rejected', const Color(0xFFFDE2E2), const Color(0xFFB91C1C)),
      ListingStatus.expired => ('Expired', const Color(0xFFE5E7EB), const Color(0xFF4B5563)),
      ListingStatus.deleted => ('Deleted', const Color(0xFFE5E7EB), const Color(0xFF4B5563)),
    };
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(6)),
      child: Text(label,
          style: TextStyle(fontSize: 11, fontWeight: FontWeight.w600, color: fg)),
    );
  }
}