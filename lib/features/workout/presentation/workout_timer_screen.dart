import 'dart:async';
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../dashboard/providers/dashboard_provider.dart';  // ✅ FIXED PATH

class WorkoutTimerScreen extends ConsumerStatefulWidget {
  final WorkoutProgram workout;
  const WorkoutTimerScreen({super.key, required this.workout});

  @override
  ConsumerState<WorkoutTimerScreen> createState() => _WorkoutTimerScreenState();
}

class _WorkoutTimerScreenState extends ConsumerState<WorkoutTimerScreen> {
  int _currentExerciseIndex = 0;
  int _timerSeconds = 45;
  bool _isResting = false;
  int _restSeconds = 30;
  bool _isRunning = true;
  bool _isPaused = false;
  
  Timer? _timer;
  
  final int _workoutDuration = 45;
  final int _restDuration = 30;

  @override
  void initState() {
    super.initState();
    _timerSeconds = _workoutDuration;
    _restSeconds = _restDuration;
    _startTimer();
  }

  @override
  void dispose() {
    _timer?.cancel();
    super.dispose();
  }

  void _startTimer() {
    _timer?.cancel();
    _timer = Timer.periodic(const Duration(seconds: 1), (timer) {
      if (!mounted || _isPaused || !_isRunning) return;
      
      setState(() {
        if (_isResting) {
          if (_restSeconds > 0) {
            _restSeconds--;
          } else {
            _timer?.cancel();
            _isRunning = false;
            _goToNextExercise();
          }
        } else {
          if (_timerSeconds > 0) {
            _timerSeconds--;
          } else {
            _timer?.cancel();
            _isRunning = false;
            _handleExerciseComplete();
          }
        }
      });
    });
  }

