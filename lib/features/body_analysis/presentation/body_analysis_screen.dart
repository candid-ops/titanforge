import 'dart:io';
import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:path_provider/path_provider.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../services/body_analysis_service.dart';
import '../../../services/usage_tracker.dart';
import '../../../services/gallery_service.dart';
import '../../../premium/presentation/premium_screen.dart';
import '../../../core/utils/camera_permission.dart';

class BodyAnalysisScreen extends StatefulWidget {
  const BodyAnalysisScreen({super.key});

  @override
  State<BodyAnalysisScreen> createState() => _BodyAnalysisScreenState();
}

class _BodyAnalysisScreenState extends State<BodyAnalysisScreen> {
  final BodyAnalysisService _analysisService = BodyAnalysisService();
  final ImagePicker _imagePicker = ImagePicker();
  final GalleryService _galleryService = GalleryService();

  bool _isLoading = false;
  Uint8List? _capturedImage;
  BodyAnalysis? _analysisResult;
  String _errorMessage = '';

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text('Body Analysis',
            style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold)),
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back, color: Colors.white),
          onPressed: () => Navigator.pop(context),
        ),
      ),
      body: Stack(
        children: [
          SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              children: [
                if (_capturedImage == null &&
                    !_isLoading &&
                    _analysisResult == null)
                  _buildImagePicker(),
                if (_isLoading && _capturedImage != null) _buildLoadingState(),
                if (_analysisResult != null) _buildAnalysisResult(),
              ],
            ),
          ),
          if (_errorMessage.isNotEmpty)
            Positioned(
              bottom: 50,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                    color: Colors.red.withOpacity(0.9),
                    borderRadius: BorderRadius.circular(12)),
                child: Text(_errorMessage,
                    style: const TextStyle(color: Colors.white),
                    textAlign: TextAlign.center),
              ),
            ),
        ],
      ),
    );
  }

  Widget _buildImagePicker() {
    return Column(
      children: [
        Container(
          width: 120,
          height: 120,
          decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFF6600).withOpacity(0.2)),
          child:
              const Icon(Icons.camera_alt, size: 50, color: Color(0xFFFF6600)),
        ),
        const SizedBox(height: 24),
        const Text('Body Analysis',
            style: TextStyle(
                color: Colors.white,
                fontSize: 24,
                fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('Take a full-body photo for AI analysis',
            style: TextStyle(color: Colors.white54, fontSize: 14)),
        const SizedBox(height: 40),
        Row(
          mainAxisAlignment: MainAxisAlignment.center,
          children: [
            _buildActionButton(Icons.camera_alt, 'CAMERA', () async {
              final canUpload = await UsageTracker.canUploadBodyPic();
              if (!canUpload) {
                _showLimitReachedDialog();
                return;
              }

              // ✅ CHECK CAMERA PERMISSION FIRST
              bool hasPermission = await CameraPermission.request();
              if (!hasPermission) {
                if (mounted) {
                  await CameraPermission.showSettingsDialog(context);
                }
                return;
              }

              try {
                final image = await _imagePicker.pickImage(
                  source: ImageSource.camera,
                  imageQuality: 40, // 👈 REDUCE from 60 to 40
                  maxWidth: 800, // 👈 REDUCE from 1000 to 800
                  maxHeight: 1000, // 👈 REDUCE from 1200 to 1000
                );
                if (image != null) {
                  await _analyzeBody(image);
                }
              } catch (e) {
                print('Camera error: $e');
                if (mounted) {
                  setState(() {
                    _errorMessage = 'Camera error: Please check permissions';
                  });
                  Future.delayed(const Duration(seconds: 3), () {
                    if (mounted) setState(() => _errorMessage = '');
                  });
                }
              }
            }),
            const SizedBox(width: 20),
            _buildActionButton(Icons.photo_library, 'GALLERY', () async {
              final canUpload = await UsageTracker.canUploadBodyPic();
              if (!canUpload) {
                _showLimitReachedDialog();
                return;
              }

              final image =
                  await _imagePicker.pickImage(source: ImageSource.gallery);
              if (image != null) {
                await _analyzeBody(image);
              }
            }),
          ],
        ),
        const SizedBox(height: 30),
        Container(
          padding: const EdgeInsets.all(12),
          decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12)),
          child: Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              const Icon(Icons.info, color: Colors.white54, size: 16),
              const SizedBox(width: 8),
              Text('Wear form-fitting clothes for best results',
                  style: TextStyle(
                      color: Colors.white.withOpacity(0.6), fontSize: 12)),
            ],
          ),
        ),
      ],
    );
  }

  void _showLimitReachedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Daily Limit Reached',
            style: TextStyle(color: Colors.white)),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You have reached your daily limit of 2 body picture uploads.',
                style: TextStyle(color: Colors.white70)),
            SizedBox(height: 16),
            Text('Upgrade to Premium for:',
                style: TextStyle(
                    fontWeight: FontWeight.bold, color: Colors.white)),
            SizedBox(height: 8),
            Text('✓ Unlimited uploads',
                style: TextStyle(color: Colors.white70)),
            Text('✓ AI-powered analysis',
                style: TextStyle(color: Colors.white70)),
            Text('✓ Progress tracking',
                style: TextStyle(color: Colors.white70)),
            Text('✓ Unlimited Nova messages',
                style: TextStyle(color: Colors.white70)),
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
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFF59E0B)),
            child: const Text('Upgrade Now',
                style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  Widget _buildLoadingState() {
    return Column(
      children: [
        if (_capturedImage != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(
              _capturedImage!,
              height: 200,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                height: 200,
                color: Colors.grey[800],
                child: const Icon(Icons.broken_image, color: Colors.white54),
              ),
            ),
          ),
        const SizedBox(height: 20),
        const CircularProgressIndicator(color: Color(0xFFFF6600)),
        const SizedBox(height: 16),
        const Text('AI analyzing your body...',
            style: TextStyle(color: Colors.white70)),
        const SizedBox(height: 8),
        Text('This may take a few seconds',
            style:
                TextStyle(color: Colors.white.withOpacity(0.4), fontSize: 12)),
      ],
    );
  }

  Widget _buildActionButton(IconData icon, String label, VoidCallback onTap) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
        decoration: BoxDecoration(
          gradient: const LinearGradient(
              colors: [Color(0xFFFF6600), Color(0xFFFF006E)]),
          borderRadius: BorderRadius.circular(30),
        ),
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(label,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 14)),
          ],
        ),
      ),
    );
  }

  Future<void> _analyzeBody(XFile image) async {
    final bytes = await image.readAsBytes();

    setState(() {
      _capturedImage = bytes;
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final result = await _analysisService.analyzeBodyPhoto(image).timeout(
        const Duration(seconds: 15),
        onTimeout: () {
          setState(() {
            _isLoading = false;
            _errorMessage = 'Request timed out. Please try again.';
          });
          return null;
        },
      );

      if (result != null && mounted) {
        await UsageTracker.incrementBodyPics();
        await _saveToGallery(image, result);

        setState(() {
          _isLoading = false;
          _analysisResult = result;
        });

        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Analysis complete! Photo saved to gallery.'),
              backgroundColor: Color(0xFFFF6600)),
        );
      } else if (mounted) {
        setState(() {
          _isLoading = false;
          _errorMessage = 'Could not analyze. Try a clearer photo.';
        });
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) setState(() => _errorMessage = '');
        });
      }
    } catch (e) {
      print('Analysis error: $e');
      setState(() {
        _isLoading = false;
        _errorMessage = 'Error: ${e.toString()}';
      });
    }
  }

  Future<void> _saveToGallery(XFile image, BodyAnalysis result) async {
    try {
      await _galleryService.uploadImage(
        imageFile: image,
        category: 'body',
        title: 'Body Analysis - ${result.bodyType}',
        description:
            'Body fat: ${result.bodyFatPercent.round()}% | Muscle: ${result.muscleMass}',
        aiData: {
          'bodyType': result.bodyType,
          'bodyFatPercent': result.bodyFatPercent,
          'muscleMass': result.muscleMass,
          'analysis': result.analysis,
          'recommendations': result.recommendations,
        },
      );
    } catch (e) {
      print('Error saving to gallery: $e');
    }
  }

  Widget _buildAnalysisResult() {
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (_capturedImage != null)
          ClipRRect(
            borderRadius: BorderRadius.circular(16),
            child: Image.memory(
              _capturedImage!,
              height: 180,
              width: double.infinity,
              fit: BoxFit.cover,
              errorBuilder: (context, error, stackTrace) => Container(
                height: 180,
                color: Colors.grey[800],
                child: const Icon(Icons.broken_image, color: Colors.white54),
              ),
            ),
          ),
        const SizedBox(height: 20),
        _buildInfoCard(
          title: 'BODY TYPE',
          icon: Icons.accessibility_new,
          child: Row(
            children: [
              _buildTag(_analysisResult!.bodyType.toUpperCase(),
                  const Color(0xFFFF6600)),
              const SizedBox(width: 12),
              Text(_getBodyTypeDescription(_analysisResult!.bodyType),
                  style: const TextStyle(color: Colors.white70, fontSize: 12)),
            ],
          ),
        ),
        const SizedBox(height: 12),
        Row(
          children: [
            Expanded(
                child: _buildStatCard(
                    'BODY FAT',
                    '${_analysisResult!.bodyFatPercent.round()}%',
                    const Color(0xFF00F0FF))),
            const SizedBox(width: 12),
            Expanded(
                child: _buildStatCard(
                    'MUSCLE MASS',
                    _analysisResult!.muscleMass.toUpperCase(),
                    const Color(0xFF00FF66))),
          ],
        ),
        const SizedBox(height: 12),
        _buildInfoCard(
          title: 'AI ANALYSIS',
          icon: Icons.psychology,
          child: Text(_analysisResult!.analysis,
              style: const TextStyle(color: Colors.white70, height: 1.5)),
        ),
        const SizedBox(height: 12),
        _buildInfoCard(
          title: 'RECOMMENDATIONS',
          icon: Icons.lightbulb,
          child: Column(
            children:
                _analysisResult!.recommendations.asMap().entries.map((entry) {
              return Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('${entry.key + 1}.',
                        style: const TextStyle(
                            color: Color(0xFFFF6600),
                            fontWeight: FontWeight.bold)),
                    const SizedBox(width: 8),
                    Expanded(
                        child: Text(entry.value,
                            style: const TextStyle(color: Colors.white70))),
                  ],
                ),
              );
            }).toList(),
          ),
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton(
            onPressed: () => Navigator.pop(context),
            style: ElevatedButton.styleFrom(
                backgroundColor: const Color(0xFFFF6600),
                padding: const EdgeInsets.symmetric(vertical: 14)),
            child: const Text('DONE',
                style: TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.bold,
                    fontSize: 16)),
          ),
        ),
      ],
    );
  }

  Widget _buildInfoCard(
      {required String title, required IconData icon, required Widget child}) {
    return Container(
      width: double.infinity,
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
              Icon(icon, color: const Color(0xFFFF6600), size: 18),
              const SizedBox(width: 8),
              Text(title,
                  style: const TextStyle(
                      color: Colors.white54, fontSize: 11, letterSpacing: 1)),
            ],
          ),
          const SizedBox(height: 12),
          child,
        ],
      ),
    );
  }

  Widget _buildStatCard(String label, String value, Color color) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.05),
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Column(
        children: [
          Text(label,
              style: const TextStyle(color: Colors.white54, fontSize: 10)),
          const SizedBox(height: 4),
          Text(value,
              style: TextStyle(
                  color: color, fontSize: 18, fontWeight: FontWeight.bold)),
        ],
      ),
    );
  }

  Widget _buildTag(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
          color: color.withOpacity(0.2),
          borderRadius: BorderRadius.circular(12),
          border: Border.all(color: color.withOpacity(0.3))),
      child: Text(text,
          style: TextStyle(
              color: color, fontSize: 12, fontWeight: FontWeight.bold)),
    );
  }

  String _getBodyTypeDescription(String type) {
    switch (type.toLowerCase()) {
      case 'ectomorph':
        return 'Naturally lean, fast metabolism';
      case 'mesomorph':
        return 'Athletic build, gains muscle easily';
      case 'endomorph':
        return 'Naturally broader, gains weight easily';
      default:
        return 'Unique body composition';
    }
  }
}
