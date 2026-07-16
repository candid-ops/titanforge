import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';

class UsageTracker {
  static final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  
  // Free tier limits
  static const int maxNovaMessagesPerDay = 4;
  static const int maxFoodPicsPerDay = 2;
  static const int maxBodyPicsPerDay = 2;
  
  // Get current user's usage for today
  static Future<Map<String, dynamic>> getTodayUsage() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return {};
    
    final today = _getTodayDateString();
    final docRef = _firestore.collection('user_usage').doc(user.uid);
    final doc = await docRef.get();
    
    if (!doc.exists) {
      final initialData = {
        'userId': user.uid,
        'date': today,
        'novaMessages': 0,
        'foodPics': 0,
        'bodyPics': 0,
        'lastResetDate': FieldValue.serverTimestamp(),
      };
      await docRef.set(initialData);
      return initialData;
    }
    
    final data = doc.data()!;
    
    if (data['date'] != today) {
      final resetData = {
        'userId': user.uid,
        'date': today,
        'novaMessages': 0,
        'foodPics': 0,
        'bodyPics': 0,
        'lastResetDate': FieldValue.serverTimestamp(),
      };
      await docRef.set(resetData);
      return resetData;
    }
    
    return data;
  }
  
  static Future<bool> canSendNovaMessage() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    
    final isPremium = await _isUserPremium(user.uid);
    if (isPremium) return true;
    
    final usage = await getTodayUsage();
    final messagesUsed = (usage['novaMessages'] as num?)?.toInt() ?? 0;
    
    return messagesUsed < maxNovaMessagesPerDay;
  }
  
  static Future<bool> canUploadFoodPic() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    
    final isPremium = await _isUserPremium(user.uid);
    if (isPremium) return true;
    
    final usage = await getTodayUsage();
    final picsUsed = (usage['foodPics'] as num?)?.toInt() ?? 0;
    
    return picsUsed < maxFoodPicsPerDay;
  }
  
  static Future<bool> canUploadBodyPic() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return false;
    
    final isPremium = await _isUserPremium(user.uid);
    if (isPremium) return true;
    
    final usage = await getTodayUsage();
    final picsUsed = (usage['bodyPics'] as num?)?.toInt() ?? 0;
    
    return picsUsed < maxBodyPicsPerDay;
  }
  
  static Future<void> incrementNovaMessages() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    
    final isPremium = await _isUserPremium(user.uid);
    if (isPremium) return;
    
    final today = _getTodayDateString();
    final docRef = _firestore.collection('user_usage').doc(user.uid);
    
    await docRef.set({
      'userId': user.uid,
      'date': today,
      'novaMessages': FieldValue.increment(1),
    }, SetOptions(merge: true));
  }
  
  static Future<void> incrementFoodPics() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    
    final isPremium = await _isUserPremium(user.uid);
    if (isPremium) return;
    
    final today = _getTodayDateString();
    final docRef = _firestore.collection('user_usage').doc(user.uid);
    
    await docRef.set({
      'userId': user.uid,
      'date': today,
      'foodPics': FieldValue.increment(1),
    }, SetOptions(merge: true));
  }
  
  static Future<void> incrementBodyPics() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return;
    
    final isPremium = await _isUserPremium(user.uid);
    if (isPremium) return;
    
    final today = _getTodayDateString();
    final docRef = _firestore.collection('user_usage').doc(user.uid);
    
    await docRef.set({
      'userId': user.uid,
      'date': today,
      'bodyPics': FieldValue.increment(1),
    }, SetOptions(merge: true));
  }
  
  static Future<Map<String, int>> getRemainingCounts() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) return {};
    
    final isPremium = await _isUserPremium(user.uid);
    if (isPremium) {
      return {
        'novaMessages': -1,
        'foodPics': -1,
        'bodyPics': -1,
      };
    }
    
    final usage = await getTodayUsage();
    
    return {
      'novaMessages': maxNovaMessagesPerDay - ((usage['novaMessages'] as num?)?.toInt() ?? 0),
      'foodPics': maxFoodPicsPerDay - ((usage['foodPics'] as num?)?.toInt() ?? 0),
      'bodyPics': maxBodyPicsPerDay - ((usage['bodyPics'] as num?)?.toInt() ?? 0),
    };
  }
  
  static Future<bool> _isUserPremium(String userId) async {
    try {
      final userDoc = await _firestore.collection('users').doc(userId).get();
      return userDoc.data()?['isPremium'] == true;
    } catch (e) {
      return false;
    }
  }
  
  static String _getTodayDateString() {
    final now = DateTime.now();
    return '${now.year}-${now.month.toString().padLeft(2, '0')}-${now.day.toString().padLeft(2, '0')}';
  }
}