  // ========== FIREBASE: Save Workout to Firestore ==========
  Future<int> _saveCompletedWorkout() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      print('No user logged in');
      return 0;
    }
    
    try {
      // Get user data first to check last workout date
      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      
      final userData = userDoc.data();
      final currentWorkouts = (userData?['workouts'] ?? 0) as int;
      final currentXP = (userData?['xp'] ?? 0) as int;
      final currentStreak = (userData?['streak'] ?? 0) as int;
      final currentCalories = (userData?['totalCalories'] ?? 0) as int;
      final caloriesBurned = int.tryParse(widget.workout.calories) ?? 0;
      
      // Calculate streak properly
      int newStreak = 1;
      Timestamp? lastWorkoutDate = userData?['lastWorkoutDate'] as Timestamp?;
      
      final today = DateTime.now();
      final todayDate = DateTime(today.year, today.month, today.day);
      
      if (lastWorkoutDate == null) {
        newStreak = 1;
      } else {
        final lastDate = lastWorkoutDate.toDate();
        final lastWorkoutDay = DateTime(lastDate.year, lastDate.month, lastDate.day);
        final difference = todayDate.difference(lastWorkoutDay).inDays;
        
        if (difference == 0) {
          newStreak = currentStreak;
        } else if (difference == 1) {
          newStreak = currentStreak + 1;
        } else {
          newStreak = 1;
        }
      }
      
      // Save to user's subcollection
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .collection('workouts')
          .add({
        'workoutId': widget.workout.id,
        'title': widget.workout.title,
        'duration': widget.workout.duration,
        'calories': int.tryParse(widget.workout.calories) ?? 0,
        'exercisesCompleted': widget.workout.exercises.length,
        'completedAt': Timestamp.now(),
        'date': DateTime.now().toIso8601String(),
        'day': DateTime.now().day,
        'month': DateTime.now().month,
        'year': DateTime.now().year,
      });
      
      // Save to root workouts collection for admin dashboard
      await FirebaseFirestore.instance.collection('workouts').add({
        'userId': user.uid,
        'userEmail': user.email,
        'workoutId': widget.workout.id,
        'title': widget.workout.title,
        'duration': widget.workout.duration,
        'calories': int.tryParse(widget.workout.calories) ?? 0,
        'exercisesCompleted': widget.workout.exercises.length,
        'completedAt': Timestamp.now(),
        'date': DateTime.now().toIso8601String(),
      });
      
      // 👇 UPDATE XP AND STREAK IN REAL-TIME
      final dashboardNotifier = ref.read(dashboardProvider.notifier);
      await dashboardNotifier.updateWorkoutStats(50, newStreak);
      
      print('✅ Workout saved successfully!');
      print('🔥 New streak: $newStreak days');
      print('⭐ XP updated: +50 XP');
      
      return newStreak;
      
    } catch (e) {
      print('❌ Error saving workout: $e');
      return 0;
    }
  }

  void _handleExerciseComplete() {
    final isLastExercise = _currentExerciseIndex >= widget.workout.exercises.length - 1;
    
    if (isLastExercise) {
      _showWorkoutCompleteDialog();
    } else {
      _showCompleteExerciseDialog();
    }
  }

  void _goToNextExercise() {
    if (_currentExerciseIndex + 1 < widget.workout.exercises.length) {
      setState(() {
        _currentExerciseIndex++;
        _isResting = false;
        _timerSeconds = _workoutDuration;
        _restSeconds = _restDuration;
        _isPaused = false;
        _isRunning = true;
      });
      _startTimer();
    }
  }

  void _pauseTimer() {
    setState(() {
      _isPaused = true;
      _isRunning = false;
    });
  }

  void _resumeTimer() {
    setState(() {
      _isPaused = false;
      _isRunning = true;
    });
    _startTimer();
  }

  void _skipRest() {
    setState(() {
      _isResting = false;
      _timerSeconds = _workoutDuration;
      _isPaused = false;
      _isRunning = true;
    });
    _startTimer();
  }

  void _nextExercise() {
    if (_currentExerciseIndex + 1 < widget.workout.exercises.length) {
      setState(() {
        _currentExerciseIndex++;
        _isResting = false;
        _timerSeconds = _workoutDuration;
        _restSeconds = _restDuration;
        _isPaused = false;
        _isRunning = true;
      });
      _startTimer();
    } else {
      _showWorkoutCompleteDialog();
    }
  }

  void _previousExercise() {
    if (_currentExerciseIndex > 0) {
      setState(() {
        _currentExerciseIndex--;
        _isResting = false;
        _timerSeconds = _workoutDuration;
        _restSeconds = _restDuration;
        _isPaused = false;
        _isRunning = true;
      });
      _startTimer();
    }
  }

  void _restartExercise() {
    setState(() {
      _timerSeconds = _workoutDuration;
      _isPaused = false;
      _isRunning = true;
    });
    _startTimer();
  }

  void _skipExercise() {
    _timer?.cancel();
    _isRunning = false;
    
    if (_currentExerciseIndex + 1 < widget.workout.exercises.length) {
      _showSkipExerciseDialog();
    } else {
      _showWorkoutCompleteDialog();
    }
  }

  void _showSkipExerciseDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Skip Exercise?', style: TextStyle(color: Colors.white)),
        content: Text(
          'Skip ${widget.workout.exercises[_currentExerciseIndex].name}?',
          style: const TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              _resumeTimer();
            },
            child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _nextExercise();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.orange,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('SKIP →', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showCompleteExerciseDialog() {
    final isLastExercise = _currentExerciseIndex >= widget.workout.exercises.length - 1;
    
    if (isLastExercise) {
      _showWorkoutCompleteDialog();
      return;
    }
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Row(
          children: [
            Icon(Icons.check_circle, color: Colors.green, size: 28),
            SizedBox(width: 8),
            Text('Exercise Complete!', style: TextStyle(color: Colors.white, fontSize: 18)),
          ],
        ),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              '✅ ${widget.workout.exercises[_currentExerciseIndex].name}',
              style: const TextStyle(color: Colors.green, fontSize: 14),
            ),
            const SizedBox(height: 12),
            const Text(
              'Ready for the next exercise?',
              style: TextStyle(color: Colors.white70),
            ),
            const SizedBox(height: 8),
            Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('NEXT UP:', style: TextStyle(color: Colors.orange, fontSize: 10)),
                  const SizedBox(height: 4),
                  Text(
                    widget.workout.exercises[_currentExerciseIndex + 1].name,
                    style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                  ),
                  Text(
                    '${widget.workout.exercises[_currentExerciseIndex + 1].sets} · ${widget.workout.exercises[_currentExerciseIndex + 1].weight}',
                    style: const TextStyle(color: Colors.white54, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () {
              Navigator.pop(context);
              setState(() {
                _isResting = true;
                _restSeconds = _restDuration;
                _isPaused = false;
                _isRunning = true;
              });
              _startTimer();
            },
            child: const Text('TAKE A REST', style: TextStyle(color: Colors.orange)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              _nextExercise();
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('NEXT EXERCISE →', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showWorkoutCompleteDialog() {
    _timer?.cancel();
    
    // Save workout to Firebase when completed
    _saveCompletedWorkout().then((newStreak) {
      // Return the new streak when navigating back
      if (mounted) {
        Navigator.pop(context, newStreak);
      }
    });
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('🎉 WORKOUT COMPLETE!', style: TextStyle(color: Colors.green, fontSize: 20)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Great job! You crushed it! 🔥', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.orange.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Column(
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      const Icon(Icons.local_fire_department, color: Colors.orange),
                      const SizedBox(width: 8),
                      Text(
                        '+${widget.workout.calories} Calories Burned',
                        style: const TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                  const SizedBox(height: 8),
                  const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.bolt, color: Color(0xFFF59E0B), size: 16),
                      SizedBox(width: 8),
                      Text(
                        '+50 XP Earned',
                        style: TextStyle(color: Color(0xFFF59E0B), fontWeight: FontWeight.bold),
                      ),
                    ],
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.green.withOpacity(0.1),
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Icon(Icons.check_circle, color: Colors.green, size: 16),
                  SizedBox(width: 8),
                  Text(
                    'Workout saved to your profile!',
                    style: TextStyle(color: Colors.green, fontSize: 12),
                  ),
                ],
              ),
            ),
          ],
        ),
        actions: [
          ElevatedButton(
            onPressed: () {
              Navigator.popUntil(context, (route) => route.isFirst);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: Colors.green,
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('BACK HOME', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_currentExerciseIndex >= widget.workout.exercises.length) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        Navigator.pop(context);
      });
      return const Scaffold(
        backgroundColor: Colors.black,
        body: Center(child: CircularProgressIndicator()),
      );
    }
    
    final exercise = widget.workout.exercises[_currentExerciseIndex];
    final progress = (_currentExerciseIndex + 1) / widget.workout.exercises.length;
    
    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.all(16),
              child: Row(
                children: [
                  GestureDetector(
                    onTap: () => Navigator.pop(context),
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
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          widget.workout.title,
                          style: const TextStyle(
                            color: Colors.white70,
                            fontSize: 12,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          exercise.name,
                          style: const TextStyle(
                            color: Colors.white,
                            fontSize: 16,
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Container(
                    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                    decoration: BoxDecoration(
                      color: widget.workout.color.withOpacity(0.2),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      '${_currentExerciseIndex + 1}/${widget.workout.exercises.length}',
                      style: TextStyle(
                        color: widget.workout.color,
                        fontWeight: FontWeight.bold,
                        fontSize: 14,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            
            Padding(
              padding: const EdgeInsets.symmetric(horizontal: 16),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                backgroundColor: Colors.white10,
                color: widget.workout.color,
                minHeight: 4,
              ),
            ),
            
            Expanded(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  Text(
                    widget.workout.emoji,
                    style: const TextStyle(fontSize: 64),
                  ).animate().scale(duration: 500.ms),
                  
                  const SizedBox(height: 30),
                  
                  Text(
                    exercise.name,
                    style: const TextStyle(
                      color: Colors.white,
                      fontSize: 28,
                      fontWeight: FontWeight.bold,
                    ),
                    textAlign: TextAlign.center,
                  ).animate().fadeIn().slideY(begin: 0.2),
                  
                  const SizedBox(height: 12),
                  
                  Text(
                    '${exercise.sets} · ${exercise.weight}',
                    style: TextStyle(
                      color: widget.workout.color,
                      fontSize: 16,
                    ),
                  ),
                  
                  const SizedBox(height: 40),
                  
                  Container(
                    width: 220,
                    height: 220,
                    decoration: BoxDecoration(
                      shape: BoxShape.circle,
                      gradient: RadialGradient(
                        colors: [widget.workout.color.withOpacity(0.2), Colors.transparent],
                      ),
                    ),
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        SizedBox(
                          width: 180,
                          height: 180,
                          child: CircularProgressIndicator(
                            value: _isResting
                                ? (_restSeconds / _restDuration).clamp(0.0, 1.0)
                                : (_timerSeconds / _workoutDuration).clamp(0.0, 1.0),
                            strokeWidth: 8,
                            backgroundColor: Colors.white10,
                            color: _isResting ? Colors.orange : widget.workout.color,
                          ),
                        ),
                        Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          children: [
                            Text(
                              _isResting ? 'REST' : 'GO!',
                              style: TextStyle(
                                color: _isResting ? Colors.orange : widget.workout.color,
                                fontSize: 18,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            const SizedBox(height: 8),
                            Text(
                              _isResting ? '$_restSeconds' : '$_timerSeconds',
                              style: const TextStyle(
                                color: Colors.white,
                                fontSize: 44,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                            Text(
                              _isResting ? 'sec rest' : 'sec left',
                              style: const TextStyle(color: Colors.white54, fontSize: 12),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ).animate().scale(duration: 600.ms, curve: Curves.elasticOut),
                  
                  const SizedBox(height: 40),
                  
                  SingleChildScrollView(
                    scrollDirection: Axis.horizontal,
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        if (_currentExerciseIndex > 0)
                          _buildControlButton(
                            icon: Icons.skip_previous,
                            label: 'PREV',
                            onTap: _previousExercise,
                            color: Colors.white,
                          ),
                        
                        const SizedBox(width: 12),
                        
                        _buildControlButton(
                          icon: _isPaused ? Icons.play_arrow : Icons.pause,
                          label: _isPaused ? 'RESUME' : 'PAUSE',
                          onTap: _isPaused ? _resumeTimer : _pauseTimer,
                          color: _isPaused ? Colors.green : Colors.orange,
                        ),
                        
                        const SizedBox(width: 12),
                        
                        _buildControlButton(
                          icon: Icons.replay,
                          label: 'RESTART',
                          onTap: _restartExercise,
                          color: Colors.blue,
                        ),
                        
                        const SizedBox(width: 12),
                        
                        if (_isResting)
                          _buildControlButton(
                            icon: Icons.skip_next,
                            label: 'SKIP REST',
                            onTap: _skipRest,
                            color: Colors.purple,
                          )
                        else
                          _buildControlButton(
                            icon: Icons.skip_next,
                            label: 'SKIP',
                            onTap: _skipExercise,
                            color: Colors.purple,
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
    );
  }

  Widget _buildControlButton({
    required IconData icon,
    required String label,
    required VoidCallback onTap,
    required Color color,
  }) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          color: color.withOpacity(0.15),
          borderRadius: BorderRadius.circular(30),
          border: Border.all(color: color.withOpacity(0.3)),
        ),
        child: Column(
          children: [
            Icon(icon, color: color, size: 20),
            const SizedBox(height: 4),
            Text(
              label,
              style: TextStyle(
                color: color,
                fontSize: 10,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

// WorkoutProgram class
class WorkoutProgram {
  final int id;
  final String title;
  final String subtitle;
  final String intensity;
  final String duration;
  final String calories;
  final Color color;
  final List<Color> gradient;
  final String emoji;
  final List<Exercise> exercises;

  WorkoutProgram({
    required this.id,
    required this.title,
    required this.subtitle,
    required this.intensity,
    required this.duration,
    required this.calories,
    required this.color,
    required this.gradient,
    required this.emoji,
    required this.exercises,
  });
}

class Exercise {
  final String name;
  final String sets;
  final String weight;
  final String type;

  Exercise(this.name, this.sets, this.weight, this.type);
}