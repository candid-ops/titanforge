import 'dart:convert';
import 'package:http/http.dart' as http;
import '../core/constants/app_secrets.dart';

class AiService {
  // Add all your API keys here
  static final List<String> _apiKeys = [
    AppSecrets.geminiApiKey1,
    AppSecrets.geminiApiKey2,
    AppSecrets.geminiApiKey3,
  ];
  
  int _currentKeyIndex = 0;
  
  Future<String> chat(List<Map<String, String>> history, {int retryCount = 0}) async {
    // Build conversation context
    String conversation = "";
    for (var msg in history) {
      if (msg['content'] != null && msg['content']!.isNotEmpty) {
        conversation += "${msg['role'] == 'user' ? 'User' : 'Nova'}: ${msg['content']}\n";
      }
    }
    
    // Try each key if we get rate limited
    for (int attempt = 0; attempt < _apiKeys.length; attempt++) {
      final apiKey = _apiKeys[_currentKeyIndex];
      _currentKeyIndex = (_currentKeyIndex + 1) % _apiKeys.length;
      
      final url = 'https://generativelanguage.googleapis.com/v1beta/models/gemini-2.5-flash:generateContent?key=$apiKey';
      
      try {
        final response = await http.post(
          Uri.parse(url),
          headers: {'Content-Type': 'application/json'},
          body: jsonEncode({
            'contents': [
              {
                'parts': [
                  {'text': 'You are Nova, a chill fitness coach and friend. Talk naturally like a real person. Short responses. Be real.\n\n$conversation\nNova:'}
                ]
              }
            ]
          }),
        ).timeout(const Duration(seconds: 15));
        
        if (response.statusCode == 200) {
          final data = jsonDecode(response.body);
          final text = data['candidates']?[0]?['content']?['parts']?[0]?['text'];
          if (text != null && text.toString().trim().isNotEmpty) {
            return text.toString().trim();
          }
          return "Say that again?";
        }
        
        // If rate limited (429), try next key
        if (response.statusCode == 429) {
          print('Key rate limited, trying next key...');
          continue;
        }
        
        // Handle other errors
        if (response.statusCode == 503 && retryCount < 3) {
          await Future.delayed(Duration(seconds: retryCount + 1));
          return chat(history, retryCount: retryCount + 1);
        }
        
        return "Error: ${response.statusCode}";
        
      } catch (e) {
        print('Error with key: $e');
        continue; // Try next key
      }
    }
    
    return "All keys are busy. Try again in a moment.";
  }
}