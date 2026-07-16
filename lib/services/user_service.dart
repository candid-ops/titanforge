import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:titanforge_ai/features/dashboard/models/user_model.dart';
import '../models/user_model.dart';

class UserService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;

  Stream<List<UserModel>> getUsers() {
    return _firestore.collection('users').snapshots().map((snapshot) {
      return snapshot.docs.map((doc) => UserModel.fromFirestore(doc.data(), doc.id)).toList();
    });
  }

  Future<List<UserModel>> getUsersOnce() async {
    final snapshot = await _firestore.collection('users').get();
    return snapshot.docs.map((doc) => UserModel.fromFirestore(doc.data(), doc.id)).toList();
  }

  Future<void> addUser(UserModel user) async {
    await _firestore.collection('users').doc(user.id).set(user.toFirestore());
  }

  Future<void> updateUser(String userId, Map<String, dynamic> data) async {
    await _firestore.collection('users').doc(userId).update(data);
  }

  Future<void> deleteUser(String userId) async {
    await _firestore.collection('users').doc(userId).delete();
  }

  Future<int> getTotalUsers() async {
    final snapshot = await _firestore.collection('users').get();
    return snapshot.docs.length;
  }

  Future<int> getActiveUsers() async {
    final snapshot = await _firestore.collection('users').where('isActive', isEqualTo: true).get();
    return snapshot.docs.length;
  }

  Future<int> getTotalWorkouts() async {
    final snapshot = await _firestore.collection('workouts').get();
    return snapshot.docs.length;
  }
}