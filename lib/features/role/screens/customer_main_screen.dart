import 'package:flutter/material.dart';

import '../widgets/nav_icons.dart';
import 'customer_profile_screen.dart';

/// Customer shell (Figma row 1): Explore | My Passes | Impact | Profile.
class CustomerMainScreen extends StatefulWidget {
  final int initialIndex;
  const CustomerMainScreen({super.key, this.initialIndex = 0});

  @override
  State<CustomerMainScreen> createState() => _CustomerMainScreenState();
}

class _CustomerMainScreenState extends State<CustomerMainScreen> {
  late int _index = widget.initialIndex;

  static const List<Widget> _tabs = [
    _PlaceholderTab(
      title: 'Explore',
      icon: Icons.explore_outlined,
      note: 'Food listings feed',
    ),
    _PlaceholderTab(
      title: 'My Passes',
      icon: Icons.qr_code_2,
      note: 'Collection passes',
    ),
    _PlaceholderTab(
      title: 'Impact',
      icon: Icons.eco_outlined,
      note: 'My Food Rescue Impact',
    ),
    CustomerProfileScreen(),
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
              icon: SecondPlateNavIcons.explore(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.explore(color: activeColor),
              label: 'Explore',
            ),
            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.ticket(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.ticket(color: activeColor),
              label: 'My Passes',
            ),
            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.impact(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.impact(color: activeColor),
              label: 'Impact',
            ),
            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.profile(color: inactiveColor),
              activeIcon: SecondPlateNavIcons.profile(color: activeColor),
              label: 'Profile',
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
