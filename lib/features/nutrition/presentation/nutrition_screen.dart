import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:fl_chart/fl_chart.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/progress_ring.dart';
import 'scanner_screen.dart';
import '../../../services/food_scanner_service.dart';
import '../../../services/usage_tracker.dart';
import '../../../services/gallery_service.dart';
import '../../../services/meal_storage_service.dart';
import '../../../premium/presentation/premium_screen.dart';
import '../../dashboard/presentation/main_shell.dart';

class NutritionScreen extends StatefulWidget {
  const NutritionScreen({super.key});

  @override
  State<NutritionScreen> createState() => _NutritionScreenState();
}

class _NutritionScreenState extends State<NutritionScreen> with TickerProviderStateMixin {
  bool _isRingHovered = false;
  String _hoveredMacro = '';
  int _dailyCalorieGoal = 2200;
  
  int _totalCalories = 0;
  int _protein = 0;
  int _carbs = 0;
  int _fat = 0;
  
  final List<_Meal> _meals = [];
  List<int> _weeklyCalories = List.filled(7, 0);
  List<int> _weeklyGoals = List.filled(7, 2200);
  
  final TextEditingController _mealNameController = TextEditingController();
  final TextEditingController _mealCaloriesController = TextEditingController();
  final TextEditingController _foodNameController = TextEditingController();
  final TextEditingController _foodCaloriesController = TextEditingController();
  final TextEditingController _foodProteinController = TextEditingController();
  final TextEditingController _foodCarbsController = TextEditingController();
  final TextEditingController _foodFatController = TextEditingController();

  late AnimationController _pulseController;
  late AnimationController _glowController;

