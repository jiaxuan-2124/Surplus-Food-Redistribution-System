import 'package:flutter/material.dart';

import '../widgets/nav_icons.dart';
import '../services/admin_service.dart';
import 'admin_approvals_screen.dart';
import 'admin_accounts_screen.dart';
import 'admin_locked_accounts_screen.dart';
import '../../food_listing/screens/admin_listing_moderation_screen.dart';

/// Administrator Main Dashboard with 4 tabs matching the Figma design:
/// 1. Approvals (Merchant Onboarding & Approvals - Live)
/// 2. Listings (Campus Listing Moderation - KIV placeholder)
/// 3. SDG Report (Sustainability & SDG Analytics - KIV placeholder)
/// 4. Account (User Accounts Management - Live)
class AdminMainScreen extends StatefulWidget {
  final int initialIndex;
  const AdminMainScreen({super.key, this.initialIndex = 0});

  @override
  State<AdminMainScreen> createState() => _AdminMainScreenState();
}

class _AdminMainScreenState extends State<AdminMainScreen> {
  late int _index = widget.initialIndex;
  int _pendingCount = 0;

  @override
  void initState() {
    super.initState();
    _refreshPendingCount();
  }

  Future<void> _refreshPendingCount() async {
    final merchants = await AdminService.fetchMerchants();
    if (mounted) {
      setState(() {
        _pendingCount = merchants
            .where((m) => m['approval_status'] == 'pending')
            .length;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    const activeColor = SecondPlateNavIcons.activeGreen;
    const inactiveColor = SecondPlateNavIcons.inactiveGrey;

    final tabs = [
      AdminApprovalsScreen(onPendingCountChanged: _refreshPendingCount),
      const AdminListingModerationScreen(),
      const _PlaceholderTab(
        title: 'SDG Report',
        iconWidget: null,
        note: 'Sustainability & SDG Analytics',
      ),
      const AdminLockedAccountsScreen(),
      const AdminAccountsScreen(),
    ];

    return Scaffold(
      body: IndexedStack(index: _index, children: tabs),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: Colors.grey.shade200, width: 1),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _index,
          onTap: (i) {
            setState(() => _index = i);
            if (i == 0) _refreshPendingCount();
          },
          type: BottomNavigationBarType.fixed,
          backgroundColor: Colors.white,
          elevation: 0,
          selectedItemColor: activeColor,
          unselectedItemColor: inactiveColor,
          selectedFontSize: 12,
          unselectedFontSize: 12,
          selectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w600,
            height: 1.6,
          ),
          unselectedLabelStyle: const TextStyle(
            fontWeight: FontWeight.w500,
            height: 1.6,
          ),
          items: [
            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.adminApprovals(
                color: inactiveColor,
                pendingCount: _pendingCount,
              ),
              activeIcon: SecondPlateNavIcons.adminApprovals(
                color: activeColor,
                pendingCount: _pendingCount,
              ),
              label: 'Approvals',
            ),
            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.adminListings(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.adminListings(color: activeColor),
              label: 'Listings',
            ),
            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.adminSdgReport(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.adminSdgReport(
                color: activeColor,
              ),
              label: 'SDG Report',
            ),
            const BottomNavigationBarItem(
              icon: Icon(Icons.lock_clock_outlined),
              label: 'Locked',
            ),
            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.adminAccounts(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.adminAccounts(color: activeColor),
              label: 'Account',
            ),
          ],
        ),
      ),
    );
  }
}

class _PlaceholderTab extends StatelessWidget {
  final String title;
  final Widget? iconWidget;
  final String note;

  const _PlaceholderTab({
    required this.title,
    this.iconWidget,
    required this.note,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: const Color(0xFFF9F9F9),
      appBar: AppBar(
        title: Text(
          title,
          style: const TextStyle(fontWeight: FontWeight.bold, fontSize: 18),
        ),
        backgroundColor: Colors.white,
        elevation: 0.5,
      ),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            iconWidget ??
                Icon(
                  Icons.construction_outlined,
                  size: 54,
                  color: Colors.grey.shade400,
                ),
            const SizedBox(height: 14),
            Text(
              'Feature Under Construction',
              style: Theme.of(context).textTheme.titleMedium
                  ?.copyWith(fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 6),
            Text(
              note,
              style: TextStyle(color: Colors.grey.shade600, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}