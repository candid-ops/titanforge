import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../core/constants/app_secrets.dart';

class BodyAnalysisService {
  // ✅ USING THE SAME MODEL THAT WORKS FOR FOOD ANALYSIS
  static const String _geminiUrl = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';
  
  final List<String> _apiKeys = [
    AppSecrets.geminiApiKey1,
    AppSecrets.geminiApiKey2,
    AppSecrets.geminiApiKey3,
    AppSecrets.geminiApiKey4,
    AppSecrets.geminiApiKey5,
    AppSecrets.geminiApiKey6,
    AppSecrets.geminiApiKey7,
  ].where((key) => key.isNotEmpty && !key.contains('YOUR_')).toList();
  
  int _currentKeyIndex = 0;
  
  Future<BodyAnalysis?> analyzeBodyPhoto(XFile imageFile) async {
    if (_apiKeys.isEmpty) return null;
    
    try {
      final bytes = await imageFile.readAsBytes();
      final compressedBytes = await _compressImage(bytes);
      final base64Image = base64Encode(compressedBytes ?? bytes);
      
      print('📸 Image size: ${base64Image.length} chars');
      print('🔍 Using model: gemini-2.5-flash (same as food scanner)');
      
      // ✅ REMOVED THE 0-35 LIMIT - now it can be ANY number
      const prompt = '''
Analyze this person's body from the photo. Return ONLY this JSON:

{"bodyType":"ectomorph or mesomorph or endomorph","bodyFatPercent":number,"muscleMass":"low/medium/high","analysis":"one sentence"}
''';
      
      for (int attempt = 0; attempt < _apiKeys.length; attempt++) {
        final apiKey = _apiKeys[_currentKeyIndex];
        _currentKeyIndex = (_currentKeyIndex + 1) % _apiKeys.length;
        
        final url = '$_geminiUrl?key=$apiKey';
        
        try {
          print('🔍 Trying key ${attempt + 1}...');
          
          final response = await http.post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt},
                    {'inlineData': {'mimeType': 'image/jpeg', 'data': base64Image}}
                  ]
                }
              ],
              'generationConfig': {
                'temperature': 0.2,
                'maxOutputTokens': 800,
              }
            }),
          ).timeout(const Duration(seconds: 20));
          
          print('📡 Status: ${response.statusCode}');
          
          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
            if (text != null && text.isNotEmpty && text.contains('{')) {
              print('✅ Response: $text');
              final result = _parseResponse(text);
              if (result != null) {
                print('✅ Body type: ${result.bodyType}, Body fat: ${result.bodyFatPercent}%');
                return result;
              }
            }
          } else if (response.statusCode == 429) {
            print('⚠️ Rate limited, trying next key...');
            await Future.delayed(const Duration(milliseconds: 500));
            continue;
          } else {
            print('❌ Error: ${response.statusCode}');
          }
        } catch (e) {
          print('❌ Exception: $e');
          continue;
        }
      }
      
      print('⚠️ All API attempts failed');
      return null;
      
    } catch (e) {
      print('❌ Fatal error: $e');
      return null;
    }
  }
  
  Future<Uint8List?> _compressImage(Uint8List bytes) async {
    try {
      return await FlutterImageCompress.compressWithList(
        bytes,
        minHeight: 300,
        minWidth: 300,
        quality: 50,
      );
    } catch (e) {
      return bytes;
    }
  }
  
  BodyAnalysis? _parseResponse(String text) {
    try {
      String clean = text.trim();
      
      if (clean.contains('```json')) {
        clean = clean.split('```json')[1].split('```')[0];
      } else if (clean.contains('```')) {
        clean = clean.split('```')[1];
      }
      
      final start = clean.indexOf('{');
      final end = clean.lastIndexOf('}');
      if (start != -1 && end != -1 && end > start) {
        clean = clean.substring(start, end + 1);
      }
      
      print('📝 Parsing: $clean');
      final json = jsonDecode(clean);
      
      String bodyType = json['bodyType']?.toString().toLowerCase() ?? 'mesomorph';
      if (!['ectomorph', 'mesomorph', 'endomorph'].contains(bodyType)) {
        bodyType = 'mesomorph';
      }
      
      // ✅ NO LIMIT - keep whatever number the AI returns
      double bodyFat = (json['bodyFatPercent'] ?? 18).toDouble();
      
      return BodyAnalysis(
        bodyType: bodyType,
        bodyFatPercent: bodyFat,
        muscleMass: json['muscleMass'] ?? 'medium',
        analysis: json['analysis'] ?? 'Analysis complete',
        recommendations: _getRecommendations(bodyType, bodyFat),
      );
    } catch (e) {
      print('Parse error: $e');
      return null;
    }
  }
  
  // ✅ Updated recommendations based on both body type AND actual body fat
  List<String> _getRecommendations(String bodyType, double bodyFat) {
    // If body fat is high, prioritize fat loss recommendations
    if (bodyFat > 30) {
      return [
        'Focus on fat loss with a calorie deficit of 300-500 calories',
        'Incorporate strength training 3-4x per week',
        'Add cardio 2-3x per week (including HIIT)',
        'Prioritize protein and fiber in every meal',
        'Track your daily steps (aim for 8,000-10,000)',
        'Get 7-8 hours of quality sleep',
      ];
    } else if (bodyFat > 25) {
      return [
        'Create a moderate calorie deficit of 200-300 calories',
        'Train each muscle group 2x per week',
        'Include HIIT workouts 2x per week',
        'Increase protein intake to 1.6-2g per kg',
        'Drink plenty of water throughout the day',
      ];
    } else if (bodyFat > 18) {
      return [
        'Maintain balanced nutrition at maintenance or slight deficit',
        'Progressive overload in strength training',
        'Train each muscle group 2x per week',
        'Keep protein intake high',
        'Stay consistent with your routine',
      ];
    } else {
      return [
        'Focus on muscle building and strength gains',
        'Eat at maintenance or slight surplus (100-200 calories)',
        'Prioritize compound lifts (squat, deadlift, bench)',
        'Train each muscle group 2x per week',
        'Ensure adequate protein intake (1.6-2.2g per kg)',
      ];
    }
  }
}

class BodyAnalysis {
  final String bodyType;
  final double bodyFatPercent;
  final String muscleMass;
  final String analysis;
  final List<String> recommendations;
  
  BodyAnalysis({
    required this.bodyType,
    required this.bodyFatPercent,
    required this.muscleMass,
    required this.analysis,
    required this.recommendations,
  });
}