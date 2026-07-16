import 'package:permission_handler/permission_handler.dart';
import 'package:flutter/material.dart';

class CameraPermission {
  // Request camera permission
  static Future<bool> request() async {
    try {
      PermissionStatus status = await Permission.camera.request();
      
      if (status.isGranted) {
        print('✅ Camera permission granted');
        return true;
      } else if (status.isDenied) {
        print('❌ Camera permission denied');
        return false;
      } else if (status.isPermanentlyDenied) {
        print('⚠️ Camera permission permanently denied');
        return false;
      }
      return false;
    } catch (e) {
      print('Error requesting camera permission: $e');
      return false;
    }
  }
  
  // Check if permission is already granted
  static Future<bool> isGranted() async {
    return await Permission.camera.isGranted;
  }
  
  // Show dialog when permission is permanently denied
  static Future<void> showSettingsDialog(BuildContext context) async {
    return showDialog(
      context: context,
      barrierDismissible: false,
      builder: (BuildContext context) {
        return AlertDialog(
          backgroundColor: const Color(0xFF1A1A2E),
          shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
          title: const Text('Camera Permission Required', style: TextStyle(color: Colors.white)),
          content: const Text(
            'TitanForge AI needs camera permission to take photos for:\n\n'
            '• Body analysis\n'
            '• Food scanning\n'
            '• Progress pictures\n\n'
            'Please enable camera permission in settings.',
            style: TextStyle(color: Colors.white70),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context),
              child: const Text('Cancel', style: TextStyle(color: Colors.white54)),
            ),
            ElevatedButton(
              onPressed: () {
                Navigator.pop(context);
                openAppSettings();
              },
              style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFFF6600)),
              child: const Text('Open Settings', style: TextStyle(color: Colors.white)),
            ),
          ],
        );
      },
    );
  }
}