  @override
  void initState() {
    super.initState();
    _loadSavedMeals();
    _loadCalorieGoal();
    
    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    
    _glowController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);
  }

  @override
  void dispose() {
    _pulseController.dispose();
    _glowController.dispose();
    super.dispose();
  }

  Future<void> _loadCalorieGoal() async {
    final goal = await MealStorageService.loadCalorieGoal();
    setState(() {
      _dailyCalorieGoal = goal;
      _weeklyGoals = List.filled(7, goal);
    });
  }

  Future<void> _saveCalorieGoal(int goal) async {
    await MealStorageService.saveCalorieGoal(goal);
    setState(() {
      _dailyCalorieGoal = goal;
      _weeklyGoals = List.filled(7, goal);
    });
  }

  Future<void> _loadSavedMeals() async {
    final shouldReset = await MealStorageService.shouldReset();
    if (shouldReset) {
      await MealStorageService.resetDailyData();
      setState(() {
        _meals.clear();
        _totalCalories = 0;
        _protein = 0;
        _carbs = 0;
        _fat = 0;
        _weeklyCalories = List.filled(7, 0);
      });
      return;
    }

    final savedMeals = await MealStorageService.loadMeals();
    final totals = await MealStorageService.loadTotals();
    
    setState(() {
      _meals.clear();
      for (var mealData in savedMeals) {
        final foods = (mealData['foods'] as List).map((foodData) => _Food(
          foodData['name'],
          foodData['calories'],
          foodData['carbs'],
          foodData['protein'],
          foodData['fat'],
          foodData['emoji'],
        )).toList();
        
        _meals.add(_Meal(
          mealData['name'],
          mealData['time'],
          mealData['calories'],
          foods,
          mealData['emoji'],
        ));
      }
      
      _totalCalories = totals['calories'] ?? 0;
      _protein = totals['protein'] ?? 0;
      _carbs = totals['carbs'] ?? 0;
      _fat = totals['fat'] ?? 0;
      
      _updateWeeklyData();
    });
  }

  Future<void> _saveAllMeals() async {
    final mealsJson = _meals.map((meal) => {
      'name': meal.name,
      'time': meal.time,
      'calories': meal.calories,
      'emoji': meal.emoji,
      'foods': meal.foods.map((food) => {
        'name': food.name,
        'calories': food.calories,
        'carbs': food.carbs,
        'protein': food.protein,
        'fat': food.fat,
        'emoji': food.emoji,
      }).toList(),
    }).toList();
    
    await MealStorageService.saveMeals(mealsJson);
    await MealStorageService.saveTotals(_totalCalories, _protein, _carbs, _fat);
  }

  void _showCalorieGoalDialog() {
    final controller = TextEditingController(text: _dailyCalorieGoal.toString());
    
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Daily Calorie Goal', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        content: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text('Set your daily calorie target', style: TextStyle(color: Colors.white70)),
            const SizedBox(height: 16),
            TextField(
              controller: controller,
              keyboardType: TextInputType.number,
              style: const TextStyle(color: Colors.white, fontSize: 24),
              textAlign: TextAlign.center,
              decoration: InputDecoration(
                suffixText: 'kcal',
                suffixStyle: const TextStyle(color: Colors.orange),
                enabledBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: BorderSide(color: Colors.white.withOpacity(0.2)),
                ),
                focusedBorder: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                  borderSide: const BorderSide(color: Color(0xFFFF6600)),
                ),
              ),
            ),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _buildGoalPreset('1500', 1500),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildGoalPreset('2000', 2000),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildGoalPreset('2200', 2200),
                ),
                const SizedBox(width: 8),
                Expanded(
                  child: _buildGoalPreset('2500', 2500),
                ),
              ],
            ),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              final goal = int.tryParse(controller.text) ?? 2200;
              if (goal > 0) {
                _saveCalorieGoal(goal);
              }
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(
              backgroundColor: const Color(0xFFFF6600),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
            ),
            child: const Text('SAVE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
          ),
        ],
      ),
    );
  }

  Widget _buildGoalPreset(String label, int value) {
    return GestureDetector(
      onTap: () {
        _dailyCalorieGoal = value;
        _weeklyGoals = List.filled(7, value);
      },
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: _dailyCalorieGoal == value 
              ? const Color(0xFFFF6600).withOpacity(0.3)
              : Colors.white.withOpacity(0.05),
          borderRadius: BorderRadius.circular(8),
          border: Border.all(
            color: _dailyCalorieGoal == value 
                ? const Color(0xFFFF6600)
                : Colors.white.withOpacity(0.1),
          ),
        ),
        child: Text(
          label,
          textAlign: TextAlign.center,
          style: TextStyle(
            color: _dailyCalorieGoal == value ? const Color(0xFFFF6600) : Colors.white54,
            fontWeight: _dailyCalorieGoal == value ? FontWeight.bold : FontWeight.normal,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  void _showAddMealDialog() {
    _mealNameController.clear();
    _mealCaloriesController.clear();
    _foodNameController.clear();
    _foodCaloriesController.clear();
    _foodProteinController.clear();
    _foodCarbsController.clear();
    _foodFatController.clear();
    
    showDialog(
      context: context,
      builder: (context) => StatefulBuilder(
        builder: (context, setStateDialog) {
          return AlertDialog(
            backgroundColor: const Color(0xFF1A1A2E),
            shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
            title: const Text('Add Meal', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
            content: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  _buildDialogTextField(_mealNameController, 'Meal Name (e.g., Breakfast)', Icons.restaurant),
                  const SizedBox(height: 12),
                  _buildDialogTextField(_mealCaloriesController, 'Meal Calories', Icons.local_fire_department, isNumber: true),
                  const SizedBox(height: 16),
                  const Divider(color: Colors.white24),
                  const SizedBox(height: 8),
                  const Text('Food Item Details', style: TextStyle(color: Colors.orange, fontWeight: FontWeight.bold)),
                  const SizedBox(height: 8),
                  _buildDialogTextField(_foodNameController, 'Food Name (e.g., Chicken Breast)', Icons.fastfood),
                  const SizedBox(height: 8),
                  _buildDialogTextField(_foodCaloriesController, 'Food Calories', Icons.local_fire_department, isNumber: true),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(child: _buildDialogTextField(_foodProteinController, 'Protein (g)', Icons.fitness_center, isNumber: true)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildDialogTextField(_foodCarbsController, 'Carbs (g)', Icons.grass, isNumber: true)),
                      const SizedBox(width: 8),
                      Expanded(child: _buildDialogTextField(_foodFatController, 'Fat (g)', Icons.water_drop, isNumber: true)),
                    ],
                  ),
                ],
              ),
            ),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context),
                child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
              ),
              ElevatedButton(
                onPressed: () {
                  _addMeal();
                  Navigator.pop(context);
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6600),
                  shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                ),
                child: const Text('ADD MEAL', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
              ),
            ],
          );
        },
      ),
    );
  }

  Widget _buildDialogTextField(TextEditingController controller, String hint, IconData icon, {bool isNumber = false}) {
    return TextField(
      controller: controller,
      keyboardType: isNumber ? TextInputType.number : TextInputType.text,
      style: const TextStyle(color: Colors.white),
      decoration: InputDecoration(
        hintText: hint,
        hintStyle: const TextStyle(color: Colors.white38),
        prefixIcon: Icon(icon, color: const Color(0xFFFF6600), size: 20),
        filled: true,
        fillColor: Colors.white.withOpacity(0.05),
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide.none,
        ),
        contentPadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 12),
      ),
    );
  }

  void _addMeal() async {
    if (_mealNameController.text.isNotEmpty && 
        _mealCaloriesController.text.isNotEmpty &&
        _foodNameController.text.isNotEmpty &&
        _foodCaloriesController.text.isNotEmpty) {
      
      final newMeal = _Meal(
        _mealNameController.text,
        _getCurrentTime(),
        int.parse(_mealCaloriesController.text),
        [
          _Food(
            _foodNameController.text,
            int.parse(_foodCaloriesController.text),
            _foodCarbsController.text.isEmpty ? 0 : int.parse(_foodCarbsController.text),
            _foodProteinController.text.isEmpty ? 0 : int.parse(_foodProteinController.text),
            _foodFatController.text.isEmpty ? 0 : int.parse(_foodFatController.text),
            '🍽️',
          ),
        ],
        '🍽️',
      );
      
      setState(() {
        _meals.add(newMeal);
        _totalCalories += int.parse(_mealCaloriesController.text);
        _protein += _foodProteinController.text.isEmpty ? 0 : int.parse(_foodProteinController.text);
        _carbs += _foodCarbsController.text.isEmpty ? 0 : int.parse(_foodCarbsController.text);
        _fat += _foodFatController.text.isEmpty ? 0 : int.parse(_foodFatController.text);
        _updateWeeklyData();
      });
      
      await _saveAllMeals();
    }
    
    _mealNameController.clear();
    _mealCaloriesController.clear();
    _foodNameController.clear();
    _foodCaloriesController.clear();
    _foodProteinController.clear();
    _foodCarbsController.clear();
    _foodFatController.clear();
  }

  String _getCurrentTime() {
    final now = DateTime.now();
    return '${now.hour.toString().padLeft(2, '0')}:${now.minute.toString().padLeft(2, '0')}';
  }

  void _addScannedFood(ScannedFood food) async {
    setState(() {
      _totalCalories += food.calories.round();
      _protein += food.protein.round();
      _carbs += food.carbs.round();
      _fat += food.fat.round();
      
      _meals.add(
        _Meal(
          food.name,
          food.source == 'barcode' ? 'Scanned' : 'AI Analyzed',
          food.calories.round(),
          [
            _Food(
              food.name,
              food.calories.round(),
              food.carbs.round(),
              food.protein.round(),
              food.fat.round(),
              food.source == 'barcode' ? '📦' : '📸',
            ),
          ],
          food.source == 'barcode' ? '📦' : '📸',
        ),
      );
      _updateWeeklyData();
    });
    
    await _saveAllMeals();
    
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text('✅ Added ${food.name} (${food.calories.round()} kcal)'),
        backgroundColor: const Color(0xFFFF6600),
        duration: const Duration(seconds: 2),
      ),
    );
  }

  void _updateWeeklyData() {
    final today = DateTime.now().weekday;
    final index = today % 7;
    _weeklyCalories[index] = _totalCalories;
  }

  void _showLimitReachedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Daily Limit Reached', style: TextStyle(color: Colors.white)),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You have reached your daily limit of 2 food picture uploads.', style: TextStyle(color: Colors.white70)),
            SizedBox(height: 16),
            Text('Upgrade to Premium for:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
            SizedBox(height: 8),
            Text('✓ Unlimited uploads', style: TextStyle(color: Colors.white70)),
            Text('✓ AI-powered nutrition analysis', style: TextStyle(color: Colors.white70)),
            Text('✓ Advanced meal tracking', style: TextStyle(color: Colors.white70)),
            Text('✓ Unlimited Nova messages', style: TextStyle(color: Colors.white70)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PremiumScreen()),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B)),
            child: const Text('Upgrade Now', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showMealDetails(_Meal meal) {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      isScrollControlled: true,
      builder: (context) => Container(
        height: MediaQuery.of(context).size.height * 0.75,
        decoration: const BoxDecoration(
          color: Color(0xFF1A1A2E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          children: [
            Container(
              margin: const EdgeInsets.only(top: 12),
              width: 40,
              height: 4,
              decoration: BoxDecoration(
                color: Colors.white24,
                borderRadius: BorderRadius.circular(2),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Row(
                children: [
                  Container(
                    width: 55,
                    height: 55,
                    decoration: BoxDecoration(
                      gradient: LinearGradient(
                        colors: meal.emoji == '📦' 
                            ? [const Color(0xFF00F0FF), const Color(0xFF0066FF)]
                            : [const Color(0xFFFF6600), const Color(0xFFFF006E)],
                      ),
                      borderRadius: BorderRadius.circular(16),
                    ),
                    child: Center(
                      child: Text(meal.emoji, style: const TextStyle(fontSize: 28)),
                    ),
                  ),
                  const SizedBox(width: 16),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          meal.name,
                          style: const TextStyle(
                            fontSize: 20,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                          ),
                        ),
                        const SizedBox(height: 4),
                        Row(
                          children: [
                            Container(
                              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                              decoration: BoxDecoration(
                                color: meal.emoji == '📦' 
                                    ? const Color(0xFF00F0FF).withOpacity(0.2)
                                    : const Color(0xFFFF6600).withOpacity(0.2),
                                borderRadius: BorderRadius.circular(12),
                              ),
                              child: Text(
                                meal.emoji == '📦' ? 'Barcode Scan' : 'AI Analysis',
                                style: TextStyle(
                                  fontSize: 10,
                                  color: meal.emoji == '📦' ? const Color(0xFF00F0FF) : const Color(0xFFFF6600),
                                  fontWeight: FontWeight.w600,
                                ),
                              ),
                            ),
                            const SizedBox(width: 8),
                            Text(
                              meal.time,
                              style: const TextStyle(fontSize: 12, color: Colors.white54),
                            ),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Text(
                        '${meal.calories}',
                        style: const TextStyle(
                          fontSize: 28,
                          fontWeight: FontWeight.bold,
                          color: Color(0xFFFF6600),
                        ),
                      ),
                      const Text('kcal', style: TextStyle(fontSize: 10, color: Colors.white54)),
                    ],
                  ),
                ],
              ),
            ),
            const Divider(color: Colors.white12, height: 1),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: meal.foods.length,
                itemBuilder: (context, index) {
                  final food = meal.foods[index];
                  return _buildFoodDetailCard(food);
                },
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(16),
              child: SizedBox(
                width: double.infinity,
                child: ElevatedButton(
                  onPressed: () => Navigator.pop(context),
                  style: ElevatedButton.styleFrom(
                    backgroundColor: const Color(0xFFFF6600),
                    padding: const EdgeInsets.symmetric(vertical: 14),
                    shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(30)),
                  ),
                  child: const Text('CLOSE', style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildFoodDetailCard(_Food food) {
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Colors.white.withOpacity(0.1)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Text(food.emoji, style: const TextStyle(fontSize: 24)),
              const SizedBox(width: 12),
              Expanded(
                child: Text(
                  food.name,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w600,
                    color: Colors.white,
                  ),
                ),
              ),
              Text(
                '${food.calories}',
                style: const TextStyle(
                  fontSize: 18,
                  fontWeight: FontWeight.bold,
                  color: Color(0xFFFF6600),
                ),
              ),
              const Text(' kcal', style: TextStyle(fontSize: 12, color: Colors.white54)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              _buildNutrientDetail('Protein', food.protein, 'g', const Color(0xFF00F0FF)),
              const SizedBox(width: 16),
              _buildNutrientDetail('Carbs', food.carbs, 'g', const Color(0xFF00FF66)),
              const SizedBox(width: 16),
              _buildNutrientDetail('Fat', food.fat, 'g', const Color(0xFFFF6600)),
            ],
          ),
        ],
      ),
    );
  }

  Widget _buildNutrientDetail(String label, int value, String unit, Color color) {
    return Expanded(
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 8),
        decoration: BoxDecoration(
          color: color.withOpacity(0.1),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          children: [
            Text(
              '$value$unit',
              style: TextStyle(
                fontSize: 16,
                fontWeight: FontWeight.bold,
                color: color,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              label,
              style: const TextStyle(fontSize: 10, color: Colors.white54),
            ),
          ],
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    const proteinGoal = 150;
    const carbsGoal = 220;
    const fatGoal = 70;
    final remainingCalories = _dailyCalorieGoal - _totalCalories;
    final calorieProgress = _totalCalories / _dailyCalorieGoal;

    return Scaffold(
      backgroundColor: Colors.black,
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 16, 20, 0),
                child: Row(
                  children: [
                    GestureDetector(
                      onTap: () {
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
                          border: Border.all(color: Colors.white.withOpacity(0.1)),
                        ),
                        child: const Icon(Icons.arrow_back, color: Colors.white, size: 20),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          const SizedBox(height: 4),
                          Text(
                            'Track your daily macros',
                            style: TextStyle(
                              fontSize: 13,
                              color: Colors.white.withOpacity(0.6),
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                    ),
                    _buildAnimatedAddButton(),
                    const SizedBox(width: 8),
                    _buildScanButton(),
                  ],
                ).animate().fadeIn().slideY(begin: -0.1),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: AnimatedBuilder(
                  animation: Listenable.merge([_pulseController, _glowController]),
                  builder: (_, __) {
                    return MouseRegion(
                      onEnter: (_) => setState(() => _isRingHovered = true),
                      onExit: (_) => setState(() => _isRingHovered = false),
                      child: AnimatedContainer(
                        duration: 300.ms,
                        curve: Curves.easeOut,
                        transform: _isRingHovered 
                            ? Matrix4.diagonal3Values(1.02, 1.02, 1.0)
                            : Matrix4.identity(),
                        child: GlassCard(
                          borderColor: const Color(0xFFFF6600).withOpacity(0.4),
                          child: Stack(
                            children: [
                              Positioned(
                                top: -20,
                                right: -20,
                                child: Container(
                                  width: 80,
                                  height: 80,
                                  decoration: BoxDecoration(
                                    shape: BoxShape.circle,
                                    gradient: RadialGradient(
                                      colors: [
                                        const Color(0xFFFF6600).withOpacity(0.1 + _glowController.value * 0.05),
                                        Colors.transparent,
                                      ],
                                    ),
                                  ),
                                ),
                              ),
                              Row(
                                children: [
                                  AnimatedScale(
                                    duration: 300.ms,
                                    scale: _isRingHovered ? 1.05 : 1.0,
                                    child: ProgressRing(
                                      progress: calorieProgress.clamp(0.0, 1.0),
                                      size: 110,
                                      strokeWidth: 8,
                                      color: const Color(0xFFFF6600),
                                      child: Column(
                                        mainAxisAlignment: MainAxisAlignment.center,
                                        children: [
                                          Text(
                                            '$_totalCalories',
                                            style: TextStyle(
                                              fontSize: _isRingHovered ? 24 : 20,
                                              fontWeight: FontWeight.w900,
                                              color: Colors.white,
                                            ),
                                          ),
                                          const Text(
                                            'kcal',
                                            style: TextStyle(fontSize: 10, color: Colors.white54),
                                          ),
                                        ],
                                      ),
                                    ),
                                  ),
                                  const SizedBox(width: 16),
                                  Expanded(
                                    child: Column(
                                      crossAxisAlignment: CrossAxisAlignment.start,
                                      children: [
                                        GestureDetector(
                                          onTap: _showCalorieGoalDialog,
                                          child: Container(
                                            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                                            decoration: BoxDecoration(
                                              color: const Color(0xFFFF6600).withOpacity(0.2),
                                              borderRadius: BorderRadius.circular(20),
                                            ),
                                            child: Row(
                                              mainAxisSize: MainAxisSize.min,
                                              children: [
                                                const Icon(Icons.edit, size: 12, color: Color(0xFFFF6600)),
                                                const SizedBox(width: 4),
                                                Text(
                                                  'Goal: $_dailyCalorieGoal kcal',
                                                  style: const TextStyle(
                                                    fontSize: 10,
                                                    color: Color(0xFFFF6600),
                                                    fontWeight: FontWeight.w600,
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        ),
                                        const SizedBox(height: 12),
                                        _buildMacroRow(
                                          'PROTEIN', 
                                          _protein, 
                                          proteinGoal, 
                                          const Color(0xFF00F0FF),
                                          '${_protein}g',
                                          _hoveredMacro == 'protein',
                                          () => setState(() => _hoveredMacro = 'protein'),
                                          () => setState(() => _hoveredMacro = ''),
                                        ),
                                        const SizedBox(height: 12),
                                        _buildMacroRow(
                                          'CARBS', 
                                          _carbs, 
                                          carbsGoal, 
                                          const Color(0xFF00FF66),
                                          '${_carbs}g',
                                          _hoveredMacro == 'carbs',
                                          () => setState(() => _hoveredMacro = 'carbs'),
                                          () => setState(() => _hoveredMacro = ''),
                                        ),
                                        const SizedBox(height: 12),
                                        _buildMacroRow(
                                          'FATS', 
                                          _fat, 
                                          fatGoal, 
                                          const Color(0xFFFF6600),
                                          '${_fat}g',
                                          _hoveredMacro == 'fats',
                                          () => setState(() => _hoveredMacro = 'fats'),
                                          () => setState(() => _hoveredMacro = ''),
                                        ),
                                        const SizedBox(height: 12),
                                        Container(
                                          padding: const EdgeInsets.all(8),
                                          decoration: BoxDecoration(
                                            gradient: LinearGradient(
                                              colors: remainingCalories > 0 
                                                  ? [Colors.white.withOpacity(0.05), Colors.transparent]
                                                  : [const Color(0xFFFF6600).withOpacity(0.15), Colors.transparent],
                                            ),
                                            borderRadius: BorderRadius.circular(8),
                                            border: Border.all(
                                              color: remainingCalories > 0 
                                                  ? Colors.white.withOpacity(0.1)
                                                  : const Color(0xFFFF6600).withOpacity(0.3),
                                            ),
                                          ),
                                          child: Row(
                                            children: [
                                              Icon(
                                                remainingCalories > 0 ? Icons.check_circle : Icons.warning,
                                                color: remainingCalories > 0 ? const Color(0xFF00FF66) : const Color(0xFFFF6600),
                                                size: 14,
                                              ),
                                              const SizedBox(width: 6),
                                              Text(
                                                remainingCalories > 0 
                                                    ? '$remainingCalories kcal remaining'
                                                    : 'Goal reached! 🎉',
                                                style: TextStyle(
                                                  fontSize: 11,
                                                  color: remainingCalories > 0 ? Colors.white70 : const Color(0xFFFF6600),
                                                  fontWeight: FontWeight.w600,
                                                ),
                                              ),
                                            ],
                                          ),
                                        ),
                                      ],
                                    ),
                                  ),
                                ],
                              ),
                            ],
                          ),
                        ),
                      ),
                    );
                  },
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GlassCard(
                  borderColor: const Color(0xFF00F0FF).withOpacity(0.3),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Row(
                        children: [
                          Container(
                            width: 4,
                            height: 20,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                colors: [Color(0xFF00F0FF), Color(0xFF0066FF)],
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'WEEKLY TREND',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                          const Spacer(),
                          Container(
                            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                            decoration: BoxDecoration(
                              color: const Color(0xFF00F0FF).withOpacity(0.1),
                              borderRadius: BorderRadius.circular(12),
                              border: Border.all(color: const Color(0xFF00F0FF).withOpacity(0.2)),
                            ),
                            child: Text(
                              'Goal: $_dailyCalorieGoal kcal',
                              style: const TextStyle(fontSize: 9, color: Color(0xFF00F0FF)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 4),
                      const Text(
                        'Track your calorie intake over time',
                        style: TextStyle(fontSize: 11, color: Colors.white54),
                      ),
                      const SizedBox(height: 20),
                      SizedBox(
                        height: 200,
                        child: LineChart(
                          LineChartData(
                            lineBarsData: [
                              LineChartBarData(
                                spots: _weeklyCalories.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.toDouble())).toList(),
                                isCurved: true,
                                curveSmoothness: 0.3,
                                color: const Color(0xFFFF6600),
                                barWidth: 3,
                                dotData: FlDotData(
                                  show: true,
                                  getDotPainter: (spot, percent, barData, index) => FlDotCirclePainter(
                                    radius: 4,
                                    color: const Color(0xFFFF6600),
                                    strokeWidth: 2,
                                    strokeColor: Colors.black,
                                  ),
                                ),
                                belowBarData: BarAreaData(
                                  show: true,
                                  gradient: LinearGradient(
                                    begin: Alignment.topCenter,
                                    end: Alignment.bottomCenter,
                                    colors: [
                                      const Color(0xFFFF6600).withOpacity(0.3),
                                      const Color(0xFFFF6600).withOpacity(0.01),
                                    ],
                                  ),
                                ),
                              ),
                              LineChartBarData(
                                spots: _weeklyGoals.asMap().entries.map((e) => FlSpot(e.key.toDouble(), e.value.toDouble())).toList(),
                                isCurved: false,
                                color: const Color(0xFF00F0FF).withOpacity(0.4),
                                barWidth: 1,
                                dashArray: [6, 4],
                                dotData: FlDotData(show: false),
                              ),
                            ],
                            gridData: FlGridData(
                              show: true,
                              drawHorizontalLine: true,
                              drawVerticalLine: false,
                              getDrawingHorizontalLine: (value) => FlLine(
                                color: Colors.white.withOpacity(0.05),
                                strokeWidth: 1,
                              ),
                            ),
                            borderData: FlBorderData(
                              show: true,
                              border: Border(
                                bottom: BorderSide(color: Colors.white.withOpacity(0.1), width: 0.5),
                                left: BorderSide(color: Colors.white.withOpacity(0.1), width: 0.5),
                              ),
                            ),
                            titlesData: FlTitlesData(
                              leftTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  reservedSize: 40,
                                  getTitlesWidget: (value, _) => Text(
                                    '${value.toInt()}',
                                    style: const TextStyle(fontSize: 10, color: Colors.white38),
                                  ),
                                ),
                              ),
                              rightTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              topTitles: const AxisTitles(sideTitles: SideTitles(showTitles: false)),
                              bottomTitles: AxisTitles(
                                sideTitles: SideTitles(
                                  showTitles: true,
                                  getTitlesWidget: (value, _) {
                                    const days = ['Mon', 'Tue', 'Wed', 'Thu', 'Fri', 'Sat', 'Sun'];
                                    if (value.toInt() < 0 || value.toInt() >= days.length) return const SizedBox();
                                    return Padding(
                                      padding: const EdgeInsets.only(top: 8),
                                      child: Text(
                                        days[value.toInt()],
                                        style: const TextStyle(fontSize: 10, color: Colors.white54),
                                      ),
                                    );
                                  },
                                ),
                              ),
                            ),
                            minX: 0,
                            maxX: 6,
                            minY: 0,
                            maxY: (_weeklyCalories.reduce((a, b) => a > b ? a : b).toDouble() + 500),
                            lineTouchData: LineTouchData(
                              touchTooltipData: LineTouchTooltipData(
                                getTooltipColor: (_) => const Color(0xFF1A1A2E),
                                getTooltipItems: (spots) => spots.map((spot) => LineTooltipItem(
                                  '${spot.y.toInt()} kcal',
                                  const TextStyle(color: Color(0xFFFF6600), fontWeight: FontWeight.bold, fontSize: 12),
                                )).toList(),
                              ),
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(20, 20, 20, 8),
                child: Row(
                  children: [
                    Container(
                      width: 4,
                      height: 18,
                      decoration: BoxDecoration(
                        gradient: const LinearGradient(
                          colors: [Color(0xFFFF6600), Color(0xFFFF006E)],
                        ),
                        borderRadius: BorderRadius.circular(2),
                      ),
                    ),
                    const SizedBox(width: 10),
                    const Text(
                      'TODAY\'S MEALS',
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        color: Colors.white,
                        letterSpacing: 1,
                      ),
                    ),
                    const Spacer(),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6600).withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                      ),
                      child: Text(
                        '${_meals.length} meals',
                        style: const TextStyle(fontSize: 11, color: Color(0xFFFF6600)),
                      ),
                    ),
                  ],
                ),
              ),
            ),

            if (_meals.isEmpty)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(20),
                  child: Center(
                    child: Column(
                      children: [
                        Icon(Icons.restaurant, size: 48, color: Colors.white.withOpacity(0.2)),
                        const SizedBox(height: 12),
                        Text(
                          'No meals added yet',
                          style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 14),
                        ),
                        const SizedBox(height: 8),
                        Text(
                          'Tap + to add your first meal',
                          style: TextStyle(color: Colors.white.withOpacity(0.3), fontSize: 12),
                        ),
                      ],
                    ),
                  ),
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate(
                  (ctx, i) => GestureDetector(
                    onTap: () => _showMealDetails(_meals[i]),
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
                      child: _buildMealCard(_meals[i]),
                    ),
                  ),
                  childCount: _meals.length,
                ),
              ),

            const SliverToBoxAdapter(child: SizedBox(height: 80)),
          ],
        ),
      ),
    );
  }

  Widget _buildMacroRow(
    String label,
    int current,
    int goal,
    Color color,
    String display,
    bool isHovered,
    VoidCallback onEnter,
    VoidCallback onExit,
  ) {
    final progress = current / goal;
    return MouseRegion(
      onEnter: (_) => onEnter(),
      onExit: (_) => onExit(),
      child: AnimatedContainer(
        duration: 200.ms,
        padding: EdgeInsets.all(isHovered ? 8 : 0),
        decoration: BoxDecoration(
          color: isHovered ? color.withOpacity(0.1) : Colors.transparent,
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Text(label, style: const TextStyle(fontSize: 11, color: Colors.white54, fontWeight: FontWeight.w600)),
                const Spacer(),
                Text(display, style: TextStyle(fontSize: 12, fontWeight: FontWeight.w700, color: color)),
              ],
            ),
            const SizedBox(height: 6),
            ClipRRect(
              borderRadius: BorderRadius.circular(4),
              child: LinearProgressIndicator(
                value: progress.clamp(0.0, 1.0),
                backgroundColor: color.withOpacity(0.1),
                valueColor: AlwaysStoppedAnimation(color),
                minHeight: 6,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildAnimatedAddButton() {
    return GestureDetector(
      onTap: _showAddMealDialog,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFFFF6600), Color(0xFFFF006E)],
          ),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFFFF6600).withOpacity(0.4),
              blurRadius: 12,
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.add_rounded, color: Colors.white, size: 18),
            SizedBox(width: 6),
            Text(
              'ADD MEAL',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    ).animate().scale(duration: 300.ms).then().shimmer(duration: 1500.ms);
  }

  // ✅ FIXED: _buildScanButton with proper refresh
  Widget _buildScanButton() {
    return GestureDetector(
      onTap: () async {
        final canUpload = await UsageTracker.canUploadFoodPic();
        if (!canUpload) {
          _showLimitReachedDialog();
          return;
        }
        
        // ✅ Navigate and wait for result
        final food = await Navigator.push(
          context,
          MaterialPageRoute(
            builder: (context) => ScannerScreen(
              onFoodScanned: (scannedFood) async {
                // This will be called when food is scanned
                _addScannedFood(scannedFood);
                await UsageTracker.incrementFoodPics();
              },
            ),
          ),
        );
        
        // ✅ If food was returned, refresh everything
        if (food != null && mounted) {
          await _loadSavedMeals();
          setState(() {});
          print('✅ Nutrition screen refreshed after scan');
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
            colors: [Color(0xFF00F0FF), Color(0xFF0066FF)],
          ),
          borderRadius: BorderRadius.circular(30),
          boxShadow: [
            BoxShadow(
              color: const Color(0xFF00F0FF).withOpacity(0.4),
              blurRadius: 12,
            ),
          ],
        ),
        child: const Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(Icons.qr_code_scanner, color: Colors.white, size: 18),
            SizedBox(width: 6),
            Text(
              'SCAN',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w700,
                color: Colors.white,
                letterSpacing: 1,
              ),
            ),
          ],
        ),
      ),
    ).animate().scale(duration: 300.ms);
  }

  Widget _buildMealCard(_Meal meal) {
    return GlassCard(
      borderColor: const Color(0xFFFF6600).withOpacity(0.2),
      child: Column(
        children: [
          Row(
            children: [
              Container(
                width: 50,
                height: 50,
                decoration: BoxDecoration(
                  gradient: LinearGradient(
                    colors: [const Color(0xFFFF6600).withOpacity(0.2), const Color(0xFFFF006E).withOpacity(0.1)],
                  ),
                  borderRadius: BorderRadius.circular(16),
                ),
                child: Center(
                  child: Text(meal.emoji, style: const TextStyle(fontSize: 24)),
                ),
              ),
              const SizedBox(width: 14),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      meal.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w800,
                        color: Colors.white,
                        letterSpacing: 0.5,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Row(
                      children: [
                        const Icon(Icons.access_time, size: 10, color: Colors.white54),
                        const SizedBox(width: 4),
                        Text(
                          meal.time,
                          style: const TextStyle(fontSize: 11, color: Colors.white54),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
              Container(
                padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
                decoration: BoxDecoration(
                  gradient: const LinearGradient(
                    colors: [Color(0xFFFF6600), Color(0xFFFF006E)],
                  ),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  '${meal.calories}',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: Colors.white,
                  ),
                ),
              ),
            ],
          ),
          const SizedBox(height: 16),
          ...meal.foods.map((food) => Padding(
            padding: const EdgeInsets.only(bottom: 10),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: Colors.white.withOpacity(0.03),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: Colors.white.withOpacity(0.05)),
              ),
              child: Row(
                children: [
                  Text(food.emoji, style: const TextStyle(fontSize: 20)),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          food.name,
                          style: const TextStyle(
                            fontSize: 13,
                            fontWeight: FontWeight.w600,
                            color: Colors.white70,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Row(
                          children: [
                            _buildMacroChip('P', food.protein, const Color(0xFF00F0FF)),
                            const SizedBox(width: 8),
                            _buildMacroChip('C', food.carbs, const Color(0xFF00FF66)),
                            const SizedBox(width: 8),
                            _buildMacroChip('F', food.fat, const Color(0xFFFF6600)),
                          ],
                        ),
                      ],
                    ),
                  ),
                  Text(
                    '${food.calories}',
                    style: const TextStyle(
                      fontSize: 14,
                      fontWeight: FontWeight.w800,
                      color: Color(0xFFFF6600),
                    ),
                  ),
                  const Text(' kcal', style: TextStyle(fontSize: 10, color: Colors.white38)),
                ],
              ),
            ),
          )),
        ],
      ),
    );
  }

  Widget _buildMacroChip(String letter, int value, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: color.withOpacity(0.15),
        borderRadius: BorderRadius.circular(4),
      ),
      child: Text(
        '$letter: $value',
        style: TextStyle(
          fontSize: 9,
          fontWeight: FontWeight.w600,
          color: color,
        ),
      ),
    );
  }
}

class _Meal {
  final String name, time, emoji;
  final int calories;
  final List<_Food> foods;
  _Meal(this.name, this.time, this.calories, this.foods, this.emoji);
}

class _Food {
  final String name, emoji;
  final int calories, carbs, protein, fat;
  _Food(this.name, this.calories, this.carbs, this.protein, this.fat, this.emoji);
}