import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:image_picker/image_picker.dart';
import 'package:http/http.dart' as http;
import 'package:shared_preferences/shared_preferences.dart';
import 'dart:convert';
import '../../../core/widgets/glass_card.dart';
import '../../../core/constants/app_secrets.dart';
import '../../auth/presentation/login_screen.dart';
import '../../../services/auth_service.dart';

class ProfileScreen extends StatefulWidget {
  const ProfileScreen({super.key});

  @override
  State<ProfileScreen> createState() => _ProfileScreenState();
}

class _ProfileScreenState extends State<ProfileScreen> with TickerProviderStateMixin {
  final ImagePicker _imagePicker = ImagePicker();
  final AuthService _auth = AuthService();
  
  String? _profileImageUrl;
  bool _isUploading = false;
  User? _currentUser;
  
  final String _cloudName = AppSecrets.cloudinaryCloudName;
  final String _uploadPreset = AppSecrets.cloudinaryUploadPreset;
  
  int _streak = 0;
  int _xp = 0;
  int _workoutsThisWeek = 0;
  int _totalWorkouts = 0;
  
  double _weight = 78.5;
  double _height = 175;
  double _bodyFat = 18;
  
  final TextEditingController _weightController = TextEditingController();
  final TextEditingController _heightController = TextEditingController();
  final TextEditingController _bodyFatController = TextEditingController();

  late AnimationController _floatController;
  late Animation<double> _floatAnimation;

