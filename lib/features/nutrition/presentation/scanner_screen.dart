import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:image_picker/image_picker.dart';
import 'package:permission_handler/permission_handler.dart';
import '../../../services/food_scanner_service.dart';
import '../../../services/gallery_service.dart';

class ScannerScreen extends StatefulWidget {
  final Function(ScannedFood) onFoodScanned;
  
  const ScannerScreen({super.key, required this.onFoodScanned});

  @override
  State<ScannerScreen> createState() => _ScannerScreenState();
}

class _ScannerScreenState extends State<ScannerScreen> {
  final FoodScannerService _scannerService = FoodScannerService();
  final ImagePicker _imagePicker = ImagePicker();
  final GalleryService _galleryService = GalleryService();
  
  bool _isLoading = false;
  bool _isBarcodeMode = true;
  String _errorMessage = '';
  Uint8List? _capturedImageBytes;
  ScannedFood? _scannedFood;
  XFile? _lastCapturedImage;

  Future<bool> _requestCameraPermission() async {
    PermissionStatus status = await Permission.camera.request();
    
    if (status.isGranted) {
      print('✅ Camera permission granted');
      return true;
    } else if (status.isDenied) {
      print('❌ Camera permission denied');
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Camera permission is required to scan barcodes and take photos'),
            backgroundColor: Colors.orange,
          ),
        );
      }
      return false;
    } else if (status.isPermanentlyDenied) {
      print('⚠️ Camera permission permanently denied');
      if (mounted) {
        _showOpenSettingsDialog();
      }
      return false;
    }
    return false;
  }

  void _showOpenSettingsDialog() {
    if (!mounted) return;
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Camera Permission Required', style: TextStyle(color: Colors.white)),
        content: const Text(
          'Camera permission is needed to scan barcodes and take photos of food. Please enable it in app settings.',
          style: TextStyle(color: Colors.white70),
        ),
        actions: [
          TextButton(
            onPressed: () {
              if (mounted) Navigator.pop(context);
            },
            child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              if (mounted) Navigator.pop(context);
              openAppSettings();
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6600)),
            child: const Text('Open Settings', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: Colors.black,
      appBar: AppBar(
        title: const Text(
          'Scan Food',
          style: TextStyle(color: Colors.white, fontWeight: FontWeight.bold),
        ),
        backgroundColor: Colors.black,
        leading: IconButton(
          icon: const Icon(Icons.close, color: Colors.white),
          onPressed: () {
            if (mounted) Navigator.pop(context);
          },
        ),
        actions: [
          Container(
            margin: const EdgeInsets.only(right: 16),
            child: Row(
              children: [
                _buildModeToggle('📷 PHOTO', false),
                const SizedBox(width: 8),
                _buildModeToggle('📦 BARCODE', true),
              ],
            ),
          ),
        ],
      ),
      body: Stack(
        children: [
          if (_isBarcodeMode)
            _buildBarcodeScanner()
          else
            _buildPhotoPicker(),
          
          if (_isLoading)
            Container(
              color: Colors.black.withOpacity(0.8),
              child: const Center(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    CircularProgressIndicator(color: Color(0xFFFF6600)),
                    SizedBox(height: 16),
                    Text(
                      'Analyzing food...',
                      style: TextStyle(color: Colors.white),
                    ),
                  ],
                ),
              ),
            ),
          
          if (_errorMessage.isNotEmpty)
            Positioned(
              bottom: 100,
              left: 20,
              right: 20,
              child: Container(
                padding: const EdgeInsets.all(12),
                decoration: BoxDecoration(
                  color: Colors.red.withOpacity(0.9),
                  borderRadius: BorderRadius.circular(12),
                ),
                child: Text(
                  _errorMessage,
                  style: const TextStyle(color: Colors.white),
                  textAlign: TextAlign.center,
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<void> _saveToGallery(XFile image, ScannedFood food) async {
    try {
      print('🖼️ Saving to gallery: ${food.name}');
      final result = await _galleryService.uploadImage(
        imageFile: image,
        category: 'food',
        title: food.name,
        description: '${food.calories.round()} cal | ${food.protein.round()}g protein | ${food.carbs.round()}g carbs | ${food.fat.round()}g fat',
      );
      if (result != null) {
        print('✅ Successfully saved to gallery: ${result['id']}');
      } else {
        print('❌ Failed to save to gallery - result was null');
      }
    } catch (e) {
      print('❌ Error saving to gallery: $e');
    }
  }

  Widget _buildModeToggle(String label, bool isBarcodeMode) {
    final isSelected = _isBarcodeMode == isBarcodeMode;
    return GestureDetector(
      onTap: () {
        if (mounted) {
          setState(() {
            _isBarcodeMode = isBarcodeMode;
            _errorMessage = '';
          });
        }
      },
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
        decoration: BoxDecoration(
          color: isSelected ? const Color(0xFFFF6600) : Colors.white.withOpacity(0.1),
          borderRadius: BorderRadius.circular(25),
        ),
        child: Text(
          label,
          style: TextStyle(
            color: isSelected ? Colors.black : Colors.white70,
            fontWeight: FontWeight.w600,
            fontSize: 12,
          ),
        ),
      ),
    );
  }

  Widget _buildBarcodeScanner() {
    return FutureBuilder<bool>(
      future: _requestCameraPermission(),
      builder: (context, snapshot) {
        if (snapshot.connectionState == ConnectionState.waiting) {
          return const Center(
            child: Column(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                CircularProgressIndicator(color: Color(0xFFFF6600)),
                SizedBox(height: 16),
                Text('Requesting camera permission...', style: TextStyle(color: Colors.white)),
              ],
            ),
          );
        }
        
        if (snapshot.hasData && snapshot.data == true) {
          return Stack(
            children: [
              MobileScanner(
                onDetect: (capture) async {
                  if (_isLoading) return;
                  
                  final barcodes = capture.barcodes;
                  for (final barcode in barcodes) {
                    if (barcode.rawValue != null && !_isLoading) {
                      if (mounted) {
                        setState(() => _isLoading = true);
                      }
                      final result = await _scannerService.scanByBarcode(barcode.rawValue!);
                      if (mounted) {
                        setState(() => _isLoading = false);
                      }
                      
                      if (result != null && mounted) {
                        // ✅ FIXED: Call callback, then return with food
                        widget.onFoodScanned(result);
                        // Small delay to ensure callback completes
                        await Future.delayed(const Duration(milliseconds: 150));
                        if (mounted) {
                          Navigator.pop(context, result);
                        }
                      } else {
                        if (mounted) {
                          setState(() => _errorMessage = 'Product not found. Try taking a photo instead.');
                          Future.delayed(const Duration(seconds: 3), () {
                            if (mounted) setState(() => _errorMessage = '');
                          });
                        }
                      }
                      break;
                    }
                  }
                },
              ),
              _buildScannerOverlay(),
              Positioned(
                bottom: 50,
                left: 0,
                right: 0,
                child: Column(
                  children: [
                    const Text(
                      'Align barcode within the frame',
                      style: TextStyle(color: Colors.white70, fontSize: 14),
                    ),
                    const SizedBox(height: 8),
                    Text(
                      'Works with packaged foods',
                      style: TextStyle(color: Colors.white.withOpacity(0.5), fontSize: 12),
                    ),
                  ],
                ),
              ),
            ],
          );
        }
        
        return Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Icon(Icons.camera_alt, size: 80, color: Colors.white.withOpacity(0.3)),
              const SizedBox(height: 16),
              const Text(
                'Camera permission required',
                style: TextStyle(color: Colors.white, fontSize: 18),
              ),
              const SizedBox(height: 8),
              Text(
                'Please grant camera permission to scan barcodes',
                style: TextStyle(color: Colors.white54, fontSize: 14),
              ),
              const SizedBox(height: 24),
              ElevatedButton(
                onPressed: () {
                  if (mounted) setState(() {});
                },
                style: ElevatedButton.styleFrom(
                  backgroundColor: const Color(0xFFFF6600),
                  padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 12),
                ),
                child: const Text('Grant Permission', style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        );
      },
    );
  }

  Widget _buildScannerOverlay() {
    return Center(
      child: Container(
        width: 280,
        height: 280,
        decoration: BoxDecoration(
          border: Border.all(color: const Color(0xFFFF6600), width: 3),
          borderRadius: BorderRadius.circular(20),
        ),
        child: Stack(
          children: [
            _buildTopLeftCorner(),
            _buildTopRightCorner(),
            _buildBottomLeftCorner(),
            _buildBottomRightCorner(),
          ],
        ),
      ),
    );
  }

  Widget _buildTopLeftCorner() {
    return Positioned(
      top: -15,
      left: -15,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: Color(0xFFFF6600), width: 4),
            left: BorderSide(color: Color(0xFFFF6600), width: 4),
          ),
        ),
      ),
    );
  }

  Widget _buildTopRightCorner() {
    return Positioned(
      top: -15,
      right: -15,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          border: Border(
            top: BorderSide(color: Color(0xFFFF6600), width: 4),
            right: BorderSide(color: Color(0xFFFF6600), width: 4),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomLeftCorner() {
    return Positioned(
      bottom: -15,
      left: -15,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color(0xFFFF6600), width: 4),
            left: BorderSide(color: Color(0xFFFF6600), width: 4),
          ),
        ),
      ),
    );
  }

  Widget _buildBottomRightCorner() {
    return Positioned(
      bottom: -15,
      right: -15,
      child: Container(
        width: 40,
        height: 40,
        decoration: const BoxDecoration(
          border: Border(
            bottom: BorderSide(color: Color(0xFFFF6600), width: 4),
            right: BorderSide(color: Color(0xFFFF6600), width: 4),
          ),
        ),
      ),
    );
  }

  Widget _buildPhotoPicker() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Container(
            width: 100,
            height: 100,
            decoration: BoxDecoration(
              shape: BoxShape.circle,
              color: const Color(0xFFFF6600).withOpacity(0.2),
            ),
            child: const Icon(
              Icons.camera_alt,
              size: 50,
              color: Color(0xFFFF6600),
            ),
          ),
          const SizedBox(height: 24),
          const Text(
            'Take a photo of any meal',
            style: TextStyle(
              color: Colors.white,
              fontSize: 22,
              fontWeight: FontWeight.bold,
            ),
          ),
          const SizedBox(height: 8),
          const Text(
            'AI will analyze and estimate calories',
            style: TextStyle(color: Colors.white54, fontSize: 14),
          ),
          const SizedBox(height: 40),
          Row(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              _buildPhotoButton(
                icon: Icons.camera_alt,
                label: 'CAMERA',
                onTap: () async {
                  bool hasPermission = await _requestCameraPermission();
                  if (!hasPermission) return;
                  
                  try {
                    final image = await _imagePicker.pickImage(source: ImageSource.camera);
                    if (image != null) {
                      final bytes = await image.readAsBytes();
                      if (mounted) {
                        setState(() {
                          _capturedImageBytes = bytes;
                          _lastCapturedImage = image;
                        });
                      }
                      await _analyzePhoto(image, bytes);
                    }
                  } catch (e) {
                    print('Camera error: $e');
                    if (mounted) {
                      setState(() {
                        _errorMessage = 'Camera error: ${e.toString()}';
                      });
                      Future.delayed(const Duration(seconds: 3), () {
                        if (mounted) setState(() => _errorMessage = '');
                      });
                    }
                  }
                },
              ),
              const SizedBox(width: 20),
              _buildPhotoButton(
                icon: Icons.photo_library,
                label: 'GALLERY',
                onTap: () async {
                  final image = await _imagePicker.pickImage(source: ImageSource.gallery);
                  if (image != null) {
                    final bytes = await image.readAsBytes();
                    if (mounted) {
                      setState(() {
                        _capturedImageBytes = bytes;
                        _lastCapturedImage = image;
                      });
                    }
                    await _analyzePhoto(image, bytes);
                  }
                },
              ),
            ],
          ),
          const SizedBox(height: 30),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.05),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(Icons.info, color: Colors.white54, size: 16),
                const SizedBox(width: 8),
                Text(
                  'Works with pizza, burgers, salads, etc',
                  style: TextStyle(color: Colors.white.withOpacity(0.6), fontSize: 12),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildPhotoButton({required IconData icon, required String label, required VoidCallback onTap}) {
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 14),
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
        child: Row(
          children: [
            Icon(icon, color: Colors.white, size: 20),
            const SizedBox(width: 8),
            Text(
              label,
              style: const TextStyle(
                color: Colors.white,
                fontWeight: FontWeight.bold,
                fontSize: 14,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Future<void> _analyzePhoto(XFile image, Uint8List imageBytes) async {
    if (mounted) {
      setState(() {
        _isLoading = true;
        _errorMessage = '';
      });
    }
    
    final result = await _scannerService.scanByPhoto(image);
    
    if (mounted) {
      setState(() => _isLoading = false);
    }
    
    if (result != null && mounted) {
      _showFoodConfirmationDialog(result, imageBytes);
    } else {
      if (mounted) {
        setState(() => _errorMessage = 'Could not analyze image. Try a clearer photo.');
        Future.delayed(const Duration(seconds: 3), () {
          if (mounted) setState(() => _errorMessage = '');
        });
      }
    }
  }

  // ✅ FIXED: Returns food data when ADD TO MEAL is pressed
  void _showFoodConfirmationDialog(ScannedFood food, Uint8List imageBytes) {
    if (!mounted) return;
    
    showDialog(
      context: context,
      barrierDismissible: false,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          width: MediaQuery.of(context).size.width * 0.9,
          decoration: BoxDecoration(
            gradient: const LinearGradient(
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
              colors: [Color(0xFF1A1A2E), Color(0xFF0A0A2A)],
            ),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: const Color(0xFFFF6600), width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                padding: const EdgeInsets.all(16),
                decoration: const BoxDecoration(
                  color: Color(0xFFFF6600),
                  borderRadius: BorderRadius.only(
                    topLeft: Radius.circular(23),
                    topRight: Radius.circular(23),
                  ),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.check_circle, color: Colors.white, size: 24),
                    SizedBox(width: 8),
                    Text(
                      'Food Detected!',
                      style: TextStyle(
                        color: Colors.white,
                        fontSize: 18,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.all(20),
                child: Column(
                  children: [
                    ClipRRect(
                      borderRadius: BorderRadius.circular(16),
                      child: Image.memory(
                        imageBytes,
                        height: 150,
                        width: double.infinity,
                        fit: BoxFit.cover,
                        errorBuilder: (_, __, ___) => Container(
                          height: 150,
                          color: Colors.white.withOpacity(0.1),
                          child: const Icon(Icons.image_not_supported, size: 50, color: Colors.white54),
                        ),
                      ),
                    ),
                    const SizedBox(height: 16),
                    Text(
                      food.name,
                      style: const TextStyle(
                        fontSize: 22,
                        fontWeight: FontWeight.bold,
                        color: Colors.white,
                      ),
                      textAlign: TextAlign.center,
                    ),
                    const SizedBox(height: 8),
                    Container(
                      padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
                      decoration: BoxDecoration(
                        color: const Color(0xFFFF6600).withOpacity(0.2),
                        borderRadius: BorderRadius.circular(20),
                      ),
                      child: Text(
                        food.servingSize,
                        style: const TextStyle(
                          fontSize: 12,
                          color: Color(0xFFFF6600),
                        ),
                      ),
                    ),
                    const SizedBox(height: 20),
                    Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.05),
                        borderRadius: BorderRadius.circular(16),
                      ),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceAround,
                        children: [
                          _buildNutrientBox('Calories', '${food.calories.round()}', 'kcal', const Color(0xFFFF6600)),
                          _buildNutrientBox('Protein', '${food.protein.round()}', 'g', const Color(0xFF00F0FF)),
                          _buildNutrientBox('Carbs', '${food.carbs.round()}', 'g', const Color(0xFF00FF66)),
                          _buildNutrientBox('Fat', '${food.fat.round()}', 'g', const Color(0xFFFF006E)),
                        ],
                      ),
                    ),
                    const SizedBox(height: 20),
                    Row(
                      children: [
                        Expanded(
                          child: OutlinedButton(
                            onPressed: () {
                              if (mounted) Navigator.pop(context);
                            },
                            style: OutlinedButton.styleFrom(
                              side: const BorderSide(color: Colors.white54),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'CANCEL',
                              style: TextStyle(color: Colors.white70),
                            ),
                          ),
                        ),
                        const SizedBox(width: 12),
                        Expanded(
                          child: ElevatedButton(
                            onPressed: () async {
                              // ✅ FIXED: First close the dialog
                              if (mounted) {
                                Navigator.pop(context);
                              }
                              
                              // Save to gallery
                              if (_lastCapturedImage != null) {
                                await _saveToGallery(_lastCapturedImage!, food);
                              }
                              
                              // ✅ FIXED: Call callback and return food
                              if (mounted) {
                                widget.onFoodScanned(food);
                                // Small delay to ensure callback completes
                                await Future.delayed(const Duration(milliseconds: 150));
                                if (mounted) {
                                  Navigator.pop(context, food);
                                }
                              }
                            },
                            style: ElevatedButton.styleFrom(
                              backgroundColor: const Color(0xFFFF6600),
                              shape: RoundedRectangleBorder(
                                borderRadius: BorderRadius.circular(12),
                              ),
                              padding: const EdgeInsets.symmetric(vertical: 12),
                            ),
                            child: const Text(
                              'ADD TO MEAL',
                              style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.bold,
                              ),
                            ),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildNutrientBox(String label, String value, String unit, Color color) {
    return Column(
      children: [
        Text(
          value,
          style: TextStyle(
            fontSize: 20,
            fontWeight: FontWeight.bold,
            color: color,
          ),
        ),
        const SizedBox(height: 4),
        Text(
          label,
          style: const TextStyle(
            fontSize: 10,
            color: Colors.white54,
          ),
        ),
        Text(
          unit,
          style: TextStyle(
            fontSize: 9,
            color: color.withOpacity(0.7),
          ),
        ),
      ],
    );
  }
}