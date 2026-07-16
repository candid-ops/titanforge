import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../models/dashboard_model.dart';
import '../../../services/meal_storage_service.dart';

final dashboardProvider = StateNotifierProvider<DashboardNotifier, DashboardStats>((ref) {
  return DashboardNotifier();
});

class DashboardNotifier extends StateNotifier<DashboardStats> {
  DashboardNotifier() : super(const DashboardStats()) {
    _loadUserData();
  }

  Future<void> _loadUserData() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      final calorieGoal = await MealStorageService.loadCalorieGoal();
      final totals = await MealStorageService.loadTotals();
      final caloriesConsumed = totals['calories'] ?? 0;

      final doc = await FirebaseFirestore.instance.collection('users').doc(user.uid).get();
      final data = doc.data();
      
      if (data != null) {
        state = DashboardStats(
          caloriesConsumed: caloriesConsumed,
          caloriesGoal: calorieGoal,
          waterGlasses: data['waterGlasses'] ?? 0,
          waterGoal: data['waterGoal'] ?? 8,
          workoutStreak: data['streak'] ?? 0,
          weight: (data['weight'] ?? 70.0).toDouble(),
          height: (data['height'] ?? 170.0).toDouble(),
          sleepHours: (data['sleepHours'] ?? 7.0).toDouble(),
          xpPoints: data['xp'] ?? 0,
          fitnessLevel: data['fitnessLevel'] ?? 1,
          fitnessGoal: data['fitnessGoal'] ?? 'Muscle Gain',
          isPremium: data['isPremium'] ?? false,
          premiumPlan: data['premiumPlan'] ?? '',
          premiumSince: data['premiumSince'] != null 
              ? (data['premiumSince'] as Timestamp).toDate() 
              : null,
          dailyFitnessScore: data['dailyFitnessScore'] ?? 75,
          bmi: _calculateBMI(data['weight'] ?? 70.0, data['height'] ?? 170.0),
          bmiCategory: _getBMICategory(_calculateBMI(data['weight'] ?? 70.0, data['height'] ?? 170.0)),
          aiTip: data['aiTip'] ?? 'Complete your daily workout to earn more XP!',
        );
      }
    } catch (e) {
      print('Error loading user data: $e');
    }
  }

  double _calculateBMI(double weight, double heightCm) {
    double heightM = heightCm / 100;
    return weight / (heightM * heightM);
  }

  String _getBMICategory(double bmi) {
    if (bmi < 18.5) return 'Underweight';
    if (bmi < 25) return 'Normal';
    if (bmi < 30) return 'Overweight';
    return 'Obese';
  }

  void addWater() {
    if (state.waterGlasses < state.waterGoal) {
      state = DashboardStats(
        caloriesConsumed: state.caloriesConsumed,
        caloriesGoal: state.caloriesGoal,
        waterGlasses: state.waterGlasses + 1,
        waterGoal: state.waterGoal,
        workoutStreak: state.workoutStreak,
        weight: state.weight,
        height: state.height,
        sleepHours: state.sleepHours,
        xpPoints: state.xpPoints + 5,
        fitnessLevel: state.fitnessLevel,
        fitnessGoal: state.fitnessGoal,
        isPremium: state.isPremium,
        premiumPlan: state.premiumPlan,
        premiumSince: state.premiumSince,
        dailyFitnessScore: state.dailyFitnessScore,
        bmi: state.bmi,
        bmiCategory: state.bmiCategory,
        aiTip: state.aiTip,
      );
      _updateUserData({'waterGlasses': state.waterGlasses, 'xpPoints': state.xpPoints});
    }
  }

  void addCalories(int amount) {
    state = DashboardStats(
      caloriesConsumed: state.caloriesConsumed + amount,
      caloriesGoal: state.caloriesGoal,
      waterGlasses: state.waterGlasses,
      waterGoal: state.waterGoal,
      workoutStreak: state.workoutStreak,
      weight: state.weight,
      height: state.height,
      sleepHours: state.sleepHours,
      xpPoints: state.xpPoints + 10,
      fitnessLevel: state.fitnessLevel,
      fitnessGoal: state.fitnessGoal,
      isPremium: state.isPremium,
      premiumPlan: state.premiumPlan,
      premiumSince: state.premiumSince,
      dailyFitnessScore: state.dailyFitnessScore,
      bmi: state.bmi,
      bmiCategory: state.bmiCategory,
      aiTip: state.aiTip,
    );
    _updateUserData({'xpPoints': state.xpPoints});
  }

  void updateWorkoutStreak() {
    state = DashboardStats(
      caloriesConsumed: state.caloriesConsumed,
      caloriesGoal: state.caloriesGoal,
      waterGlasses: state.waterGlasses,
      waterGoal: state.waterGoal,
      workoutStreak: state.workoutStreak + 1,
      weight: state.weight,
      height: state.height,
      sleepHours: state.sleepHours,
      xpPoints: state.xpPoints + 50,
      fitnessLevel: state.fitnessLevel,
      fitnessGoal: state.fitnessGoal,
      isPremium: state.isPremium,
      premiumPlan: state.premiumPlan,
      premiumSince: state.premiumSince,
      dailyFitnessScore: _calculateFitnessScore(),
      bmi: state.bmi,
      bmiCategory: state.bmiCategory,
      aiTip: state.aiTip,
    );
    _updateUserData({'streak': state.workoutStreak, 'xpPoints': state.xpPoints, 'dailyFitnessScore': state.dailyFitnessScore});
  }

  int _calculateFitnessScore() {
    int score = 0;
    score += (state.xpPoints % 5000 / 5000 * 40).toInt();
    score += (state.workoutStreak.clamp(0, 30) / 30 * 30).toInt();
    score += (state.waterGlasses / state.waterGoal * 15).toInt();
    score += (state.caloriesConsumed / state.caloriesGoal * 15).toInt();
    return score.clamp(0, 100);
  }

  Future<void> _updateUserData(Map<String, dynamic> data) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user != null) {
      await FirebaseFirestore.instance.collection('users').doc(user.uid).update(data);
    }
  }

  // 👇 Refresh dashboard (called after workout)
  Future<void> refreshDashboard() async {
    await _loadUserData();
  }
  
  // 👇 Sync with nutrition
  Future<void> syncWithNutrition() async {
    final totals = await MealStorageService.loadTotals();
    final goal = await MealStorageService.loadCalorieGoal();
    state = DashboardStats(
      caloriesConsumed: totals['calories'] ?? 0,
      caloriesGoal: goal,
      waterGlasses: state.waterGlasses,
      waterGoal: state.waterGoal,
      workoutStreak: state.workoutStreak,
      weight: state.weight,
      height: state.height,
      sleepHours: state.sleepHours,
      xpPoints: state.xpPoints,
      fitnessLevel: state.fitnessLevel,
      fitnessGoal: state.fitnessGoal,
      isPremium: state.isPremium,
      premiumPlan: state.premiumPlan,
      premiumSince: state.premiumSince,
      dailyFitnessScore: state.dailyFitnessScore,
      bmi: state.bmi,
      bmiCategory: state.bmiCategory,
      aiTip: state.aiTip,
    );
  }

  // 👇 Update ONLY the streak (no full refresh)
  Future<void> updateStreakOnly(int newStreak) async {
    state = DashboardStats(
      caloriesConsumed: state.caloriesConsumed,
      caloriesGoal: state.caloriesGoal,
      waterGlasses: state.waterGlasses,
      waterGoal: state.waterGoal,
      workoutStreak: newStreak,
      weight: state.weight,
      height: state.height,
      sleepHours: state.sleepHours,
      xpPoints: state.xpPoints,
      fitnessLevel: state.fitnessLevel,
      fitnessGoal: state.fitnessGoal,
      isPremium: state.isPremium,
      premiumPlan: state.premiumPlan,
      premiumSince: state.premiumSince,
      dailyFitnessScore: state.dailyFitnessScore,
      bmi: state.bmi,
      bmiCategory: state.bmiCategory,
      aiTip: state.aiTip,
    );
  }

  // 👇 ADD THIS - Update XP and streak after workout (REAL-TIME UPDATE)
  Future<void> updateWorkoutStats(int xpGained, int streak) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;

    try {
      // Update Firestore
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'xp': FieldValue.increment(xpGained),
        'streak': streak,
        'workouts': FieldValue.increment(1),
        'lastWorkoutDate': Timestamp.now(),
      });

      // Update local state immediately
      state = DashboardStats(
        caloriesConsumed: state.caloriesConsumed,
        caloriesGoal: state.caloriesGoal,
        waterGlasses: state.waterGlasses,
        waterGoal: state.waterGoal,
        workoutStreak: streak,
        weight: state.weight,
        height: state.height,
        sleepHours: state.sleepHours,
        xpPoints: state.xpPoints + xpGained,
        fitnessLevel: state.fitnessLevel,
        fitnessGoal: state.fitnessGoal,
        isPremium: state.isPremium,
        premiumPlan: state.premiumPlan,
        premiumSince: state.premiumSince,
        dailyFitnessScore: _calculateFitnessScore(),
        bmi: state.bmi,
        bmiCategory: state.bmiCategory,
        aiTip: state.aiTip,
      );
      
      print('✅ XP updated: +$xpGained XP (Total: ${state.xpPoints})');
      print('🔥 Streak updated: $streak days');
    } catch (e) {
      print('Error updating workout stats: $e');
    }
  }
}