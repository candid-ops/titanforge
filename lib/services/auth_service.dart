import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:google_sign_in/google_sign_in.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:shared_preferences/shared_preferences.dart';

class AuthService {
  final FirebaseAuth _auth = FirebaseAuth.instance;
  final GoogleSignIn _googleSignIn = GoogleSignIn();

  // Get current user
  User? get currentUser => _auth.currentUser;
  
  Stream<User?> get user => _auth.authStateChanges();

  // Check if email is verified
  bool isEmailVerified() {
    final user = _auth.currentUser;
    return user != null && user.emailVerified;
  }

  // Send verification email
  Future<void> sendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  // Reload user to get updated emailVerified status
  Future<void> reloadUser() async {
    await _auth.currentUser?.reload();
  }

  // Sign in with email
  Future<User?> signInWithEmail(String email, String password) async {
    try {
      final result = await _auth.signInWithEmailAndPassword(
        email: email,
        password: password,
      );
      return result.user;
    } on FirebaseAuthException catch (e) {
      rethrow;
    }
  }

  // ✅ FIXED: Register with email - ADDED isPremium: false
  Future<User?> registerWithEmail(String email, String password, String name) async {
    final result = await _auth.createUserWithEmailAndPassword(
      email: email,
      password: password,
    );
    
    if (result.user != null) {
      // Save user to Firestore with isPremium: false
      await FirebaseFirestore.instance
          .collection('users')
          .doc(result.user!.uid)
          .set({
            'name': name,
            'email': email,
            'xp': 0,
            'workouts': 0,
            'streak': 0,
            'isActive': true,
            'role': 'user',
            'isPremium': false,  // ✅ ADDED - New users are NOT premium
            'isEmailVerified': false,
            'joinDate': FieldValue.serverTimestamp(),
            'createdAt': FieldValue.serverTimestamp(),
          });
      
      await result.user?.updateDisplayName(name);
      await result.user?.reload();
    }
    
    return result.user;
  }

  // ✅ FIXED: Sign in with Google - ADDED isPremium: false
  Future<User?> signInWithGoogle() async {
    try {
      UserCredential result;
      
      if (kIsWeb) {
        final provider = GoogleAuthProvider();
        provider.addScope('email');
        provider.addScope('profile');
        
        result = await _auth.signInWithPopup(provider);
      } else {
        final GoogleSignInAccount? googleUser = await _googleSignIn.signIn();
        if (googleUser == null) return null;

        final GoogleSignInAuthentication googleAuth = await googleUser.authentication;
        
        final credential = GoogleAuthProvider.credential(
          accessToken: googleAuth.accessToken,
          idToken: googleAuth.idToken,
        );
        
        result = await _auth.signInWithCredential(credential);
      }
      
      if (result.user != null) {
        final doc = await FirebaseFirestore.instance
            .collection('users')
            .doc(result.user!.uid)
            .get();
        
        if (!doc.exists) {
          await FirebaseFirestore.instance
              .collection('users')
              .doc(result.user!.uid)
              .set({
                'name': result.user!.displayName ?? result.user!.email?.split('@')[0] ?? 'User',
                'email': result.user!.email,
                'xp': 0,
                'workouts': 0,
                'streak': 0,
                'isActive': true,
                'role': 'user',
                'isPremium': false,  // ✅ ADDED - Google users start as non-premium
                'isEmailVerified': true,
                'joinDate': FieldValue.serverTimestamp(),
                'createdAt': FieldValue.serverTimestamp(),
              });
        }
      }
      
      return result.user;
    } catch (e) {
      print('Google sign in error: $e');
      return null;
    }
  }

  // Sign in with Google silently
  Future<User?> signInWithGoogleSilent() async {
    if (!kIsWeb) return null;
    
    try {
      final user = _auth.currentUser;
      if (user != null) return user;
      
      final provider = GoogleAuthProvider();
      final result = await _auth.signInWithPopup(provider);
      return result.user;
    } catch (e) {
      print('Silent sign in error: $e');
      return null;
    }
  }

  // Resend verification email
  Future<void> resendVerificationEmail() async {
    final user = _auth.currentUser;
    if (user != null && !user.emailVerified) {
      await user.sendEmailVerification();
    }
  }

  // Reset password
  Future<void> resetPassword(String email) async {
    await _auth.sendPasswordResetEmail(email: email);
  }

  // Sign out
  Future<void> signOut() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.remove('profile_image_url');
    await prefs.remove('last_user_id');
    await prefs.remove('user_name');
    await prefs.remove('user_email');
    
    if (kIsWeb) {
      await _auth.signOut();
    } else {
      await _googleSignIn.signOut();
      await _auth.signOut();
    }
  }
}