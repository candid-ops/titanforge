class DashboardStats {
  final int caloriesConsumed;
  final int caloriesGoal;
  final int waterGlasses;
  final int waterGoal;
  final int workoutStreak;
  final double weight;
  final double height;
  final double sleepHours;
  final int xpPoints;
  final int fitnessLevel;
  final String fitnessGoal;
  final bool isPremium;
  final String premiumPlan;
  final DateTime? premiumSince;
  final int dailyFitnessScore;
  final double bmi;
  final String bmiCategory;
  final String aiTip;

  const DashboardStats({
    this.caloriesConsumed = 0,
    this.caloriesGoal = 2000,
    this.waterGlasses = 0,
    this.waterGoal = 8,
    this.workoutStreak = 0,
    this.weight = 70.0,
    this.height = 170.0,
    this.sleepHours = 7.0,
    this.xpPoints = 0,
    this.fitnessLevel = 1,
    this.fitnessGoal = 'Muscle Gain',
    this.isPremium = false,
    this.premiumPlan = '',
    this.premiumSince,
    this.dailyFitnessScore = 75,
    this.bmi = 22.0,
    this.bmiCategory = 'Normal',
    this.aiTip = 'Complete your daily workout to earn more XP!',
  });

  double get calorieProgress => caloriesConsumed / caloriesGoal;
  double get waterProgress => waterGlasses / waterGoal;
  int get totalXpForNextLevel => (fitnessLevel * 5000) - (xpPoints % 5000);
  int get levelProgressPercent => ((xpPoints % 5000) / 5000 * 100).toInt();
  bool get isPremiumActive => isPremium;
  int get daysRemaining => premiumSince != null 
      ? 30 - DateTime.now().difference(premiumSince!).inDays 
      : 0;

  DashboardStats copyWith({
    int? caloriesConsumed,
    int? caloriesGoal,
    int? waterGlasses,
    int? waterGoal,
    int? workoutStreak,
    double? weight,
    double? height,
    double? sleepHours,
    int? xpPoints,
    int? fitnessLevel,
    String? fitnessGoal,
    bool? isPremium,
    String? premiumPlan,
    DateTime? premiumSince,
    int? dailyFitnessScore,
    double? bmi,
    String? bmiCategory,
    String? aiTip,
  }) {
    return DashboardStats(
      caloriesConsumed: caloriesConsumed ?? this.caloriesConsumed,
      caloriesGoal: caloriesGoal ?? this.caloriesGoal,
      waterGlasses: waterGlasses ?? this.waterGlasses,
      waterGoal: waterGoal ?? this.waterGoal,
      workoutStreak: workoutStreak ?? this.workoutStreak,
      weight: weight ?? this.weight,
      height: height ?? this.height,
      sleepHours: sleepHours ?? this.sleepHours,
      xpPoints: xpPoints ?? this.xpPoints,
      fitnessLevel: fitnessLevel ?? this.fitnessLevel,
      fitnessGoal: fitnessGoal ?? this.fitnessGoal,
      isPremium: isPremium ?? this.isPremium,
      premiumPlan: premiumPlan ?? this.premiumPlan,
      premiumSince: premiumSince ?? this.premiumSince,
      dailyFitnessScore: dailyFitnessScore ?? this.dailyFitnessScore,
      bmi: bmi ?? this.bmi,
      bmiCategory: bmiCategory ?? this.bmiCategory,
      aiTip: aiTip ?? this.aiTip,
    );
  }
}