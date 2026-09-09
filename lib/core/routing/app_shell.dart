import 'package:flutter/material.dart';

import '../../core/theme/app_colors.dart';
import '../../features/attendance/presentation/pages/attendance_page.dart';
import '../../features/events/presentation/pages/events_page.dart';
import '../../features/giving/presentation/pages/giving_page.dart';
import '../../features/home/presentation/pages/home_page.dart';
import '../../features/profile/presentation/pages/profile_page.dart';
import '../../shared/widgets/church_bottom_navigation.dart';

class AppShell extends StatefulWidget {
  const AppShell({super.key});

  @override
  State<AppShell> createState() => _AppShellState();
}

class _AppShellState extends State<AppShell> {
  int selectedIndex = 0;

  List<Widget> get _pages => [
    HomePage(
      onOpenEvents: () => _onItemTapped(1),
      onOpenGiving: () => _onItemTapped(2),
      onOpenCheckIn: () => _onItemTapped(3),
      onOpenProfile: () => _onItemTapped(4),
    ),
    const EventsPage(),
    const GivingPage(),
    const AttendancePage(),
    const ProfilePage(),
  ];

  void _onItemTapped(int index) {
    setState(() {
      selectedIndex = index;
    });
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: IndexedStack(index: selectedIndex, children: _pages),
      floatingActionButton: FloatingActionButton(
        onPressed: () => _onItemTapped(2),
        tooltip: 'Giving',
        backgroundColor: AppColors.primaryBlue,
        foregroundColor: Colors.white,
        shape: const CircleBorder(),
        child: const Icon(Icons.volunteer_activism_outlined),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: ChurchBottomNavigation(
        selectedIndex: selectedIndex,
        onItemSelected: _onItemTapped,
      ),
    );
  }
}
