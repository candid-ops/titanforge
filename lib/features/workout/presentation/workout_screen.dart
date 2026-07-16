import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'workout_timer_screen.dart';
import '../../dashboard/providers/dashboard_provider.dart';
import '../../dashboard/presentation/main_shell.dart';

class WorkoutScreen extends ConsumerStatefulWidget {
  const WorkoutScreen({super.key});

  @override
  ConsumerState<WorkoutScreen> createState() => _WorkoutScreenState();
}

class _WorkoutScreenState extends ConsumerState<WorkoutScreen>
    with SingleTickerProviderStateMixin {
  late AnimationController _heroController;
  late Animation<double> _heroScale;
  late Animation<double> _fadeAnimation;
  
  int _selectedCategory = 0;
  int _expandedWorkoutId = -1;
  
  final List<String> _categories = ['ALL', 'PUSH', 'PULL', 'LEGS', 'CARDIO'];
  
  final List<WorkoutProgram> _workouts = [
    WorkoutProgram(
      id: 0,
      title: 'INFERNO PUSH',
      subtitle: 'Chest · Shoulders · Triceps',
      intensity: 'EXTREME',
      duration: '55 min',
      calories: '580',
      color: const Color(0xFFFF3B30),
      gradient: [const Color(0xFFFF3B30), const Color(0xFFFF9500)],
      emoji: '🔥',
      exercises: [
        Exercise('Barbell Bench Press', '4 x 8', '185 lbs', 'Primary'),
        Exercise('Incline Dumbbell', '3 x 10', '135 lbs', 'Secondary'),
        Exercise('Military Press', '4 x 8', '95 lbs', 'Primary'),
        Exercise('Lateral Raises', '3 x 15', '25 lbs', 'Accessory'),
        Exercise('Tricep Pushdown', '3 x 12', '65 lbs', 'Accessory'),
      ],
    ),
    WorkoutProgram(
      id: 1,
      title: 'VENOM PULL',
      subtitle: 'Back · Biceps · Rear Delts',
      intensity: 'INTENSE',
      duration: '60 min',
      calories: '520',
      color: const Color(0xFF5856D6),
      gradient: [const Color(0xFF5856D6), const Color(0xFFAF52DE)],
      emoji: '💀',
      exercises: [
        Exercise('Deadlift', '4 x 6', '275 lbs', 'Primary'),
        Exercise('Pull Ups', '4 x 10', 'BW', 'Primary'),
        Exercise('Barbell Rows', '3 x 10', '155 lbs', 'Secondary'),
        Exercise('Face Pulls', '3 x 15', '45 lbs', 'Accessory'),
        Exercise('Barbell Curls', '3 x 10', '75 lbs', 'Accessory'),
      ],
    ),
    WorkoutProgram(
      id: 2,
      title: 'THUNDER LEGS',
      subtitle: 'Quads · Hamstrings · Glutes',
      intensity: 'BRUTAL',
      duration: '65 min',
      calories: '620',
      color: const Color(0xFF34C759),
      gradient: [const Color(0xFF34C759), const Color(0xFF30B0C7)],
      emoji: '⚡',
      exercises: [
        Exercise('Barbell Squat', '5 x 5', '225 lbs', 'Primary'),
        Exercise('Romanian DL', '4 x 8', '185 lbs', 'Primary'),
        Exercise('Leg Press', '4 x 12', '405 lbs', 'Secondary'),
        Exercise('Walking Lunges', '3 x 12', '95 lbs', 'Accessory'),
        Exercise('Calf Raises', '4 x 20', '135 lbs', 'Accessory'),
      ],
    ),
    WorkoutProgram(
      id: 3,
      title: 'AFTERBURN',
      subtitle: 'Full Body · Fat Loss',
      intensity: 'CARDIO',
      duration: '35 min',
      calories: '450',
      color: const Color(0xFFFFCC00),
      gradient: [const Color(0xFFFFCC00), const Color(0xFFFF3B30)],
      emoji: '🏃',
      exercises: [
        Exercise('Burpees', '4 x 45s', 'BW', 'HIIT'),
        Exercise('Mountain Climbers', '4 x 45s', 'BW', 'HIIT'),
        Exercise('Jump Squats', '3 x 15', 'BW', 'Plyo'),
        Exercise('Box Jumps', '3 x 10', '24"', 'Plyo'),
        Exercise('Sprints', '6 x 100m', 'Max', 'Cardio'),
      ],
    ),
  ];

  @override
  void initState() {
    super.initState();
    _heroController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 600),
    );
    _heroScale = Tween<double>(begin: 0.8, end: 1.0).animate(
      CurvedAnimation(parent: _heroController, curve: Curves.elasticOut),
    );
    _fadeAnimation = Tween<double>(begin: 0, end: 1.0).animate(
      CurvedAnimation(parent: _heroController, curve: Curves.easeOut),
    );
    _heroController.forward();
  }

  @override
  void dispose() {
    _heroController.dispose();
    super.dispose();
  }

  void _showWorkoutStartedDialog(WorkoutProgram workout) {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(24),
          decoration: BoxDecoration(
            gradient: LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [workout.color.withOpacity(0.9), Colors.black],
            ),
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: workout.color, width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(
                workout.emoji,
                style: const TextStyle(fontSize: 48),
              ).animate().scale(duration: 500.ms, curve: Curves.elasticOut),
              const SizedBox(height: 16),
              Text(
                workout.title,
                style: const TextStyle(
                  color: Colors.white,
                  fontSize: 24,
                  fontWeight: FontWeight.bold,
                ),
              ),
              const SizedBox(height: 8),
              Text(
                'Workout Started! 🔥',
                style: TextStyle(
                  color: workout.color,
                  fontSize: 14,
                  fontWeight: FontWeight.w600,
                ),
              ),
              const SizedBox(height: 16),
              Text(
                'Follow along with the exercises.\nTrack your sets and rest between.',
                textAlign: TextAlign.center,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.7),
                  fontSize: 12,
                ),
              ),
              const SizedBox(height: 24),
              Row(
                children: [
                  Expanded(
                    child: OutlinedButton(
                      onPressed: () => Navigator.pop(context),
                      style: OutlinedButton.styleFrom(
                        side: BorderSide(color: Colors.white.withOpacity(0.3)),
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text('CANCEL', style: TextStyle(color: Colors.white70)),
                    ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: ElevatedButton(
                      onPressed: () async {
                        Navigator.pop(context);
                        // Wait for the result (new streak)
                        final result = await Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) => WorkoutTimerScreen(
                              workout: workout,
                            ),
                          ),
                        );
                        
                        // Only update the streak if we got a value back
                        if (result != null && result is int && mounted) {
                          // Update ONLY the streak (no full refresh)
                          ref.read(dashboardProvider.notifier).updateStreakOnly(result);
                          print('🔥 Streak updated to: $result');
                        }
                      },
                      style: ElevatedButton.styleFrom(
                        backgroundColor: workout.color,
                        shape: RoundedRectangleBorder(
                          borderRadius: BorderRadius.circular(16),
                        ),
                      ),
                      child: const Text('BEGIN', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                    ),
                  ),
                ],
              ),
            ],
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final filteredWorkouts = _selectedCategory == 0
        ? _workouts
        : _workouts.where((w) => w.title.contains(_categories[_selectedCategory].toUpperCase())).toList();

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            _buildHeroHeader(),
            _buildCategoryFilter(),
            Expanded(
              child: AnimatedBuilder(
                animation: _heroController,
                builder: (context, child) {
                  return Transform.scale(
                    scale: _heroScale.value,
                    child: Opacity(
                      opacity: _fadeAnimation.value,
                      child: ListView.builder(
                        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 16),
                        physics: const BouncingScrollPhysics(),
                        itemCount: filteredWorkouts.length,
                        itemBuilder: (context, index) {
                          return _buildWorkoutCard(filteredWorkouts[index], index);
                        },
                      ),
                    ),
                  );
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildHeroHeader() {
    return Container(
      height: 200,
      decoration: BoxDecoration(
        gradient: LinearGradient(
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
          colors: [
            const Color(0xFFFF3B30).withOpacity(0.3),
            const Color(0xFF5856D6).withOpacity(0.3),
            Colors.black,
          ],
        ),
      ),
      child: Stack(
        children: [
          ...List.generate(15, (index) {
            return Positioned(
              left: (index * 47) % 400 - 50,
              top: (index * 23) % 200,
              child: Container(
                width: 3,
                height: 3,
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.3),
                  borderRadius: BorderRadius.circular(1.5),
                ),
              ).animate().shimmer(duration: 2000.ms).then().fadeOut(duration: 2000.ms).then().fadeIn(duration: 2000.ms),
            );
          }),
          Positioned(
            top: 60,
            left: 20,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    GestureDetector(
                      onTap: () {
                        // ✅ Navigate to MainShell (main app with bottom nav)
                        Navigator.pushReplacement(
                          context,
                          MaterialPageRoute(builder: (_) => const MainShell()),
                        );
                      },
                      child: Container(
                        width: 40,
                        height: 40,
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.arrow_back, color: Colors.white),
                      ),
                    ),
                    const SizedBox(width: 16),
                    Text(
                      'WORKOUTS',
                      style: TextStyle(
                        fontSize: 28,
                        fontWeight: FontWeight.bold,
                        letterSpacing: 2,
                        foreground: Paint()
                          ..shader = const LinearGradient(
                            colors: [Color(0xFFFF3B30), Color(0xFF5856D6)],
                          ).createShader(const Rect.fromLTWH(0, 0, 200, 50)),
                      ),
                    ),
                  ],
                ).animate().fadeIn().slideX(begin: -0.2),
                const SizedBox(height: 8),
                Text(
                  'AI-powered training plans',
                  style: TextStyle(
                    fontSize: 14,
                    color: Colors.white.withOpacity(0.6),
                    letterSpacing: 1,
                  ),
                ).animate().fadeIn(delay: 200.ms),
              ],
            ),
          ),
          Positioned(
            bottom: 20,
            right: 20,
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.1),
                borderRadius: BorderRadius.circular(20),
                border: Border.all(color: Colors.orange.withOpacity(0.3)),
              ),
              child: const Row(
                children: [
                  Icon(Icons.local_fire_department, color: Colors.orange, size: 14),
                  SizedBox(width: 4),
                  Text(
                    '12 DAY STREAK',
                    style: TextStyle(fontSize: 10, color: Colors.white70, letterSpacing: 1),
                  ),
                ],
              ),
            ).animate().fadeIn(delay: 400.ms).slideX(begin: 0.2),
          ),
        ],
      ),
    );
  }

  Widget _buildCategoryFilter() {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 16),
      child: SizedBox(
        height: 45,
        child: ListView.builder(
          scrollDirection: Axis.horizontal,
          padding: const EdgeInsets.symmetric(horizontal: 16),
          itemCount: _categories.length,
          itemBuilder: (context, index) {
            final isSelected = _selectedCategory == index;
            return GestureDetector(
              onTap: () {
                setState(() {
                  _selectedCategory = index;
                });
              },
              child: AnimatedContainer(
                duration: 300.ms,
                margin: const EdgeInsets.only(right: 12),
                padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 10),
                decoration: BoxDecoration(
                  gradient: isSelected
                      ? const LinearGradient(
                          colors: [Color(0xFFFF3B30), Color(0xFF5856D6)],
                        )
                      : null,
                  color: isSelected ? null : Colors.white.withOpacity(0.05),
                  borderRadius: BorderRadius.circular(30),
                  border: Border.all(
                    color: isSelected ? Colors.transparent : Colors.white.withOpacity(0.1),
                  ),
                ),
                child: Text(
                  _categories[index],
                  style: TextStyle(
                    color: isSelected ? Colors.white : Colors.white60,
                    fontWeight: isSelected ? FontWeight.bold : FontWeight.normal,
                    fontSize: 13,
                  ),
                ),
              ).animate().fadeIn(delay: (index * 50).ms).slideY(begin: -0.2),
            );
          },
        ),
      ),
    );
  }

  Widget _buildWorkoutCard(WorkoutProgram workout, int index) {
    final isExpanded = _expandedWorkoutId == workout.id;
    
    return GestureDetector(
      onTap: () {
        setState(() {
          _expandedWorkoutId = isExpanded ? -1 : workout.id;
        });
      },
      child: AnimatedContainer(
        duration: 400.ms,
        curve: Curves.easeInOut,
        margin: const EdgeInsets.only(bottom: 20),
        decoration: BoxDecoration(
          gradient: LinearGradient(
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
            colors: isExpanded
                ? [workout.color.withOpacity(0.15), Colors.black.withOpacity(0.9)]
                : [Colors.white.withOpacity(0.05), Colors.black.withOpacity(0.7)],
          ),
          borderRadius: BorderRadius.circular(28),
          border: Border.all(
            color: isExpanded ? workout.color.withOpacity(0.5) : workout.color.withOpacity(0.2),
            width: isExpanded ? 1.5 : 1,
          ),
          boxShadow: isExpanded
              ? [
                  BoxShadow(
                    color: workout.color.withOpacity(0.3),
                    blurRadius: 20,
                    spreadRadius: 0,
                  ),
                ]
              : [],
        ),
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 60,
                    height: 60,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(colors: workout.gradient),
                      borderRadius: BorderRadius.circular(20),
                      boxShadow: [
                        BoxShadow(
                          color: workout.color.withOpacity(0.5),
                          blurRadius: 15,
                        ),
                      ],
                    ),
                    child: Center(
                      child: Text(workout.emoji, style: const TextStyle(fontSize: 28)),
                    ),
                  ).animate().scale(duration: 400.ms, curve: Curves.elasticOut),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          workout.title,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 1,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Text(
                          workout.subtitle,
                          style: TextStyle(
                            fontSize: 12,
                            color: Colors.white.withOpacity(0.6),
                          ),
                        ),
                        const SizedBox(height: 8),
                        Row(
                          children: [
                            _buildTag(workout.intensity, workout.color),
                            const SizedBox(width: 8),
                            _buildTag(workout.duration, Colors.white),
                            const SizedBox(width: 8),
                            _buildTag('${workout.calories} cal', Colors.orange),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Icon(
                    isExpanded ? Icons.keyboard_arrow_up : Icons.keyboard_arrow_down,
                    color: workout.color,
                    size: 28,
                  ).animate().rotate(duration: 300.ms),
                ],
              ),
            ),
            if (isExpanded)
              AnimatedContainer(
                duration: 400.ms,
                curve: Curves.easeInOut,
                child: Column(
                  children: [
                    const Divider(color: Colors.white10, height: 1),
                    ListView.builder(
                      shrinkWrap: true,
                      physics: const NeverScrollableScrollPhysics(),
                      itemCount: workout.exercises.length,
                      itemBuilder: (context, i) {
                        return _buildExerciseRow(workout.exercises[i], i, workout.color);
                      },
                    ),
                    Padding(
                      padding: const EdgeInsets.all(20),
                      child: Container(
                        width: double.infinity,
                        height: 55,
                        decoration: BoxDecoration(
                          gradient: LinearGradient(colors: workout.gradient),
                          borderRadius: BorderRadius.circular(30),
                          boxShadow: [
                            BoxShadow(
                              color: workout.color.withOpacity(0.4),
                              blurRadius: 15,
                            ),
                          ],
                        ),
                        child: ElevatedButton(
                          onPressed: () {
                            _showWorkoutStartedDialog(workout);
                          },
                          style: ElevatedButton.styleFrom(
                            backgroundColor: Colors.transparent,
                            shadowColor: Colors.transparent,
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(30),
                            ),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.play_arrow, color: Colors.white),
                              SizedBox(width: 8),
                              Text(
                                'START WORKOUT',
                                style: TextStyle(
                                  color: Colors.white,
                                  fontWeight: FontWeight.bold,
                                  fontSize: 14,
                                  letterSpacing: 1,
                                ),
                              ),
                            ],
                          ),
                        ),
                      ).animate().fadeIn().scale(delay: 200.ms),
                    ),
                  ],
                ),
              ),
          ],
        ),
      ).animate().fadeIn(delay: (index * 100).ms).slideY(begin: 0.2, end: 0),
    );
  }

  Widget _buildTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(12),
      ),
      child: Text(
        text,
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }

  Widget _buildExerciseRow(Exercise exercise, int index, Color color) {
    return AnimatedContainer(
      duration: 400.ms,
      curve: Curves.easeOut,
      margin: const EdgeInsets.symmetric(horizontal: 16, vertical: 8),
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.03),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Row(
        children: [
          Container(
            width: 32,
            height: 32,
            decoration: BoxDecoration(
              color: color.withOpacity(0.15),
              borderRadius: BorderRadius.circular(10),
            ),
            child: Center(
              child: Text(
                '${index + 1}',
                style: TextStyle(
                  fontWeight: FontWeight.bold,
                  color: color,
                  fontSize: 14,
                ),
              ),
            ),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  exercise.name,
                  style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w600,
                    fontSize: 14,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  exercise.type,
                  style: TextStyle(
                    color: Colors.white.withOpacity(0.4),
                    fontSize: 10,
                  ),
                ),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(
                exercise.sets,
                style: TextStyle(
                  color: color,
                  fontWeight: FontWeight.bold,
                  fontSize: 13,
                ),
              ),
              Text(
                exercise.weight,
                style: TextStyle(
                  color: Colors.white.withOpacity(0.5),
                  fontSize: 11,
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: (index * 80).ms).slideX(begin: 0.1, end: 0);
  }
}