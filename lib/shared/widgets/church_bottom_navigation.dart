import 'package:flutter/material.dart';
import '../../../../core/theme/app_colors.dart';

class ChurchBottomNavigation extends StatelessWidget {
  const ChurchBottomNavigation({
    super.key,
    required this.selectedIndex,
    required this.onItemSelected,
  });

  final int selectedIndex;
  final ValueChanged<int> onItemSelected;

  @override
  Widget build(BuildContext context) {
    return BottomAppBar(
      color: AppColors.surface,
      surfaceTintColor: Colors.transparent,
      elevation: 12,
      shape: const CircularNotchedRectangle(),
      notchMargin: 8.0,
      child: SizedBox(
        height: 72.0,
        child: Row(
          children: [
            Expanded(
              child: _NavigationItem(
                label: 'Home',
                icon: Icons.home_outlined,
                isSelected: selectedIndex == 0,
                onTapped: () => onItemSelected(0),
              ),
            ),
            Expanded(
              child: _NavigationItem(
                label: 'Events',
                icon: Icons.people_outline,
                isSelected: selectedIndex == 1,
                onTapped: () => onItemSelected(1),
              ),
            ),
            const SizedBox(width: 64.0),
            Expanded(
              child: _NavigationItem(
                label: 'Check-in',
                icon: Icons.qr_code_scanner_outlined,
                isSelected: selectedIndex == 3,
                onTapped: () => onItemSelected(3),
              ),
            ),
            Expanded(
              child: _NavigationItem(
                label: 'Profile',
                icon: Icons.person_outline,
                isSelected: selectedIndex == 4,
                onTapped: () => onItemSelected(4),
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _NavigationItem extends StatelessWidget {
  const _NavigationItem({
    required this.label,
    required this.icon,
    required this.isSelected,
    required this.onTapped,
  });

  final String label;
  final IconData icon;
  final bool isSelected;
  final VoidCallback onTapped;

  @override
  Widget build(BuildContext context) {
    final color = isSelected ? AppColors.primaryBlue : AppColors.mutedText;

    return InkWell(
      onTap: onTapped,
      borderRadius: BorderRadius.circular(16.0),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Icon(icon, color: color),
          const SizedBox(height: 4.0),
          Text(
            label,
            style: TextStyle(
              color: color,
              fontSize: 11.0,
              fontWeight: isSelected ? FontWeight.w700 : FontWeight.w500,
            ),
          ),
        ],
      ),
    );
  }
}
