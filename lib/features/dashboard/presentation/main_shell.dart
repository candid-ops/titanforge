import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/constants/app_colors.dart';
import '../../ai_coach/presentation/ai_coach_screen.dart';
import '../../nutrition/presentation/nutrition_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../workout/presentation/workout_screen.dart';
import '../../gallery/presentation/gallery_screen.dart';
import 'dashboard_screen.dart';

class MainShell extends StatefulWidget {
  const MainShell({super.key});

  @override
  State<MainShell> createState() => _MainShellState();
}

class _MainShellState extends State<MainShell> {
  int _currentIndex = 0;

  final List<Widget> _screens = [
    const DashboardScreen(),
    const WorkoutScreen(),
    const AiCoachScreen(),    // Nova - index 2 (center)
    const NutritionScreen(),   // Nutrition - index 3
    const GalleryScreen(),
    const ProfileScreen(),
  ];

  final List<_NavItem> _navItems = [
    _NavItem(Icons.grid_view_rounded, 'Home', AppColors.neonBlue),
    _NavItem(Icons.fitness_center_rounded, 'Workout', AppColors.neonGreen),
    _NavItem(Icons.auto_awesome_rounded, 'Nova', AppColors.neonPurple),     // Center
    _NavItem(Icons.restaurant_menu_rounded, 'Nutrition', const Color(0xFFFF6600)), // Orange
    _NavItem(Icons.photo_library_rounded, 'Gallery', AppColors.neonPink),
    _NavItem(Icons.person_rounded, 'Profile', AppColors.neonCyan),
  ];

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: AnimatedSwitcher(
        duration: 250.ms,
        transitionBuilder: (child, anim) => FadeTransition(opacity: anim, child: child),
        child: KeyedSubtree(key: ValueKey(_currentIndex), child: _screens[_currentIndex]),
      ),
      bottomNavigationBar: _buildNavBar(),
    );
  }

  Widget _buildNavBar() {
    // Center index is 2 (Nova)
    final int centerIndex = 2;

    return Container(
      decoration: BoxDecoration(
        color: AppColors.surface,
        border: const Border(top: BorderSide(color: AppColors.border, width: 0.5)),
        boxShadow: [BoxShadow(color: Colors.black.withOpacity(0.3), blurRadius: 20, offset: const Offset(0, -4))],
      ),
      child: SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 8),
          child: Row(
            children: _navItems.asMap().entries.map((e) {
              final i = e.key;
              final item = e.value;
              final isSelected = i == _currentIndex;
              final isCenter = i == centerIndex; // Nova (index 2) is center

              if (isCenter) {
                return Expanded(
                  child: GestureDetector(
                    onTap: () => setState(() => _currentIndex = i),
                    child: Container(
                      margin: const EdgeInsets.symmetric(horizontal: 6),
                      height: 52,
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          colors: isSelected
                              ? [AppColors.neonPurple, AppColors.neonBlue]
                              : [AppColors.neonPurple.withOpacity(0.7), AppColors.neonBlue.withOpacity(0.7)],
                        ),
                        borderRadius: BorderRadius.circular(16),
                        boxShadow: [BoxShadow(color: AppColors.neonPurple.withOpacity(isSelected ? 0.5 : 0.2), blurRadius: isSelected ? 18 : 8)],
                      ),
                      child: Column(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          Icon(item.icon, color: Colors.black, size: 22),
                          const SizedBox(height: 2),
                          Text(item.label, style: const TextStyle(fontSize: 9, fontWeight: FontWeight.w800, color: Colors.black, letterSpacing: 0.3)),
                        ],
                      ),
                    ),
                  ),
                );
              }

              return Expanded(
                child: GestureDetector(
                  onTap: () => setState(() => _currentIndex = i),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      AnimatedContainer(
                        duration: 200.ms,
                        width: 40,
                        height: 36,
                        decoration: BoxDecoration(
                          color: isSelected ? item.color.withOpacity(0.15) : Colors.transparent,
                          borderRadius: BorderRadius.circular(10),
                        ),
                        child: Icon(item.icon, color: isSelected ? item.color : AppColors.textMuted, size: 20),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        item.label,
                        style: TextStyle(
                          fontSize: 9,
                          color: isSelected ? item.color : AppColors.textMuted,
                          fontWeight: isSelected ? FontWeight.w700 : FontWeight.w400,
                        ),
                      ),
                    ],
                  ),
                ),
              );
            }).toList(),
          ),
        ),
      ),
    ).animate().slideY(begin: 1, end: 0, duration: 400.ms, delay: 200.ms);
  }
}

class _NavItem {
  final IconData icon;
  final String label;
  final Color color;
  _NavItem(this.icon, this.label, this.color);
}