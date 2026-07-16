import 'dart:convert';
import 'package:http/http.dart' as http;

class EmailService {
  static const String _baseUrl = 'https://nonphilosophic-alicia-nonadjoining.ngrok-free.dev';
  static String get baseUrl => _baseUrl;
  
  // Send welcome email
  static Future<bool> sendWelcomeEmail(String userEmail, String userName) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/email/welcome'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userEmail': userEmail,
          'userName': userName,
        }),
      ).timeout(const Duration(seconds: 30));
      
      if (response.statusCode == 200) {
        print('✅ Welcome email sent to $userEmail');
        return true;
      } else {
        print('❌ Failed: ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ Email error: $e');
      return false;
    }
  }
  
  // Send premium receipt email
  static Future<bool> sendPremiumReceiptEmail({
    required String userEmail,
    required String userName,
    required String planName,
    required double amount,
    required String transactionId,
    required String transactionDate,
    required String expiryDate,
    required String phoneNumber,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/email/premium-receipt'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userEmail': userEmail,
          'userName': userName,
          'planName': planName,
          'amount': amount.toString(),
          'transactionId': transactionId,
          'transactionDate': transactionDate,
          'expiryDate': expiryDate,
          'phoneNumber': phoneNumber,
        }),
      ).timeout(const Duration(seconds: 30));
      
      if (response.statusCode == 200) {
        print('✅ Premium receipt email sent to $userEmail');
        return true;
      } else {
        print('❌ Failed: ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ Email error: $e');
      return false;
    }
  }
  
  // Send payment receipt email
  static Future<bool> sendPaymentReceiptEmail({
    required String userEmail,
    required String userName,
    required String planName,
    required double amount,
    required String transactionId,
    required String transactionDate,
    required String phoneNumber,
    required String receiptNumber,
  }) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/email/payment-receipt'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'userEmail': userEmail,
          'userName': userName,
          'planName': planName,
          'amount': amount.toString(),
          'transactionId': transactionId,
          'transactionDate': transactionDate,
          'phoneNumber': phoneNumber,
          'receiptNumber': receiptNumber,
        }),
      ).timeout(const Duration(seconds: 30));
      
      if (response.statusCode == 200) {
        print('✅ Payment receipt email sent to $userEmail');
        return true;
      } else {
        print('❌ Failed: ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ Email error: $e');
      return false;
    }
  }
}