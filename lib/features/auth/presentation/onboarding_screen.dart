import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/widgets/glow_button.dart';
import '../../../core/widgets/neon_text.dart';
import 'login_screen.dart';

class OnboardingScreen extends StatefulWidget {
  const OnboardingScreen({super.key});

  @override
  State<OnboardingScreen> createState() => _OnboardingScreenState();
}

class _OnboardingScreenState extends State<OnboardingScreen> {
  final PageController _controller = PageController();
  int _currentPage = 0;
  String? _selectedGoal;

  final List<_OnboardingPage> _pages = [
    _OnboardingPage(
      icon: Icons.auto_awesome_rounded,
      iconColor: AppColors.neonBlue,
      title: 'Meet Nova',
      subtitle: 'Your AI Fitness Coach',
      description:
          'Nova is a free AI assistant that generates personalized workout plans, meal strategies, and real-time coaching — all powered by cutting-edge AI.',
    ),
    _OnboardingPage(
      icon: Icons.analytics_rounded,
      iconColor: AppColors.neonPurple,
      title: 'Track Everything',
      subtitle: 'Data-Driven Results',
      description:
          'Monitor calories, sleep, water intake, body metrics, and workout history. Watch your transformation unfold with stunning visual analytics.',
    ),
    _OnboardingPage(
      icon: Icons.emoji_events_rounded,
      iconColor: AppColors.neonCyan,
      title: 'Level Up',
      subtitle: 'Gamified Fitness',
      description:
          'Earn XP, unlock badges, complete daily challenges, and compete on global leaderboards. Fitness has never felt this rewarding.',
    ),
  ];

  final List<Map<String, dynamic>> _goals = [
    {'label': 'Muscle Gain', 'icon': Icons.fitness_center_rounded, 'color': AppColors.neonBlue},
    {'label': 'Weight Loss', 'icon': Icons.trending_down_rounded, 'color': AppColors.neonCyan},
    {'label': 'Strength', 'icon': Icons.bolt_rounded, 'color': AppColors.neonPurple},
    {'label': 'Endurance', 'icon': Icons.directions_run_rounded, 'color': AppColors.neonGreen},
    {'label': 'Bulking', 'icon': Icons.add_circle_rounded, 'color': AppColors.neonOrange},
    {'label': 'Cutting', 'icon': Icons.remove_circle_rounded, 'color': AppColors.neonPink},
  ];

