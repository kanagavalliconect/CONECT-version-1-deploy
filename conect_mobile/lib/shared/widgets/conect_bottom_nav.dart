import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';

class ConectBottomNav extends StatelessWidget {
  final int currentIndex;
  final ValueChanged<int> onTap;

  const ConectBottomNav(
      {super.key, required this.currentIndex, required this.onTap});

  @override
  Widget build(BuildContext context) {
    return BottomNavigationBar(
      currentIndex: currentIndex,
      onTap: onTap,
      type: BottomNavigationBarType.fixed,
      backgroundColor: Colors.white,
      selectedItemColor: AppColors.primary,
      unselectedItemColor: AppColors.textSecondary,
      selectedFontSize: 11,
      unselectedFontSize: 11,
      items: const [
        BottomNavigationBarItem(icon: Icon(Icons.dynamic_feed), label: 'Feeds'),
        BottomNavigationBarItem(
            icon: Icon(Icons.work_outline), label: 'Careers'),
        BottomNavigationBarItem(icon: Icon(Icons.school), label: 'My Campus'),
        BottomNavigationBarItem(icon: Icon(Icons.event_note), label: 'Events'),
        BottomNavigationBarItem(
            icon: Icon(Icons.sports_esports), label: 'Games'),
      ],
    );
  }
}
