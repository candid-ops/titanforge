// lib/services/meal_storage_service.dart
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class MealStorageService {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // Get current user ID
  static String? get _userId => FirebaseAuth.instance.currentUser?.uid;
  
  // Get meals collection for current user
  static CollectionReference get _mealsCollection {
    if (_userId == null) {
      throw Exception('User not logged in');
    }
    return _firestore.collection('users').doc(_userId!).collection('meals');
  }
  
  // Get totals document for current user
  static DocumentReference get _totalsDoc {
    if (_userId == null) {
      throw Exception('User not logged in');
    }
    return _firestore.collection('users').doc(_userId!).collection('metadata').doc('totals');
  }
  
  // Get daily reset document
  static DocumentReference get _resetDoc {
    if (_userId == null) {
      throw Exception('User not logged in');
    }
    return _firestore.collection('users').doc(_userId!).collection('metadata').doc('daily');
  }
  
  // 👇 NEW: Save calorie goal
  static Future<void> saveCalorieGoal(int goal) async {
    if (_userId == null) return;
    
    try {
      await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('metadata')
          .doc('calorie_goal')
          .set({
        'goal': goal,
        'updatedAt': Timestamp.now(),
      });
    } catch (e) {
      print('Error saving calorie goal: $e');
    }
  }
  
  // 👇 NEW: Load calorie goal
  static Future<int> loadCalorieGoal() async {
    if (_userId == null) return 2200;
    
    try {
      final doc = await _firestore
          .collection('users')
          .doc(_userId!)
          .collection('metadata')
          .doc('calorie_goal')
          .get();
      
      if (doc.exists) {
        final data = doc.data() as Map<String, dynamic>?;
        return data?['goal'] as int? ?? 2200;
      }
      return 2200;
    } catch (e) {
      print('Error loading calorie goal: $e');
      return 2200;
    }
  }
  
  // Check if we need to reset for new day
  static Future<bool> shouldReset() async {
    if (_userId == null) return true;
    
    try {
      final doc = await _resetDoc.get();
      final data = doc.data() as Map<String, dynamic>?;
      
      if (data == null) return true;
      
      final lastReset = data['lastReset'] as Timestamp?;
      
      if (lastReset == null) return true;
      
      final lastResetDate = lastReset.toDate();
      final today = DateTime.now();
      
      return today.year != lastResetDate.year ||
             today.month != lastResetDate.month ||
             today.day != lastResetDate.day;
    } catch (e) {
      print('Error checking reset: $e');
      return true;
    }
  }
  
  // Reset daily data
  static Future<void> resetDailyData() async {
    if (_userId == null) return;
    
    try {
      final today = DateTime.now();
      final todayStart = DateTime(today.year, today.month, today.day);
      
      // Delete today's meals
      final meals = await _mealsCollection
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
          .get();
      
      for (final meal in meals.docs) {
        await meal.reference.delete();
      }
      
      // Reset totals
      await _totalsDoc.set({
        'calories': 0,
        'protein': 0,
        'carbs': 0,
        'fat': 0,
        'lastUpdated': Timestamp.now(),
      });
      
      // Update last reset date
      await _resetDoc.set({
        'lastReset': Timestamp.now(),
      });
      
    } catch (e) {
      print('Error resetting daily data: $e');
    }
  }
  
  // Save all meals
  static Future<void> saveMeals(List<Map<String, dynamic>> meals) async {
    if (_userId == null) return;
    
    try {
      final today = DateTime.now();
      final todayStart = DateTime(today.year, today.month, today.day);
      
      // Delete existing meals for today
      final existingMeals = await _mealsCollection
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
          .get();
      
      for (final meal in existingMeals.docs) {
        await meal.reference.delete();
      }
      
      // Save new meals
      for (final meal in meals) {
        await _mealsCollection.add({
          'name': meal['name'],
          'time': meal['time'],
          'calories': meal['calories'],
          'emoji': meal['emoji'],
          'foods': meal['foods'],
          'protein': _calculateTotal(meal['foods'], 'protein'),
          'carbs': _calculateTotal(meal['foods'], 'carbs'),
          'fat': _calculateTotal(meal['foods'], 'fat'),
          'timestamp': Timestamp.now(),
        });
      }
    } catch (e) {
      print('Error saving meals: $e');
    }
  }
  
  // Load meals for today only
  static Future<List<Map<String, dynamic>>> loadMeals() async {
    if (_userId == null) return [];
    
    try {
      final today = DateTime.now();
      final todayStart = DateTime(today.year, today.month, today.day);
      
      final snapshot = await _mealsCollection
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
          .orderBy('timestamp', descending: false)
          .get();
      
      final List<Map<String, dynamic>> meals = [];
      
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        meals.add({
          'name': data['name'] ?? '',
          'time': data['time'] ?? '',
          'calories': data['calories'] ?? 0,
          'emoji': data['emoji'] ?? '🍽️',
          'foods': data['foods'] ?? [],
        });
      }
      
      return meals;
    } catch (e) {
      print('Error loading meals: $e');
      return [];
    }
  }
  
  // Load daily totals
  static Future<Map<String, int>> loadTotals() async {
    if (_userId == null) return {'calories': 0, 'protein': 0, 'carbs': 0, 'fat': 0};
    
    try {
      final today = DateTime.now();
      final todayStart = DateTime(today.year, today.month, today.day);
      
      final snapshot = await _mealsCollection
          .where('timestamp', isGreaterThanOrEqualTo: Timestamp.fromDate(todayStart))
          .get();
      
      int totalCalories = 0;
      int totalProtein = 0;
      int totalCarbs = 0;
      int totalFat = 0;
      
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        totalCalories += (data['calories'] as int? ?? 0);
        totalProtein += (data['protein'] as int? ?? 0);
        totalCarbs += (data['carbs'] as int? ?? 0);
        totalFat += (data['fat'] as int? ?? 0);
      }
      
      return {
        'calories': totalCalories,
        'protein': totalProtein,
        'carbs': totalCarbs,
        'fat': totalFat,
      };
    } catch (e) {
      print('Error loading totals: $e');
      return {'calories': 0, 'protein': 0, 'carbs': 0, 'fat': 0};
    }
  }
  
  // Save totals
  static Future<void> saveTotals(int calories, int protein, int carbs, int fat) async {
    if (_userId == null) return;
    
    try {
      await _totalsDoc.set({
        'calories': calories,
        'protein': protein,
        'carbs': carbs,
        'fat': fat,
        'lastUpdated': Timestamp.now(),
      });
    } catch (e) {
      print('Error saving totals: $e');
    }
  }
  
  // Helper function
  static int _calculateTotal(List<dynamic> foods, String nutrient) {
    int total = 0;
    for (final food in foods) {
      final value = food[nutrient] as int? ?? 0;
      total += value;
    }
    return total;
  }
}