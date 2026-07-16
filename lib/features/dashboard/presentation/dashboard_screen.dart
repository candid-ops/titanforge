import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_animate/flutter_animate.dart';
import '../../ai_coach/presentation/ai_coach_screen.dart';
import '../../workout/presentation/workout_screen.dart';
import '../../nutrition/presentation/nutrition_screen.dart';
import '../../profile/presentation/profile_screen.dart';
import '../../body_analysis/presentation/body_analysis_screen.dart';
import '../../../premium/presentation/premium_screen.dart';
import '../providers/dashboard_provider.dart';
import '../../../services/meal_storage_service.dart';

class DashboardScreen extends ConsumerStatefulWidget {
  const DashboardScreen({super.key});

  @override
  ConsumerState<DashboardScreen> createState() => _DashboardScreenState();
}

class _DashboardScreenState extends ConsumerState<DashboardScreen>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  late AnimationController _greetingController;
  late AnimationController _floatController;
  late Animation<double> _floatAnimation;
  
  // Local state for nutrition data
  int _totalCalories = 0;
  int _calorieGoal = 2000;
  int _protein = 0;
  int _carbs = 0;
  int _fat = 0;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _greetingController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 800),
    )..forward();

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: 0, end: -8).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );
    
    // Load nutrition data
    _loadAllData();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    _greetingController.dispose();
    _floatController.dispose();
    super.dispose();
  }

  // Refresh when app comes back to foreground
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed) {
      _loadAllData();
    }
  }

  // Refresh when screen comes back into view
  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _loadAllData();
  }

  // Load all data
  Future<void> _loadAllData() async {
    await _loadNutritionData();
    await _refreshDashboard();
  }

  // Load nutrition data from MealStorageService
  Future<void> _loadNutritionData() async {
    final totals = await MealStorageService.loadTotals();
    final goal = await MealStorageService.loadCalorieGoal();
    if (mounted) {
      setState(() {
        _totalCalories = totals['calories'] ?? 0;
        _calorieGoal = goal;
        _protein = totals['protein'] ?? 0;
        _carbs = totals['carbs'] ?? 0;
        _fat = totals['fat'] ?? 0;
      });
    }
  }

  // Refresh dashboard provider
  Future<void> _refreshDashboard() async {
    await ref.read(dashboardProvider.notifier).refreshDashboard();
    if (mounted) {
      setState(() {});
    }
  }

  @override
  Widget build(BuildContext context) {
    final stats = ref.watch(dashboardProvider);
    final screenWidth = MediaQuery.of(context).size.width;
    final isPremium = stats.isPremium;
    
    // Calculate calorie progress
    final double calorieProgress = _calorieGoal > 0 ? _totalCalories / _calorieGoal : 0.0;
    
    // 👇 XP PROGRESS - Changed from 5000 to 700
    const int xpPerLevel = 700;
    final int currentLevelXp = stats.xpPoints % xpPerLevel;
    final double xpProgress = currentLevelXp / xpPerLevel;

    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: CustomScrollView(
        physics: const BouncingScrollPhysics(),
        slivers: [
          // ========== HERO SECTION WITH PARALLAX ==========
          SliverAppBar(
            expandedHeight: 340,
            pinned: true,
            backgroundColor: Colors.transparent,
            elevation: 0,
            flexibleSpace: FlexibleSpaceBar(
              background: Stack(
                fit: StackFit.expand,
                children: [
                  // Background Image with Parallax effect
                  Image.network(
                    'https://images.unsplash.com/photo-1534438327276-14e5300c3a48?w=800',
                    fit: BoxFit.cover,
                  ),
                  // Gradient Overlay
                  Container(
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          Colors.transparent,
                          const Color(0xFF0A0A0F).withOpacity(0.3),
                          const Color(0xFF0A0A0F).withOpacity(0.95),
                        ],
                        stops: const [0.3, 0.6, 1.0],
                      ),
                    ),
                  ),
                  // Animated Glow Effect
                  Positioned(
                    top: -50,
                    right: -50,
                    child: Container(
                      width: 200,
                      height: 200,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: RadialGradient(
                          colors: [
                            const Color(0xFFF59E0B).withOpacity(0.3),
                            Colors.transparent,
                          ],
                        ),
                      ),
                    ).animate(onPlay: (c) => c.repeat(reverse: true))
                      .scale(
                        begin: const Offset(0.8, 0.8),
                        end: const Offset(1.2, 1.2),
                        duration: 3000.ms,
                        curve: Curves.easeInOut,
                      ),
                  ),
                  // Content
                  Positioned(
                    bottom: 20,
                    left: 20,
                    right: 20,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        // Greeting with animation
                        FadeTransition(
                          opacity: _greetingController,
                          child: SlideTransition(
                            position: Tween<Offset>(
                              begin: const Offset(0, 0.3),
                              end: Offset.zero,
                            ).animate(CurvedAnimation(
                              parent: _greetingController,
                              curve: Curves.easeOutCubic,
                            )),
                            child: Text(
                              _getGreeting(),
                              style: TextStyle(
                                color: Colors.white.withOpacity(0.8),
                                fontSize: 14,
                                letterSpacing: 2,
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 8),
                        // Animated Name
                        ScaleTransition(
                          scale: Tween<double>(begin: 0.9, end: 1).animate(
                            CurvedAnimation(
                              parent: _greetingController,
                              curve: Curves.easeOutCubic,
                            ),
                          ),
                          child: const Text(
                            'READY TO TRANSFORM',
                            style: TextStyle(
                              color: Colors.white,
                              fontSize: 28,
                              fontWeight: FontWeight.bold,
                              letterSpacing: 1.5,
                              shadows: [
                                Shadow(
                                  blurRadius: 20,
                                  color: Color(0xFFF59E0B),
                                  offset: Offset(0, 2),
                                ),
                              ],
                            ),
                          ),
                        ),
                        const SizedBox(height: 12),
                        // Badges Row
                        Row(
                          children: [
                            _buildAnimatedBadge(
                              stats.fitnessGoal.toUpperCase(),
                              const Color(0xFFF59E0B),
                            ),
                            const SizedBox(width: 12),
                            if (!isPremium)
                              _buildAnimatedBadge(
                                'UPGRADE',
                                const Color(0xFFEF4444),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const PremiumScreen(),
                                  ),
                                ),
                                icon: Icons.star,
                              ),
                            if (isPremium)
                              _buildAnimatedBadge(
                                'PREMIUM',
                                const Color(0xFF10B981),
                                onTap: () => Navigator.push(
                                  context,
                                  MaterialPageRoute(
                                    builder: (_) => const PremiumScreen(),
                                  ),
                                ),
                                icon: Icons.verified,
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ========== STATS CARDS WITH 3D EFFECT ==========
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 20, 16, 0),
              child: Row(
                children: [
                  _buildNeonStatCard(
                    '$_totalCalories',
                    'CALORIES',
                    '$_calorieGoal',
                    calorieProgress,
                    const Color(0xFFF59E0B),
                    Icons.local_fire_department,
                  ),
                  const SizedBox(width: 12),
                  _buildNeonStatCard(
                    '${stats.waterGlasses}',
                    'WATER',
                    '${stats.waterGoal}',
                    stats.waterProgress,
                    const Color(0xFF06B6D4),
                    Icons.water_drop,
                    onTap: () => ref.read(dashboardProvider.notifier).addWater(),
                  ),
                  const SizedBox(width: 12),
                  _buildNeonStatPill(
                    '${stats.workoutStreak}',
                    'STREAK',
                    const Color(0xFF8B5CF6),
                    Icons.local_fire_department,
                  ),
                ],
              ),
            ),
          ),

          // ========== TODAY'S WORKOUT - GLASS CARD ==========
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: GestureDetector(
                onTap: () => Navigator.push(
                  context,
                  MaterialPageRoute(builder: (_) => const WorkoutScreen()),
                ),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        const Color(0xFF1E1E2E),
                        const Color(0xFF14141F),
                      ],
                    ),
                    border: Border.all(
                      color: const Color(0xFFF59E0B).withOpacity(0.2),
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Stack(
                      children: [
                        Image.network(
                          'https://images.unsplash.com/photo-1571019613454-1cb2f99b2d8b?w=600',
                          height: 200,
                          width: screenWidth - 32,
                          fit: BoxFit.cover,
                        ),
                        Container(
                          height: 200,
                          width: screenWidth - 32,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerLeft,
                              end: Alignment.centerRight,
                              colors: [
                                const Color(0xFF0A0A0F).withOpacity(0.85),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                        Positioned(
                          left: 20,
                          bottom: 20,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              const Text(
                                'TODAY\'S MISSION',
                                style: TextStyle(
                                  color: Color(0xFFF59E0B),
                                  fontSize: 11,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 2,
                                ),
                              ),
                              const SizedBox(height: 6),
                              const Text(
                                'Upper Body\nStrength',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 24,
                                  fontWeight: FontWeight.bold,
                                  height: 1.2,
                                ),
                              ),
                              const SizedBox(height: 16),
                              Container(
                                padding: const EdgeInsets.symmetric(
                                  horizontal: 20,
                                  vertical: 10,
                                ),
                                decoration: BoxDecoration(
                                  gradient: const LinearGradient(
                                    colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
                                  ),
                                  borderRadius: BorderRadius.circular(30),
                                ),
                                child: Row(
                                  mainAxisSize: MainAxisSize.min,
                                  children: [
                                    const Text(
                                      'START',
                                      style: TextStyle(
                                        color: Colors.white,
                                        fontSize: 13,
                                        fontWeight: FontWeight.bold,
                                        letterSpacing: 1,
                                      ),
                                    ),
                                    const SizedBox(width: 8),
                                    Icon(
                                      Icons.arrow_forward_rounded,
                                      color: Colors.white,
                                      size: 16,
                                    ),
                                  ],
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ).animate().fadeIn(duration: 500.ms).slideY(begin: 0.1, end: 0),
              ),
            ),
          ),

          // ========== QUICK ACTIONS - MODERN ==========
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(
                    child: _buildModernAction(
                      'WORKOUTS',
                      Icons.fitness_center,
                      const Color(0xFFF59E0B),
                      () => _navigateTo(context, 'workout'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildModernAction(
                      'NUTRITION',
                      Icons.restaurant,
                      const Color(0xFF10B981),
                      () => _navigateTo(context, 'meals'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildModernAction(
                      'BODY SCAN',
                      Icons.analytics,
                      const Color(0xFF8B5CF6),
                      () => _navigateTo(context, 'body_analysis'),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: _buildModernAction(
                      isPremium ? 'PREMIUM' : 'UPGRADE',
                      isPremium ? Icons.verified : Icons.star,
                      isPremium ? const Color(0xFF10B981) : const Color(0xFFEF4444),
                      () => Navigator.push(
                        context,
                        MaterialPageRoute(builder: (_) => const PremiumScreen()),
                      ),
                    ),
                  ),
                ],
              ),
            ),
          ),

          // ========== XP PROGRESS - GLASS CARD ==========
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(16),
              child: Container(
                padding: const EdgeInsets.all(20),
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    begin: Alignment.topLeft,
                    end: Alignment.bottomRight,
                    colors: [
                      const Color(0xFF1E1E2E),
                      const Color(0xFF14141F),
                    ],
                  ),
                  borderRadius: BorderRadius.circular(24),
                  border: Border.all(
                    color: const Color(0xFFF59E0B).withOpacity(0.15),
                  ),
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        const Text(
                          'LEVEL PROGRESS',
                          style: TextStyle(
                            color: Colors.white54,
                            fontSize: 11,
                            letterSpacing: 2,
                          ),
                        ),
                        Container(
                          padding: const EdgeInsets.symmetric(
                            horizontal: 12,
                            vertical: 6,
                          ),
                          decoration: BoxDecoration(
                            gradient: const LinearGradient(
                              colors: [Color(0xFFF59E0B), Color(0xFFEF4444)],
                            ),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Text(
                            'LEVEL ${(stats.xpPoints / xpPerLevel).floor() + 1}',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 11,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 16),
                    ClipRRect(
                      borderRadius: BorderRadius.circular(10),
                      child: LinearProgressIndicator(
                        value: xpProgress.clamp(0.0, 1.0),
                        backgroundColor: Colors.white10,
                        color: const Color(0xFFF59E0B),
                        minHeight: 10,
                      ),
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(
                          '$currentLevelXp / $xpPerLevel XP',
                          style: const TextStyle(
                            color: Colors.white54,
                            fontSize: 12,
                          ),
                        ),
                        Text(
                          '${(xpProgress * 100).toInt()}%',
                          style: const TextStyle(
                            color: Color(0xFFF59E0B),
                            fontSize: 12,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),

          // ========== FITNESS SCORE + BMI - ANIMATED ==========
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: Row(
                children: [
                  Expanded(child: _buildAnimatedScoreCard(stats.dailyFitnessScore)),
                  const SizedBox(width: 12),
                  Expanded(child: _buildAnimatedBMICard(stats.bmi, stats.bmiCategory)),
                ],
              ),
            ),
          ),

          // ========== MEAL OF THE DAY ==========
          SliverToBoxAdapter(
            child: GestureDetector(
              onTap: () => _navigateTo(context, 'nutrition'),
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 0),
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(28),
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        const Color(0xFF1E1E2E),
                        const Color(0xFF14141F),
                      ],
                    ),
                  ),
                  child: ClipRRect(
                    borderRadius: BorderRadius.circular(28),
                    child: Stack(
                      children: [
                        Image.network(
                          'https://images.unsplash.com/photo-1546069901-ba9599a7e63c?w=600',
                          height: 150,
                          width: screenWidth - 32,
                          fit: BoxFit.cover,
                        ),
                        Container(
                          height: 150,
                          width: screenWidth - 32,
                          decoration: BoxDecoration(
                            gradient: LinearGradient(
                              begin: Alignment.centerRight,
                              end: Alignment.centerLeft,
                              colors: [
                                const Color(0xFF0A0A0F).withOpacity(0.9),
                                Colors.transparent,
                              ],
                            ),
                          ),
                        ),
                        const Positioned(
                          right: 20,
                          bottom: 20,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              Text(
                                'NEXT MEAL',
                                style: TextStyle(
                                  color: Color(0xFF10B981),
                                  fontSize: 10,
                                  fontWeight: FontWeight.bold,
                                  letterSpacing: 2,
                                ),
                              ),
                              SizedBox(height: 6),
                              Text(
                                'Grilled Chicken Bowl',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontSize: 16,
                                  fontWeight: FontWeight.bold,
                                ),
                              ),
                              SizedBox(height: 4),
                              Text(
                                '650 cal · 45g protein',
                                style: TextStyle(
                                  color: Colors.white70,
                                  fontSize: 12,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ),
          ),

          // ========== AI COACH - NEON BANNER ==========
          SliverToBoxAdapter(
            child: GestureDetector(
              onTap: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const AiCoachScreen()),
              ),
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [
                        const Color(0xFF1E1E2E),
                        const Color(0xFF14141F),
                      ],
                    ),
                    borderRadius: BorderRadius.circular(24),
                    border: Border.all(
                      color: const Color(0xFF06B6D4).withOpacity(0.3),
                    ),
                  ),
                  child: Row(
                    children: [
                      Container(
                        width: 60,
                        height: 60,
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          gradient: const LinearGradient(
                            colors: [Color(0xFF06B6D4), Color(0xFF8B5CF6)],
                          ),
                          boxShadow: [
                            BoxShadow(
                              color: const Color(0xFF06B6D4).withOpacity(0.5),
                              blurRadius: 20,
                            ),
                          ],
                        ),
                        child: const Icon(
                          Icons.auto_awesome,
                          color: Colors.white,
                          size: 28,
                        ),
                      ),
                      const SizedBox(width: 16),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            const Text(
                              'NOVA AI COACH',
                              style: TextStyle(
                                color: Color(0xFF06B6D4),
                                fontSize: 11,
                                fontWeight: FontWeight.bold,
                                letterSpacing: 2,
                              ),
                            ),
                            const SizedBox(height: 4),
                            Text(
                              stats.aiTip,
                              style: const TextStyle(
                                color: Colors.white70,
                                fontSize: 13,
                              ),
                            ),
                          ],
                        ),
                      ),
                      Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: const Color(0xFF06B6D4).withOpacity(0.1),
                          borderRadius: BorderRadius.circular(40),
                          border: Border.all(
                            color: const Color(0xFF06B6D4).withOpacity(0.3),
                          ),
                        ),
                        child: const Icon(
                          Icons.chevron_right,
                          color: Color(0xFF06B6D4),
                          size: 20,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),

          const SliverToBoxAdapter(child: SizedBox(height: 30)),
        ],
      ),
    );
  }

  // ========== MODERN ACTION BUTTON ==========
  Widget _buildModernAction(String label, IconData icon, Color color, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1E1E2E),
              const Color(0xFF14141F),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.2)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 26),
            const SizedBox(height: 8),
            Text(
              label,
              style: TextStyle(
                color: Colors.white70,
                fontSize: 11,
                fontWeight: FontWeight.w600,
                letterSpacing: 0.5,
              ),
            ),
          ],
        ),
      ),
    ).animate().fadeIn(duration: 400.ms).scale(
      begin: const Offset(0.95, 0.95),
      end: const Offset(1, 1),
    );
  }

  // ========== NEON STAT CARD ==========
  Widget _buildNeonStatCard(String value, String label, String target, double progress, Color color, IconData icon, {VoidCallback? onTap}) {
    return Expanded(
      child: GestureDetector(
        onTap: onTap,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 200),
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF1E1E2E),
                const Color(0xFF14141F),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  Text(
                    label,
                    style: TextStyle(
                      color: Colors.white.withOpacity(0.5),
                      fontSize: 10,
                      letterSpacing: 1.5,
                    ),
                  ),
                  if (onTap != null)
                    Container(
                      padding: const EdgeInsets.all(4),
                      decoration: BoxDecoration(
                        color: color.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Icon(Icons.add, color: color, size: 14),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              Text(
                value,
                style: TextStyle(
                  color: color,
                  fontSize: 28,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(color: color.withOpacity(0.5), blurRadius: 10),
                  ],
                ),
              ),
              Text(
                target,
                style: const TextStyle(
                  color: Colors.white38,
                  fontSize: 11,
                ),
              ),
              const SizedBox(height: 10),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: progress.clamp(0.0, 1.0),
                  backgroundColor: Colors.white10,
                  color: color,
                  minHeight: 4,
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  // ========== NEON STAT PILL ==========
  Widget _buildNeonStatPill(String value, String label, Color color, IconData icon) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 14),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: [
              const Color(0xFF1E1E2E),
              const Color(0xFF14141F),
            ],
          ),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 24),
            const SizedBox(height: 6),
            Text(
              value,
              style: TextStyle(
                color: color,
                fontSize: 28,
                fontWeight: FontWeight.bold,
                shadows: [
                  Shadow(color: color.withOpacity(0.5), blurRadius: 10),
                ],
              ),
            ),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white54,
                fontSize: 10,
                letterSpacing: 1.5,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========== ANIMATED BADGE ==========
  Widget _buildAnimatedBadge(String text, Color color, {VoidCallback? onTap, IconData? icon}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
        decoration: BoxDecoration(
          color: color.withOpacity(0.2),
          borderRadius: BorderRadius.circular(20),
          border: Border.all(color: color.withOpacity(0.5)),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            if (icon != null) Icon(icon, color: color, size: 12),
            if (icon != null) const SizedBox(width: 6),
            Text(
              text,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.bold,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    );
  }

  // ========== ANIMATED SCORE CARD ==========
  Widget _buildAnimatedScoreCard(int score) {
    final color = score >= 80 ? const Color(0xFF10B981) : score >= 50 ? const Color(0xFFF59E0B) : const Color(0xFFEF4444);
    
    return TweenAnimationBuilder<int>(
      tween: IntTween(begin: 0, end: score),
      duration: const Duration(seconds: 1),
      builder: (context, value, child) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF1E1E2E),
                const Color(0xFF14141F),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              const Text(
                'FITNESS SCORE',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                '$value',
                style: TextStyle(
                  color: color,
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(color: color.withOpacity(0.5), blurRadius: 15),
                  ],
                ),
              ),
              const SizedBox(height: 8),
              ClipRRect(
                borderRadius: BorderRadius.circular(6),
                child: LinearProgressIndicator(
                  value: value / 100,
                  backgroundColor: Colors.white10,
                  color: color,
                  minHeight: 4,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ========== ANIMATED BMI CARD ==========
  Widget _buildAnimatedBMICard(double bmi, String category) {
    Color color;
    if (bmi < 18.5) {
      color = const Color(0xFF06B6D4);
    } else if (bmi < 25) color = const Color(0xFF10B981);
    else if (bmi < 30) color = const Color(0xFFF59E0B);
    else color = const Color(0xFFEF4444);

    return TweenAnimationBuilder<double>(
      tween: Tween<double>(begin: 0, end: bmi),
      duration: const Duration(seconds: 1),
      builder: (context, value, child) {
        return Container(
          padding: const EdgeInsets.all(16),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [
                const Color(0xFF1E1E2E),
                const Color(0xFF14141F),
              ],
            ),
            borderRadius: BorderRadius.circular(20),
            border: Border.all(color: color.withOpacity(0.3)),
          ),
          child: Column(
            children: [
              const Text(
                'BMI',
                style: TextStyle(
                  color: Colors.white54,
                  fontSize: 10,
                  letterSpacing: 1.5,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                value.toStringAsFixed(1),
                style: TextStyle(
                  color: color,
                  fontSize: 36,
                  fontWeight: FontWeight.bold,
                  shadows: [
                    Shadow(color: color.withOpacity(0.5), blurRadius: 15),
                  ],
                ),
              ),
              const SizedBox(height: 4),
              Text(
                category,
                style: const TextStyle(
                  color: Colors.white70,
                  fontSize: 11,
                ),
              ),
            ],
          ),
        );
      },
    );
  }

  // ========== NAVIGATION METHOD ==========
  void _navigateTo(BuildContext context, String screen) {
    switch (screen) {
      case 'workout':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const WorkoutScreen()),
        );
        break;
      case 'meals':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NutritionScreen()),
        );
        break;
      case 'body_analysis':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const BodyAnalysisScreen()),
        );
        break;
      case 'profile':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const ProfileScreen()),
        );
        break;
      case 'nutrition':
        Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const NutritionScreen()),
        );
        break;
      default:
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Opening $screen...')),
        );
    }
  }

  // ========== GREETING METHOD ==========
  String _getGreeting() {
    final hour = DateTime.now().hour;
    if (hour < 12) return 'RISE & GRIND';
    if (hour < 17) return 'KEEP PUSHING';
    return 'FIRE & FLOW';
  }
}