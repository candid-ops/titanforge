import 'package:cloud_firestore/cloud_firestore.dart';

class UserModel {
  final String id;
  final String name;
  final String email;
  final int xp;
  final int workouts;
  final int streak;
  final String avatar;
  final bool isActive;
  final DateTime joinDate;
  final DateTime lastActive;

  UserModel({
    required this.id,
    required this.name,
    required this.email,
    required this.xp,
    required this.workouts,
    required this.streak,
    required this.avatar,
    required this.isActive,
    required this.joinDate,
    required this.lastActive,
  });

  factory UserModel.fromFirestore(Map<String, dynamic> data, String id) {
    return UserModel(
      id: id,
      name: data['name'] ?? 'Unknown User',
      email: data['email'] ?? 'no-email@example.com',
      xp: data['xp'] ?? 0,
      workouts: data['workouts'] ?? 0,
      streak: data['streak'] ?? 0,
      avatar: (data['name'] ?? 'U').toString().substring(0, 1).toUpperCase(),
      isActive: data['isActive'] ?? true,
      joinDate: (data['joinDate'] as Timestamp?)?.toDate() ?? DateTime.now(),
      lastActive: (data['lastActive'] as Timestamp?)?.toDate() ?? DateTime.now(),
    );
  }

  Map<String, dynamic> toFirestore() {
    return {
      'name': name,
      'email': email,
      'xp': xp,
      'workouts': workouts,
      'streak': streak,
      'isActive': isActive,
      'joinDate': Timestamp.fromDate(joinDate),
      'lastActive': Timestamp.fromDate(lastActive),
    };
  }
}