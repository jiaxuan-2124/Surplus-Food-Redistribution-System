import 'package:flutter/material.dart';
import '../../analytics/screens/merchant_analytics_screen.dart';

import '../widgets/nav_icons.dart';
import 'merchant_profile_screen.dart';
import '../../food_listing/screens/merchant_dashboard_screen.dart';
import '../../pickup_qr/screens/merchant_qr_scan_screen.dart';

/// Merchant shell (Figma row 2): Surplus | QR Scan | Insights | My Store.
class MerchantMainScreen extends StatefulWidget {
  final int initialIndex;
  const MerchantMainScreen({super.key, this.initialIndex = 0});

  @override
  State<MerchantMainScreen> createState() => _MerchantMainScreenState();
}

class _MerchantMainScreenState extends State<MerchantMainScreen> {
  late int _index = widget.initialIndex;

  List<Widget> get _tabs => [
    const MerchantDashboardScreen(),
    MerchantQrScanScreen(
      isActive: _index == 1,
    ),
    MerchantAnalyticsScreen(
      isActive: _index == 2,
    ),
    const MerchantProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    const activeColor = SecondPlateNavIcons.activeGreen;
    const inactiveColor = SecondPlateNavIcons.inactiveGrey;

    return Scaffold(
      body: IndexedStack(index: _index, children: _tabs),
      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(color: Colors.grey.shade200, width: 1),
          ),
        ),
        child: BottomNavigationBar(
          currentIndex: _index,
          onTap: (i) => setState(() => _index = i),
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
              icon: SecondPlateNavIcons.surplusBox(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.surplusBox(color: activeColor),
              label: 'Surplus',
            ),
            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.qrScanner(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.qrScanner(color: activeColor),
              label: 'QR Scan',
            ),
            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.insights(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.insights(color: activeColor),
              label: 'Insights',
            ),
            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.myStore(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.myStore(color: activeColor),
              label: 'My Store',
            ),
          ],
        ),
      ),
    );
  }
}