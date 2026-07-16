import 'dart:io';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'dart:convert';
import '../../../core/constants/app_secrets.dart';

class GalleryService {
  final FirebaseFirestore _firestore = FirebaseFirestore.instance;
  final FirebaseAuth _auth = FirebaseAuth.instance;
  
  final String _cloudName = AppSecrets.cloudinaryCloudName;
  final String _uploadPreset = AppSecrets.cloudinaryUploadPreset;

  // Upload image with AI data
  Future<Map<String, dynamic>?> uploadImage({
    required XFile imageFile,
    required String category,
    required String title,
    String? description,
    Map<String, dynamic>? aiData,
  }) async {
    try {
      final user = _auth.currentUser;
      if (user == null) return null;

      String imageUrl;

      if (kIsWeb) {
        final bytes = await imageFile.readAsBytes();
        final base64Image = 'data:image/jpeg;base64,${base64Encode(bytes)}';
        
        final request = http.MultipartRequest(
          'POST',
          Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload'),
        );
        
        request.fields['file'] = base64Image;
        request.fields['upload_preset'] = _uploadPreset;
        request.fields['folder'] = 'gallery/$category';
        request.fields['quality'] = 'auto:good';
        request.fields['fetch_format'] = 'auto';
        request.fields['flags'] = 'progressive';
        
        final response = await request.send();
        final responseData = await response.stream.bytesToString();
        final jsonResponse = json.decode(responseData);
        
        if (response.statusCode != 200) {
          throw Exception('Upload failed: ${response.statusCode}');
        }
        
        imageUrl = jsonResponse['secure_url'];
      } else {
        final request = http.MultipartRequest(
          'POST',
          Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload'),
        );
        
        request.files.add(await http.MultipartFile.fromPath('file', imageFile.path));
        request.fields['upload_preset'] = _uploadPreset;
        request.fields['folder'] = 'gallery/$category';
        request.fields['quality'] = 'auto:good';
        request.fields['fetch_format'] = 'auto';
        request.fields['flags'] = 'progressive';
        
        final response = await request.send();
        final responseData = await response.stream.bytesToString();
        final jsonResponse = json.decode(responseData);
        
        if (response.statusCode != 200) {
          throw Exception('Upload failed: ${response.statusCode}');
        }
        
        imageUrl = jsonResponse['secure_url'];
      }

      final docRef = await _firestore.collection('gallery').add({
        'userId': user.uid,
        'imageUrl': imageUrl,
        'category': category,
        'title': title,
        'description': description ?? '',
        'aiData': aiData ?? {},
        'createdAt': FieldValue.serverTimestamp(),
      });

      return {
        'id': docRef.id,
        'imageUrl': imageUrl,
        'category': category,
        'title': title,
        'description': description,
        'aiData': aiData ?? {},
        'createdAt': DateTime.now(),
      };
    } catch (e) {
      print('Upload error: $e');
      return null;
    }
  }

  // Get optimized image URL for display
  String getOptimizedImageUrl(String originalUrl, {int width = 400, int quality = 85}) {
    if (!originalUrl.contains('cloudinary.com')) {
      return originalUrl;
    }
    return '$originalUrl?q=$quality&w=$width&c=limit&f=auto';
  }

  // Get full quality image URL for viewing
  String getFullQualityImageUrl(String originalUrl) {
    if (!originalUrl.contains('cloudinary.com')) {
      return originalUrl;
    }
    return '$originalUrl?q=100&f=auto';
  }

  // Get all gallery images for current user
  Stream<List<Map<String, dynamic>>> getImages({String? category}) {
    final user = _auth.currentUser;
    if (user == null) return Stream.value([]);

    Query query = _firestore
        .collection('gallery')
        .where('userId', isEqualTo: user.uid)
        .orderBy('createdAt', descending: true);

    if (category != null && category.isNotEmpty) {
      query = query.where('category', isEqualTo: category);
    }

    return query.snapshots().map((snapshot) {
      final List<Map<String, dynamic>> images = [];
      for (final doc in snapshot.docs) {
        final data = doc.data() as Map<String, dynamic>;
        
        // Convert aiData properly from dynamic to Map<String, dynamic>
        Map<String, dynamic> aiData = {};
        final aiDataRaw = data['aiData'];
        if (aiDataRaw != null && aiDataRaw is Map) {
          aiData = Map<String, dynamic>.from(aiDataRaw);
        }
        
        images.add({
          'id': doc.id,
          'imageUrl': data['imageUrl'] ?? '',
          'category': data['category'] ?? 'general',
          'title': data['title'] ?? 'Untitled',
          'description': data['description'] ?? '',
          'aiData': aiData,
          'createdAt': (data['createdAt'] as Timestamp?)?.toDate() ?? DateTime.now(),
        });
      }
      return images;
    });
  }

  // Delete an image
  Future<bool> deleteImage(String imageId) async {
    try {
      await _firestore.collection('gallery').doc(imageId).delete();
      return true;
    } catch (e) {
      print('Delete error: $e');
      return false;
    }
  }
}