import 'package:flutter/material.dart';

import '../widgets/nav_icons.dart';
import 'merchant_profile_screen.dart';

/// Merchant shell (Figma row 2): Surplus | QR Scan | Insights | My Store.
class MerchantMainScreen extends StatefulWidget {
  final int initialIndex;
  const MerchantMainScreen({super.key, this.initialIndex = 0});

  @override
  State<MerchantMainScreen> createState() => _MerchantMainScreenState();
}

class _MerchantMainScreenState extends State<MerchantMainScreen> {
  late int _index = widget.initialIndex;

  static const List<Widget> _tabs = [
    _PlaceholderTab(
      title: 'Surplus',
      icon: Icons.inventory_2_outlined,
      note: 'Surplus inventory listings',
    ),
    _PlaceholderTab(
      title: 'QR Scan',
      icon: Icons.qr_code_scanner,
      note: 'In-store QR scanner',
    ),
    _PlaceholderTab(
      title: 'Insights',
      icon: Icons.bar_chart,
      note: 'Waste & sales analytics',
    ),
    MerchantProfileScreen(),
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

class _PlaceholderTab extends StatelessWidget {
  final String title;
  final IconData icon;
  final String note;
  const _PlaceholderTab({
    required this.title,
    required this.icon,
    required this.note,
  });

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(title: Text(title)),
      body: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 56, color: Colors.grey),
            const SizedBox(height: 12),
            Text('Coming soon', style: Theme.of(context).textTheme.titleMedium),
            const SizedBox(height: 4),
            Text(
              note,
              style: const TextStyle(color: Colors.grey, fontSize: 12),
            ),
          ],
        ),
      ),
    );
  }
}