  void _nextPage() {
    if (_currentPage < 3) {
      _controller.nextPage(
        duration: 400.ms,
        curve: Curves.easeInOut,
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      body: SafeArea(
        child: Column(
          children: [
            // Skip button
            Align(
              alignment: Alignment.topRight,
              child: TextButton(
                onPressed: () => _goToLogin(),
                child: const Text(
                  'Skip',
                  style: TextStyle(
                    color: AppColors.textSecondary,
                    fontSize: 14,
                  ),
                ),
              ),
            ),

            // Pages
            Expanded(
              child: PageView(
                controller: _controller,
                onPageChanged: (i) => setState(() => _currentPage = i),
                children: [
                  ..._pages.map((p) => _buildInfoPage(p)),
                  _buildGoalPage(),
                ],
              ),
            ),

            // Dots + button
            Padding(
              padding: const EdgeInsets.fromLTRB(24, 0, 24, 32),
              child: Column(
                children: [
                  // Dots
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: List.generate(4, (i) {
                      final active = i == _currentPage;
                      return AnimatedContainer(
                        duration: 300.ms,
                        margin: const EdgeInsets.symmetric(horizontal: 4),
                        width: active ? 24 : 8,
                        height: 8,
                        decoration: BoxDecoration(
                          borderRadius: BorderRadius.circular(4),
                          color: active
                              ? AppColors.neonBlue
                              : AppColors.border,
                          boxShadow: active
                              ? [
                                  BoxShadow(
                                    color: AppColors.neonBlue.withOpacity(0.5),
                                    blurRadius: 8,
                                  )
                                ]
                              : null,
                        ),
                      );
                    }),
                  ),
                  const SizedBox(height: 24),

                  // Button
                  GlowButton(
                    text: _currentPage < 3
                        ? 'Continue'
                        : 'Start My Journey',
                    icon: _currentPage < 3
                        ? Icons.arrow_forward_rounded
                        : Icons.rocket_launch_rounded,
                    onTap: _currentPage < 3
                        ? _nextPage
                        : () {
                            if (_selectedGoal != null) _goToLogin();
                          },
                    color: _currentPage == 3 && _selectedGoal == null
                        ? AppColors.textMuted
                        : AppColors.neonBlue,
                  ),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildInfoPage(_OnboardingPage page) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 32),
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          // Icon with glow
          Container(
            width: 110,
            height: 110,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: page.iconColor.withOpacity(0.1),
              border: Border.all(
                color: page.iconColor.withOpacity(0.3),
                width: 1.5,
              ),
              boxShadow: [
                BoxShadow(
                  color: page.iconColor.withOpacity(0.2),
                  blurRadius: 30,
                  spreadRadius: 5,
                ),
              ],
            ),
            child: Icon(page.icon, color: page.iconColor, size: 52),
          )
              .animate()
              .scale(
                begin: const Offset(0.5, 0.5),
                duration: 500.ms,
                curve: Curves.elasticOut,
              )
              .fadeIn(duration: 400.ms),

          const SizedBox(height: 40),

          NeonText(
            page.title,
            fontSize: 32,
            color: page.iconColor,
          ).animate().fadeIn(delay: 200.ms).slideY(begin: 0.2, end: 0),

          const SizedBox(height: 8),

          Text(
            page.subtitle,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 16,
              color: AppColors.textSecondary,
              fontWeight: FontWeight.w500,
            ),
          ).animate().fadeIn(delay: 300.ms),

          const SizedBox(height: 20),

          Text(
            page.description,
            textAlign: TextAlign.center,
            style: const TextStyle(
              fontSize: 14,
              color: AppColors.textMuted,
              height: 1.7,
            ),
          ).animate().fadeIn(delay: 400.ms),
        ],
      ),
    );
  }

  Widget _buildGoalPage() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 24),
      child: Column(
        children: [
          const SizedBox(height: 20),
          const NeonText(
            'Choose Your Goal',
            fontSize: 28,
            color: AppColors.neonPurple,
          ).animate().fadeIn().slideY(begin: 0.2, end: 0),

          const SizedBox(height: 8),

          const Text(
            'Nova will build your personalized plan',
            style: TextStyle(
              color: AppColors.textSecondary,
              fontSize: 14,
            ),
          ).animate().fadeIn(delay: 200.ms),

          const SizedBox(height: 32),

          Expanded(
            child: GridView.builder(
              gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
                crossAxisCount: 2,
                crossAxisSpacing: 12,
                mainAxisSpacing: 12,
                childAspectRatio: 1.3,
              ),
              itemCount: _goals.length,
              itemBuilder: (context, i) {
                final goal = _goals[i];
                final selected = _selectedGoal == goal['label'];
                return GestureDetector(
                  onTap: () => setState(() => _selectedGoal = goal['label']),
                  child: AnimatedContainer(
                    duration: 200.ms,
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(AppSizes.radiusLg),
                      color: selected
                          ? (goal['color'] as Color).withOpacity(0.15)
                          : AppColors.card,
                      border: Border.all(
                        color: selected
                            ? goal['color'] as Color
                            : AppColors.border,
                        width: selected ? 1.5 : 1,
                      ),
                      boxShadow: selected
                          ? [
                              BoxShadow(
                                color: (goal['color'] as Color).withOpacity(0.3),
                                blurRadius: 16,
                              )
                            ]
                          : null,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Icon(
                          goal['icon'] as IconData,
                          color: selected
                              ? goal['color'] as Color
                              : AppColors.textSecondary,
                          size: 30,
                        ),
                        const SizedBox(height: 8),
                        Text(
                          goal['label'] as String,
                          style: TextStyle(
                            color: selected
                                ? goal['color'] as Color
                                : AppColors.textSecondary,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                  ),
                )
                    .animate()
                    .fadeIn(delay: (100 * i).ms)
                    .scale(
                      begin: const Offset(0.8, 0.8),
                      delay: (100 * i).ms,
                      duration: 400.ms,
                      curve: Curves.easeOut,
                    );
              },
            ),
          ),
        ],
      ),
    );
  }

  void _goToLogin() {
    Navigator.of(context).pushReplacement(
      PageRouteBuilder(
        pageBuilder: (_, __, ___) => const LoginScreen(),
        transitionsBuilder: (_, anim, __, child) =>
            FadeTransition(opacity: anim, child: child),
        transitionDuration: const Duration(milliseconds: 500),
      ),
    );
  }
}

class _OnboardingPage {
  final IconData icon;
  final Color iconColor;
  final String title;
  final String subtitle;
  final String description;

  _OnboardingPage({
    required this.icon,
    required this.iconColor,
    required this.title,
    required this.subtitle,
    required this.description,
  });
}