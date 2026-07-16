import 'dart:convert';
import 'dart:typed_data';
import 'package:http/http.dart' as http;
import 'package:flutter_image_compress/flutter_image_compress.dart';
import '../core/constants/app_secrets.dart';

class FoodScannerService {
  static const String _openFoodFactsUrl = 'https://world.openfoodfacts.org/api/v0/product/';
  static const String _geminiVisionUrl = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent';
  
  // Use ALL keys for vision (keys 1-7)
  final List<String> _visionKeys = [
    AppSecrets.geminiApiKey1,
    AppSecrets.geminiApiKey2,
    AppSecrets.geminiApiKey3,
    AppSecrets.geminiApiKey4,
    AppSecrets.geminiApiKey5,
    AppSecrets.geminiApiKey6,
    AppSecrets.geminiApiKey7,
  ].where((key) => key.isNotEmpty && !key.contains('YOUR_')).toList();
  
  int _currentKeyIndex = 0;
  
  // Barcode scanning with calorie estimation fallback
  Future<ScannedFood?> scanByBarcode(String barcode) async {
    try {
      print('🔍 Scanning barcode: $barcode');
      final response = await http.get(
        Uri.parse('$_openFoodFactsUrl$barcode.json'),
      ).timeout(const Duration(seconds: 10));
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        
        if (data['status'] == 1) {
          final product = data['product'];
          final nutriments = product['nutriments'] ?? {};
          
          int calories = (nutriments['energy-kcal'] ?? 0).toInt();
          String productName = product['product_name'] ?? 'Unknown Food';
          
          // ⭐ FALLBACK: If calories are 0, estimate from name
          if (calories == 0) {
            calories = _estimateCaloriesFromName(productName);
            print('⚠️ No calorie data for "$productName", estimated: $calories kcal');
          } else {
            print('✅ Found product: $productName - $calories kcal');
          }
          
          return ScannedFood(
            name: productName,
            brand: product['brands'] ?? 'Unknown Brand',
            calories: calories.toDouble(),
            protein: (nutriments['proteins'] ?? 0).toDouble(),
            carbs: (nutriments['carbohydrates'] ?? 0).toDouble(),
            fat: (nutriments['fat'] ?? 0).toDouble(),
            servingSize: product['serving_size'] ?? '100g',
            imageUrl: product['image_front_small_url'] ?? '',
            source: 'barcode',
          );
        }
      }
      print('❌ Barcode not found');
      return null;
    } catch (e) {
      print('Barcode scan error: $e');
      return null;
    }
  }
  
  // ⭐ Estimate calories from food name
  int _estimateCaloriesFromName(String name) {
    final lowerName = name.toLowerCase();
    
    // Drinks
    if (lowerName.contains('coke') || lowerName.contains('cola')) return 139;
    if (lowerName.contains('sprite')) return 140;
    if (lowerName.contains('fanta')) return 160;
    if (lowerName.contains('pepsi')) return 150;
    if (lowerName.contains('juice')) return 110;
    if (lowerName.contains('water')) return 0;
    if (lowerName.contains('monster')) return 210;
    if (lowerName.contains('gatorade')) return 80;
    
    // Snacks
    if (lowerName.contains('chips') || lowerName.contains('crisps')) return 150;
    if (lowerName.contains('chocolate')) return 220;
    if (lowerName.contains('cookie')) return 80;
    if (lowerName.contains('candy')) return 60;
    if (lowerName.contains('popcorn')) return 120;
    if (lowerName.contains('pretzel')) return 110;
    if (lowerName.contains('nuts') || lowerName.contains('almond')) return 160;
    
    // Meals
    if (lowerName.contains('pizza')) return 285;
    if (lowerName.contains('burger')) return 550;
    if (lowerName.contains('sandwich')) return 450;
    if (lowerName.contains('salad')) return 350;
    if (lowerName.contains('pasta')) return 400;
    if (lowerName.contains('rice')) return 200;
    if (lowerName.contains('sushi')) return 300;
    
    // Dairy
    if (lowerName.contains('milk')) return 120;
    if (lowerName.contains('yogurt')) return 150;
    if (lowerName.contains('cheese')) return 100;
    if (lowerName.contains('ice cream')) return 250;
    
    // Breakfast
    if (lowerName.contains('cereal')) return 150;
    if (lowerName.contains('oatmeal')) return 160;
    if (lowerName.contains('granola')) return 200;
    
    // Bread
    if (lowerName.contains('bread')) return 80;
    if (lowerName.contains('bagel')) return 250;
    if (lowerName.contains('croissant')) return 230;
    
    // Default
    return 200;
  }
  
  // AI Vision - tries all available keys
  Future<ScannedFood?> scanByPhoto(XFile imageFile) async {
    if (_visionKeys.isEmpty) {
      print('❌ No vision API keys available');
      return null;
    }
    
    try {
      // Compress image
      print('📸 Compressing image...');
      final bytes = await imageFile.readAsBytes();
      final compressedBytes = await _compressImage(bytes);
      final base64Image = base64Encode(compressedBytes ?? bytes);
      print('✅ Image compressed, size: ${base64Image.length} chars');
      
      // PROMPT - asks for name, calories, protein, carbs, fat
      const prompt = 'What food is this? Use SHORT name (max 2 words). Reply with JSON: {"name":"food","calories":0,"protein":0,"carbs":0,"fat":0}';
      
      // Try all vision API keys
      for (int attempt = 0; attempt < _visionKeys.length; attempt++) {
        final apiKey = _visionKeys[_currentKeyIndex];
        _currentKeyIndex = (_currentKeyIndex + 1) % _visionKeys.length;
        
        final url = '$_geminiVisionUrl?key=$apiKey';
        
        try {
          print('🔍 Vision API - Trying key ${attempt + 1}/${_visionKeys.length}');
          
          final response = await http.post(
            Uri.parse(url),
            headers: {'Content-Type': 'application/json'},
            body: jsonEncode({
              'contents': [
                {
                  'parts': [
                    {'text': prompt},
                    {
                      'inlineData': {
                        'mimeType': 'image/jpeg',
                        'data': base64Image,
                      }
                    }
                  ]
                }
              ],
              'generationConfig': {
                'temperature': 0.2,
                'maxOutputTokens': 850,
              }
            }),
          ).timeout(const Duration(seconds: 30));
          
          print('📡 Response status: ${response.statusCode}');
          
          if (response.statusCode == 200) {
            final data = jsonDecode(response.body);
            final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
            if (text != null && text.trim().isNotEmpty) {
              print('✅ Vision scan successful!');
              print('Raw response: $text');
              final result = _parseVisionResponse(text);
              if (result != null) {
                print('✅ Parsed: ${result.name} - ${result.calories} kcal, P:${result.protein}, C:${result.carbs}, F:${result.fat}');
                return result;
              }
            }
          } else if (response.statusCode == 429) {
            print('⚠️ Vision key rate limited, trying next...');
            continue;
          } else {
            print('❌ Vision API error: ${response.statusCode}');
            print('Response body: ${response.body}');
          }
          
        } catch (e) {
          print('❌ Vision error with key: $e');
          continue;
        }
      }
      
      return null;
      
    } catch (e) {
      print('❌ Vision analysis error: $e');
      return null;
    }
  }
  
  Future<Uint8List?> _compressImage(Uint8List bytes) async {
    try {
      return await FlutterImageCompress.compressWithList(
        bytes,
        minHeight: 300,
        minWidth: 300,
        quality: 60,
      );
    } catch (e) {
      print('Compression error: $e');
      return bytes;
    }
  }
  
  ScannedFood? _parseVisionResponse(String responseText) {
    try {
      String cleanJson = responseText.trim();
      
      // Remove markdown code blocks
      if (cleanJson.contains('```json')) {
        cleanJson = cleanJson.split('```json')[1].split('```')[0];
      } else if (cleanJson.contains('```')) {
        cleanJson = cleanJson.split('```')[1];
      }
      
      cleanJson = cleanJson.trim();
      
      // Find JSON object boundaries
      int startIdx = -1;
      int braceCount = 0;
      
      for (int i = 0; i < cleanJson.length; i++) {
        if (cleanJson[i] == '{') {
          if (startIdx == -1) startIdx = i;
          braceCount++;
        } else if (cleanJson[i] == '}') {
          braceCount--;
          if (braceCount == 0 && startIdx != -1) {
            cleanJson = cleanJson.substring(startIdx, i + 1);
            break;
          }
        }
      }
      
      print('Cleaned JSON: $cleanJson');
      
      // Parse the JSON
      final json = jsonDecode(cleanJson);
      
      // Extract values with fallbacks
      final name = json['name'] ?? 'Unknown Food';
      
      double calories = 300;
      if (json['calories'] != null) {
        if (json['calories'] is num) {
          calories = (json['calories'] as num).toDouble();
        } else if (json['calories'] is String) {
          calories = double.tryParse(json['calories']) ?? 300;
        }
      }
      
      double protein = 0;
      if (json['protein'] != null) {
        if (json['protein'] is num) {
          protein = (json['protein'] as num).toDouble();
        } else if (json['protein'] is String) {
          protein = double.tryParse(json['protein']) ?? 0;
        }
      }
      
      double carbs = 0;
      if (json['carbs'] != null) {
        if (json['carbs'] is num) {
          carbs = (json['carbs'] as num).toDouble();
        } else if (json['carbs'] is String) {
          carbs = double.tryParse(json['carbs']) ?? 0;
        }
      }
      
      double fat = 0;
      if (json['fat'] != null) {
        if (json['fat'] is num) {
          fat = (json['fat'] as num).toDouble();
        } else if (json['fat'] is String) {
          fat = double.tryParse(json['fat']) ?? 0;
        }
      }
      
      final portion = json['portion'] ?? '1 serving';
      
      print('✅ Parsed: $name - ${calories.round()} kcal, P:$protein, C:$carbs, F:$fat');
      
      return ScannedFood(
        name: name,
        brand: 'AI Analyzed',
        calories: calories,
        protein: protein,
        carbs: carbs,
        fat: fat,
        servingSize: portion,
        imageUrl: '',
        source: 'vision',
      );
      
    } catch (e) {
      print('Parse error: $e');
      print('Failed to parse: $responseText');
      
      // IMPROVED FALLBACK - extracts name, calories, protein, carbs, fat from partial response
      try {
        final nameMatch = RegExp(r'"name":\s*"([^"]+)"').firstMatch(responseText);
        final calMatch = RegExp(r'"calories":\s*(\d+)').firstMatch(responseText);
        final proteinMatch = RegExp(r'"protein":\s*(\d+)').firstMatch(responseText);
        final carbsMatch = RegExp(r'"carbs":\s*(\d+)').firstMatch(responseText);
        final fatMatch = RegExp(r'"fat":\s*(\d+)').firstMatch(responseText);
        
        if (nameMatch != null) {
          String name = nameMatch.group(1)!;
          int calories = calMatch != null ? int.tryParse(calMatch.group(1)!) ?? 300 : 300;
          int protein = proteinMatch != null ? int.tryParse(proteinMatch.group(1)!) ?? 0 : 0;
          int carbs = carbsMatch != null ? int.tryParse(carbsMatch.group(1)!) ?? 0 : 0;
          int fat = fatMatch != null ? int.tryParse(fatMatch.group(1)!) ?? 0 : 0;
          
          print('✅ Fallback: $name - $calories kcal, P:$protein, C:$carbs, F:$fat');
          return ScannedFood(
            name: name,
            brand: 'AI Analyzed',
            calories: calories.toDouble(),
            protein: protein.toDouble(),
            carbs: carbs.toDouble(),
            fat: fat.toDouble(),
            servingSize: '1 serving',
            imageUrl: '',
            source: 'vision',
          );
        }
      } catch (_) {}
      
      return null;
    }
  }
}

class ScannedFood {
  final String name;
  final String brand;
  final double calories;
  final double protein;
  final double carbs;
  final double fat;
  final String servingSize;
  final String imageUrl;
  final String source;
  
  ScannedFood({
    required this.name,
    required this.brand,
    required this.calories,
    required this.protein,
    required this.carbs,
    required this.fat,
    required this.servingSize,
    required this.imageUrl,
    required this.source,
  });
}