  @override
  void initState() {
    super.initState();
    _loadUserData();
    _loadProfileImage();
    _loadUserStats();
    _loadStreak();
    _weightController.text = _weight.toString();
    _heightController.text = _height.toString();
    _bodyFatController.text = _bodyFat.toString();

    _floatController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 3),
    )..repeat(reverse: true);

    _floatAnimation = Tween<double>(begin: 0, end: -10).animate(
      CurvedAnimation(parent: _floatController, curve: Curves.easeInOut),
    );
  }

  @override
  void dispose() {
    _floatController.dispose();
    super.dispose();
  }

  Future<void> _loadStreak() async {
    final user = _auth.currentUser;
    if (user == null) return;

    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      if (doc.exists) {
        final data = doc.data();
        setState(() {
          _streak = data?['streak'] ?? 0;
        });
      }
    } catch (e) {
      print('Error loading streak: $e');
    }
  }

  void _loadUserData() {
    _currentUser = _auth.currentUser;
    setState(() {});
  }

  Future<void> _loadUserStats() async {
    final user = _auth.currentUser;
    if (user == null) return;
    
    try {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      
      if (doc.exists) {
        final data = doc.data();
        setState(() {
          _streak = data?['streak'] ?? 0;
          _xp = data?['xp'] ?? 0;
          _totalWorkouts = data?['workouts'] ?? 0;
          _workoutsThisWeek = data?['workoutsThisWeek'] ?? 0;
          _weight = (data?['currentWeight'] ?? 78.5).toDouble();
          _height = (data?['height'] ?? 175).toDouble();
          _bodyFat = (data?['bodyFat'] ?? 18).toDouble();
        });
        
        _weightController.text = _weight.toString();
        _heightController.text = _height.toString();
        _bodyFatController.text = _bodyFat.toString();
      }
    } catch (e) {
      print('Error loading stats: $e');
    }
  }

  Future<void> _loadProfileImage() async {
    final prefs = await SharedPreferences.getInstance();
    
    final currentUserId = _currentUser?.uid;
    final lastUserId = prefs.getString('last_user_id');
    
    if (lastUserId != null && lastUserId != currentUserId) {
      await prefs.remove('profile_image_url');
      await prefs.remove('last_user_id');
      setState(() {
        _profileImageUrl = null;
      });
    }
    
    if (currentUserId != null) {
      await prefs.setString('last_user_id', currentUserId);
    }
    
    final savedUrl = prefs.getString('profile_image_url');
    if (savedUrl != null && savedUrl.isNotEmpty) {
      setState(() {
        _profileImageUrl = savedUrl;
      });
      return;
    }
    
    if (_currentUser != null) {
      final doc = await FirebaseFirestore.instance
          .collection('users')
          .doc(_currentUser!.uid)
          .get();
          
      if (doc.exists && doc.data()?['photoUrl'] != null && doc.data()!['photoUrl'].isNotEmpty) {
        setState(() {
          _profileImageUrl = doc.data()!['photoUrl'];
        });
        await prefs.setString('profile_image_url', _profileImageUrl!);
      }
    }
  }

  Future<void> _saveUserStats() async {
    final user = _auth.currentUser;
    if (user == null) return;
    
    await FirebaseFirestore.instance.collection('users').doc(user.uid).set({
      'currentWeight': _weight,
      'height': _height,
      'bodyFat': _bodyFat,
      'updatedAt': FieldValue.serverTimestamp(),
    }, SetOptions(merge: true));
  }

  Future<void> _uploadToCloudinaryWeb(String base64Image) async {
    setState(() => _isUploading = true);
    
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload'),
      );
      
      request.fields['file'] = base64Image;
      request.fields['upload_preset'] = _uploadPreset;
      
      var response = await request.send();
      var responseData = await response.stream.bytesToString();
      var jsonResponse = json.decode(responseData);
      
      if (response.statusCode == 200) {
        final imageUrl = jsonResponse['secure_url'];
        await _saveImageUrl(imageUrl);
        _showSuccess('Profile picture updated!');
      } else {
        throw Exception('Upload failed: ${response.statusCode}');
      }
    } catch (e) {
      print('Web upload error: $e');
      _showError('Failed to upload image');
    } finally {
      setState(() => _isUploading = false);
    }
  }

  Future<void> _uploadToCloudinaryMobile(String filePath) async {
    setState(() => _isUploading = true);
    
    try {
      var request = http.MultipartRequest(
        'POST',
        Uri.parse('https://api.cloudinary.com/v1_1/$_cloudName/image/upload'),
      );
      
      request.files.add(await http.MultipartFile.fromPath('file', filePath));
      request.fields['upload_preset'] = _uploadPreset;
      
      var response = await request.send();
      var responseData = await response.stream.bytesToString();
      var jsonResponse = json.decode(responseData);
      
      if (response.statusCode == 200) {
        final imageUrl = jsonResponse['secure_url'];
        await _saveImageUrl(imageUrl);
        _showSuccess('Profile picture updated!');
      } else {
        throw Exception('Upload failed: ${response.statusCode}');
      }
    } catch (e) {
      print('Mobile upload error: $e');
      _showError('Failed to upload image');
    } finally {
      setState(() => _isUploading = false);
    }
  }

  Future<void> _saveImageUrl(String imageUrl) async {
    await FirebaseFirestore.instance
        .collection('users')
        .doc(_currentUser!.uid)
        .set({
          'photoUrl': imageUrl,
          'updatedAt': FieldValue.serverTimestamp(),
        }, SetOptions(merge: true));
    
    final prefs = await SharedPreferences.getInstance();
    await prefs.setString('profile_image_url', imageUrl);
    await prefs.setString('last_user_id', _currentUser!.uid);
    
    setState(() {
      _profileImageUrl = imageUrl;
    });
  }

  void _showSuccess(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: const Color(0xFFFF6600)),
    );
  }

  void _showError(String message) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(content: Text(message), backgroundColor: Colors.red),
    );
  }

  Future<void> _pickImage() async {
    showModalBottomSheet(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (context) => Container(
        padding: const EdgeInsets.all(20),
        decoration: const BoxDecoration(
          color: Color(0xFF1A1A2E),
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Text(
              'Change Profile Picture',
              style: TextStyle(color: Colors.white, fontSize: 18, fontWeight: FontWeight.bold),
            ),
            const SizedBox(height: 20),
            Row(
              children: [
                Expanded(
                  child: _buildOptionButton(
                    icon: Icons.camera_alt,
                    label: 'CAMERA',
                    onTap: () async {
                      Navigator.pop(context);
                      final image = await _imagePicker.pickImage(source: ImageSource.camera);
                      if (image != null) {
                        if (kIsWeb) {
                          final bytes = await image.readAsBytes();
                          final base64Image = 'data:image/jpeg;base64,${base64Encode(bytes)}';
                          await _uploadToCloudinaryWeb(base64Image);
                        } else {
                          await _uploadToCloudinaryMobile(image.path);
                        }
                      }
                    },
                  ),
                ),
                const SizedBox(width: 16),
                Expanded(
                  child: _buildOptionButton(
                    icon: Icons.photo_library,
                    label: 'GALLERY',
                    onTap: () async {
                      Navigator.pop(context);
                      final image = await _imagePicker.pickImage(source: ImageSource.gallery);
                      if (image != null) {
                        if (kIsWeb) {
                          final bytes = await image.readAsBytes();
                          final base64Image = 'data:image/jpeg;base64,${base64Encode(bytes)}';
                          await _uploadToCloudinaryWeb(base64Image);
                        } else {
                          await _uploadToCloudinaryMobile(image.path);
                        }
                      }
                    },
                  ),
                ),
              ],
            ),
            const SizedBox(height: 16),
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildOptionButton({required IconData icon, required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 12),
        decoration: BoxDecoration(
          color: Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(12),
        ),
        child: Column(
          children: [
            Icon(icon, color: const Color(0xFFFF6600), size: 28),
            const SizedBox(height: 8),
            Text(label, style: const TextStyle(color: Colors.white70)),
          ],
        ),
      ),
    );
  }

  void _showEditWeightDialog() {
    _weightController.text = _weight.toString();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Update Weight', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: _weightController,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Enter weight in kg',
            hintStyle: const TextStyle(color: Colors.white38),
            suffixText: 'kg',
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
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () async {
              final newWeight = double.tryParse(_weightController.text);
              if (newWeight != null && newWeight > 0) {
                setState(() => _weight = newWeight);
                await _saveUserStats();
                _showSuccess('Weight updated!');
              }
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6600)),
            child: const Text('SAVE', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showEditHeightDialog() {
    _heightController.text = _height.toString();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Update Height', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: _heightController,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Enter height in cm',
            hintStyle: const TextStyle(color: Colors.white38),
            suffixText: 'cm',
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
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () async {
              final newHeight = double.tryParse(_heightController.text);
              if (newHeight != null && newHeight > 0) {
                setState(() => _height = newHeight);
                await _saveUserStats();
                _showSuccess('Height updated!');
              }
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6600)),
            child: const Text('SAVE', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showEditBodyFatDialog() {
    _bodyFatController.text = _bodyFat.toString();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
        title: const Text('Update Body Fat', style: TextStyle(color: Colors.white)),
        content: TextField(
          controller: _bodyFatController,
          autofocus: true,
          keyboardType: TextInputType.number,
          style: const TextStyle(color: Colors.white),
          decoration: InputDecoration(
            hintText: 'Enter body fat %',
            hintStyle: const TextStyle(color: Colors.white38),
            suffixText: '%',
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
        actions: [
          TextButton(onPressed: () => Navigator.pop(context), child: const Text('CANCEL', style: TextStyle(color: Colors.white54))),
          ElevatedButton(
            onPressed: () async {
              final newBodyFat = double.tryParse(_bodyFatController.text);
              if (newBodyFat != null && newBodyFat > 0 && newBodyFat <= 50) {
                setState(() => _bodyFat = newBodyFat);
                await _saveUserStats();
                _showSuccess('Body fat updated!');
              }
              Navigator.pop(context);
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6600)),
            child: const Text('SAVE', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final bmi = _weight / ((_height / 100) * (_height / 100));
    // 👇 CHANGED: XP per level from 5000 to 700
    const int xpPerLevel = 700;
    final int currentLevelXp = _xp % xpPerLevel;
    final double xpProgress = currentLevelXp / xpPerLevel;
    final String userEmail = _currentUser?.email ?? 'Loading...';
    final String userName = _currentUser?.displayName ?? _currentUser?.email?.split('@')[0] ?? 'Titan Athlete';
    
    return Scaffold(
      backgroundColor: const Color(0xFF0A0A0F),
      body: SafeArea(
        child: CustomScrollView(
          physics: const BouncingScrollPhysics(),
          slivers: [
            // ========== HERO SECTION ==========
            SliverAppBar(
              expandedHeight: 320,
              pinned: true,
              backgroundColor: Colors.transparent,
              flexibleSpace: FlexibleSpaceBar(
                background: Stack(
                  fit: StackFit.expand,
                  children: [
                    Container(
                      decoration: BoxDecoration(
                        gradient: LinearGradient(
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                          colors: [
                            const Color(0xFFFF6600).withOpacity(0.15),
                            const Color(0xFF00F0FF).withOpacity(0.1),
                            const Color(0xFF0A0A0F),
                          ],
                        ),
                      ),
                    ),
                    Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        AnimatedBuilder(
                          animation: _floatAnimation,
                          builder: (_, __) {
                            return Transform.translate(
                              offset: Offset(0, _floatAnimation.value),
                              child: Stack(
                                children: [
                                  Container(
                                    width: 110,
                                    height: 110,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      gradient: LinearGradient(
                                        colors: [
                                          const Color(0xFFFF6600).withOpacity(0.3),
                                          const Color(0xFF00F0FF).withOpacity(0.3),
                                        ],
                                      ),
                                      boxShadow: [
                                        BoxShadow(
                                          color: const Color(0xFFFF6600).withOpacity(0.3),
                                          blurRadius: 30,
                                          spreadRadius: 10,
                                        ),
                                      ],
                                    ),
                                  ),
                                  Container(
                                    width: 100,
                                    height: 100,
                                    decoration: BoxDecoration(
                                      shape: BoxShape.circle,
                                      color: Colors.grey[800],
                                      border: Border.all(
                                        color: const Color(0xFFFF6600).withOpacity(0.3),
                                        width: 2,
                                      ),
                                    ),
                                    child: ClipRRect(
                                      borderRadius: BorderRadius.circular(50),
                                      child: _isUploading
                                          ? const Center(child: CircularProgressIndicator(color: Colors.white))
                                          : (_profileImageUrl != null && _profileImageUrl!.isNotEmpty
                                              ? Image.network(
                                                  _profileImageUrl!,
                                                  fit: BoxFit.cover,
                                                  width: 100,
                                                  height: 100,
                                                  errorBuilder: (context, error, stackTrace) {
                                                    return Container(
                                                      color: Colors.grey[800],
                                                      child: const Icon(Icons.person, size: 50, color: Colors.white70),
                                                    );
                                                  },
                                                )
                                              : Container(
                                                  color: Colors.grey[800],
                                                  child: const Icon(Icons.person, size: 50, color: Colors.white70),
                                                )),
                                    ),
                                  ),
                                  Positioned(
                                    bottom: 0,
                                    right: 0,
                                    child: GestureDetector(
                                      onTap: _pickImage,
                                      child: Container(
                                        width: 32,
                                        height: 32,
                                        decoration: BoxDecoration(
                                          gradient: const LinearGradient(
                                            colors: [Color(0xFFFF6600), Color(0xFFFF006E)],
                                          ),
                                          shape: BoxShape.circle,
                                          border: Border.all(color: const Color(0xFF0A0A0F), width: 2),
                                        ),
                                        child: const Icon(Icons.camera_alt, size: 16, color: Colors.white),
                                      ),
                                    ),
                                  ),
                                ],
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 16),
                        Text(
                          userName,
                          style: const TextStyle(
                            fontSize: 24,
                            fontWeight: FontWeight.bold,
                            color: Colors.white,
                            letterSpacing: 1,
                          ),
                        ).animate().fadeIn(delay: 200.ms),
                        const SizedBox(height: 4),
                        Text(
                          userEmail,
                          style: const TextStyle(
                            fontSize: 13,
                            color: Colors.white54,
                          ),
                        ).animate().fadeIn(delay: 250.ms),
                        const SizedBox(height: 16),
                        // 👇 UPDATED: XP Progress with 700 per level
                        Container(
                          width: 200,
                          padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 2),
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.1),
                            borderRadius: BorderRadius.circular(20),
                          ),
                          child: Column(
                            children: [
                              ClipRRect(
                                borderRadius: BorderRadius.circular(10),
                                child: LinearProgressIndicator(
                                  value: xpProgress,
                                  backgroundColor: Colors.white10,
                                  color: const Color(0xFFFF6600),
                                  minHeight: 4,
                                ),
                              ),
                              const SizedBox(height: 4),
                              Text(
                                '$currentLevelXp / $xpPerLevel XP',
                                style: const TextStyle(fontSize: 10, color: Colors.white54),
                              ),
                            ],
                          ),
                        ).animate().fadeIn(delay: 300.ms),
                      ],
                    ),
                  ],
                ),
              ),
            ),

            // ========== STATS CARDS ==========
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.all(16),
                child: Row(
                  children: [
                    _buildModernStatCard('🔥', 'STREAK', _streak, const Color(0xFFFF6600)),
                    const SizedBox(width: 12),
                    _buildModernStatCard('💪', 'WORKOUTS', _totalWorkouts, const Color(0xFF00F0FF)),
                    const SizedBox(width: 12),
                    _buildModernStatCard('⚡', 'THIS WEEK', _workoutsThisWeek, const Color(0xFF00FF66)),
                  ],
                ),
              ),
            ),

            // ========== BODY STATISTICS ==========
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
                            'BODY STATISTICS',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                          const Spacer(),
                          Row(
                            children: [
                              _buildEditChip('WEIGHT', _showEditWeightDialog),
                              const SizedBox(width: 8),
                              _buildEditChip('HEIGHT', _showEditHeightDialog),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          _buildBodyStat('WEIGHT', _weight.toStringAsFixed(1), 'kg', const Color(0xFFFF6600)),
                          _buildBodyStat('HEIGHT', _height.toStringAsFixed(0), 'cm', const Color(0xFF00F0FF)),
                          _buildBodyStat('BMI', bmi.toStringAsFixed(1), '', _getBMIColor(bmi)),
                          GestureDetector(
                            onTap: _showEditBodyFatDialog,
                            child: _buildBodyStat('BODY FAT', _bodyFat.toStringAsFixed(0), '%', const Color(0xFF00FF66)),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      ClipRRect(
                        borderRadius: BorderRadius.circular(4),
                        child: LinearProgressIndicator(
                          value: _bodyFat / 30,
                          backgroundColor: Colors.white10,
                          color: const Color(0xFF00FF66),
                          minHeight: 4,
                        ),
                      ),
                      const SizedBox(height: 8),
                      const Text(
                        'Healthy body fat range: 10-20%',
                        style: TextStyle(fontSize: 10, color: Colors.white38),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ========== STATISTICS & INSIGHTS ==========
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: GlassCard(
                  borderColor: const Color(0xFFFF6600).withOpacity(0.2),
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
                                colors: [Color(0xFFFF6600), Color(0xFFFF006E)],
                              ),
                              borderRadius: BorderRadius.circular(2),
                            ),
                          ),
                          const SizedBox(width: 10),
                          const Text(
                            'STATISTICS & INSIGHTS',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                              color: Colors.white,
                              letterSpacing: 1,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Expanded(
                            child: _buildInsightCard(
                              icon: Icons.bolt,
                              label: 'XP Earned',
                              value: '$_xp',
                              color: const Color(0xFFFF6600),
                              // 👇 UPDATED: Level calculation with 700 per level
                              subtext: 'Level ${(_xp / 700).floor() + 1}',
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildInsightCard(
                              icon: Icons.calendar_today,
                              label: 'Member Since',
                              value: _currentUser?.metadata.creationTime != null
                                  ? '${_currentUser!.metadata.creationTime!.day}/${_currentUser!.metadata.creationTime!.month}/${_currentUser!.metadata.creationTime!.year}'
                                  : 'N/A',
                              color: const Color(0xFF00F0FF),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Row(
                        children: [
                          Expanded(
                            child: _buildInsightCard(
                              icon: Icons.fitness_center,
                              label: 'Avg Workouts/Week',
                              value: '${(_totalWorkouts / 4).toStringAsFixed(1)}',
                              color: const Color(0xFF00FF66),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: _buildInsightCard(
                              icon: Icons.local_fire_department,
                              label: 'Calories Burned',
                              value: '${_totalWorkouts * 350}',
                              color: const Color(0xFFFF006E),
                              subtext: '≈ ${(_totalWorkouts * 350 / 7700).toStringAsFixed(1)} kg fat',
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      Container(
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          gradient: LinearGradient(
                            colors: [const Color(0xFFFF6600).withOpacity(0.1), const Color(0xFF00F0FF).withOpacity(0.05)],
                          ),
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: const Color(0xFFFF6600).withOpacity(0.2)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.format_quote, color: Color(0xFFFF6600), size: 20),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Text(
                                _getMotivationalQuote(),
                                style: const TextStyle(color: Colors.white70, fontSize: 12, fontStyle: FontStyle.italic),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),

            // ========== SIGN OUT ==========
            SliverToBoxAdapter(
              child: Padding(
                padding: const EdgeInsets.fromLTRB(16, 16, 16, 24),
                child: ElevatedButton(
                  onPressed: () async {
                    final shouldLogout = await showDialog<bool>(
                      context: context,
                      builder: (context) => AlertDialog(
                        backgroundColor: const Color(0xFF1A1A2E),
                        title: const Text('Sign Out', style: TextStyle(color: Colors.white)),
                        content: const Text('Are you sure you want to sign out?', style: TextStyle(color: Colors.white70)),
                        actions: [
                          TextButton(
                            onPressed: () => Navigator.pop(context, false),
                            child: const Text('CANCEL', style: TextStyle(color: Colors.white54)),
                          ),
                          ElevatedButton(
                            onPressed: () => Navigator.pop(context, true),
                            style: ElevatedButton.styleFrom(backgroundColor: Colors.red),
                            child: const Text('SIGN OUT', style: TextStyle(color: Colors.white)),
                          ),
                        ],
                      ),
                    );
                    
                    if (shouldLogout == true) {
                      await _auth.signOut();
                      if (mounted) {
                        Navigator.of(context).pushAndRemoveUntil(
                          MaterialPageRoute(builder: (_) => const LoginScreen()),
                          (route) => false,
                        );
                      }
                    }
                  },
                  style: ElevatedButton.styleFrom(
                    backgroundColor: Colors.red.withOpacity(0.2),
                    padding: const EdgeInsets.symmetric(vertical: 16),
                    shape: RoundedRectangleBorder(
                      borderRadius: BorderRadius.circular(30),
                    ),
                    side: BorderSide(color: Colors.red.withOpacity(0.3)),
                  ),
                  child: const Row(
                    mainAxisAlignment: MainAxisAlignment.center,
                    children: [
                      Icon(Icons.logout_rounded, color: Colors.red, size: 20),
                      SizedBox(width: 10),
                      Text(
                        'SIGN OUT',
                        style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.bold,
                          color: Colors.red,
                        ),
                      ),
                    ],
                  ),
                ).animate().fadeIn(delay: 400.ms),
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildModernStatCard(String emoji, String label, int value, Color color) {
    return Expanded(
      child: TweenAnimationBuilder<int>(
        tween: IntTween(begin: 0, end: value),
        duration: const Duration(milliseconds: 800),
        curve: Curves.easeOutCubic,
        builder: (context, animatedValue, child) {
          return Container(
            padding: const EdgeInsets.symmetric(vertical: 12),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topLeft,
                end: Alignment.bottomRight,
                colors: [color.withOpacity(0.15), Colors.transparent],
              ),
              borderRadius: BorderRadius.circular(16),
              border: Border.all(color: color.withOpacity(0.3)),
            ),
            child: Column(
              children: [
                Text(emoji, style: const TextStyle(fontSize: 24)),
                const SizedBox(height: 4),
                Text(
                  animatedValue.toString(),
                  style: TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                    color: color,
                  ),
                ),
                const SizedBox(height: 2),
                Text(
                  label,
                  style: const TextStyle(fontSize: 9, color: Colors.white54),
                  textAlign: TextAlign.center,
                ),
              ],
            ),
          );
        },
      ),
    );
  }

  Widget _buildEditChip(String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
        decoration: BoxDecoration(
          color: const Color(0xFFFF6600).withOpacity(0.2),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Row(
          children: [
            const Icon(Icons.edit, size: 10, color: Color(0xFFFF6600)),
            const SizedBox(width: 4),
            Text(
              label,
              style: const TextStyle(fontSize: 9, color: Color(0xFFFF6600)),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildBodyStat(String label, String value, String unit, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Text(
                label,
                style: const TextStyle(fontSize: 9, color: Colors.white54),
              ),
              if (unit.isNotEmpty) ...[
                const SizedBox(width: 2),
                Text(
                  unit,
                  style: TextStyle(fontSize: 8, color: color),
                ),
              ],
            ],
          ),
        ],
      ),
    );
  }

  Color _getBMIColor(double bmi) {
    if (bmi < 18.5) return const Color(0xFF00F0FF);
    if (bmi < 25) return const Color(0xFF00FF66);
    if (bmi < 30) return const Color(0xFFFF6600);
    return const Color(0xFFFF006E);
  }

  Widget _buildInsightCard({
    required IconData icon,
    required String label,
    required String value,
    required Color color,
    String? subtext,
  }) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: color.withOpacity(0.08),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.2)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, color: color, size: 18),
          const SizedBox(height: 8),
          Text(
            value,
            style: TextStyle(
              fontSize: 18,
              fontWeight: FontWeight.bold,
              color: color,
            ),
          ),
          Text(
            label,
            style: const TextStyle(fontSize: 10, color: Colors.white54, fontWeight: FontWeight.w500),
          ),
          if (subtext != null) ...[
            const SizedBox(height: 4),
            Text(
              subtext,
              style: const TextStyle(fontSize: 8, color: Colors.white38),
            ),
          ],
        ],
      ),
    );
  }

  String _getMotivationalQuote() {
    final quotes = [
      'The only bad workout is the one that didn\'t happen.',
      'Your only limit is your mind.',
      'Small progress is still progress.',
      'Don\'t stop until you\'re proud.',
      'Make your future self proud.',
      'Consistency over intensity.',
      'You vs. You. That\'s the only competition.',
      'Every rep counts. Every day matters.',
    ];
    final randomIndex = (_totalWorkouts + _streak) % quotes.length;
    return quotes[randomIndex];
  }
}