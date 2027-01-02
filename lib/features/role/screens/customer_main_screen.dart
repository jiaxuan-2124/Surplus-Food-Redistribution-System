import 'package:flutter/material.dart';

import '../widgets/nav_icons.dart';
import 'customer_profile_screen.dart';
import '../../food_listing/screens/customer_home_screen.dart';
import '../../analytics/screens/customer_impact_screen.dart';
import '../../reservation/screens/customer_passes_screen.dart';

/// Customer shell: Explore | My Passes | Impact | Profile.
class CustomerMainScreen extends StatefulWidget {
  final int initialIndex;

  const CustomerMainScreen({
    super.key,
    this.initialIndex = 0,
  });

  @override
  State<CustomerMainScreen> createState() =>
      _CustomerMainScreenState();
}

class _CustomerMainScreenState
    extends State<CustomerMainScreen> {

  late int _index = widget.initialIndex;

  List<Widget> get _tabs => [
    const CustomerHomeScreen(),

    const CustomerPassesScreen(),

    CustomerImpactScreen(
      isActive: _index == 2,
    ),

    const CustomerProfileScreen(),
  ];

  @override
  Widget build(BuildContext context) {
    const activeColor = SecondPlateNavIcons.activeGreen;
    const inactiveColor = SecondPlateNavIcons.inactiveGrey;

    return Scaffold(
      body: IndexedStack(
        index: _index,
        children: _tabs,
      ),

      bottomNavigationBar: Container(
        decoration: BoxDecoration(
          color: Colors.white,
          border: Border(
            top: BorderSide(
              color: Colors.grey.shade200,
              width: 1,
            ),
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
              icon: SecondPlateNavIcons.explore(
                color: inactiveColor,
              ),
              activeIcon: SecondPlateNavIcons.explore(
                color: activeColor,
              ),
              label: 'Explore',
            ),

            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.ticket(
                color: inactiveColor,
              ),
              activeIcon: SecondPlateNavIcons.ticket(
                color: activeColor,
              ),
              label: 'My Passes',
            ),

            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.impact(
                color: inactiveColor,
              ),
              activeIcon: SecondPlateNavIcons.impact(
                color: activeColor,
              ),
              label: 'Impact',
            ),

            BottomNavigationBarItem(
              icon: SecondPlateNavIcons.profile(
                color: inactiveColor,
              ),
              activeIcon: SecondPlateNavIcons.profile(
                color: activeColor,
              ),
              label: 'Profile',
            ),
          ],
        ),
      ),
    );
  }
}