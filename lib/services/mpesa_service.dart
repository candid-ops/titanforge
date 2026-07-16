import 'dart:convert';
import 'package:http/http.dart' as http;

class MpesaService {
  static const String _baseUrl = 'https://nonphilosophic-alicia-nonadjoining.ngrok-free.dev';
  
  final List<Map<String, dynamic>> plans = [
    {
      'id': 'test_plan',
      'name': '🧪 Test Plan',
      'price': 1,
      'priceMpesa': 1,
      'duration': '1 day',
      'features': [
        'Test premium features',
        'Valid for 24 hours',
        'Full premium access',
        'For testing purposes',
      ],
      'popular': false,
      'test': true,
    },
    {
      'id': 'basic_monthly',
      'name': 'Basic Monthly',
      'price': 299,
      'priceMpesa': 299,
      'duration': '30 days',
      'features': [
        'Unlimited workouts',
        'Basic analytics',
        'Community access',
        'Email support',
      ],
      'popular': false,
    },
    {
      'id': 'pro_monthly',
      'name': 'Pro Monthly',
      'price': 599,
      'priceMpesa': 599,
      'duration': '30 days',
      'features': [
        'Everything in Basic',
        'AI personalized plans',
        'Advanced analytics',
        'Priority support',
        'Download workouts',
      ],
      'popular': true,
    },
    {
      'id': 'pro_yearly',
      'name': 'Pro Yearly',
      'price': 4999,
      'priceMpesa': 4999,
      'duration': '365 days',
      'features': [
        'Everything in Pro',
        'Save 30%',
        '1-on-1 coaching session',
        'Exclusive content',
        'Free merch',
      ],
      'popular': false,
      'save': '30%',
    },
  ];
  
  Future<Map<String, dynamic>> initiatePayment({
    required String phoneNumber,
    required int amount,
    required String planId,
    required String userId,
  }) async {
    try {
      String formattedPhone = _formatPhoneNumber(phoneNumber);
      
      print('Initiating payment for: $formattedPhone, amount: $amount');
      
      final response = await http.post(
        Uri.parse('$_baseUrl/api/mpesa/stkpush'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'phoneNumber': formattedPhone,
          'amount': amount,
          'planId': planId,
          'userId': userId,
          'accountReference': 'TITAN${DateTime.now().millisecondsSinceEpoch}',
          'transactionDesc': 'TitanForge Premium Subscription',
        }),
      ).timeout(const Duration(seconds: 30));
      
      print('Response status: ${response.statusCode}');
      print('Response body: ${response.body}');
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        return {
          'success': true,
          'checkoutRequestId': data['CheckoutRequestID'],
          'message': 'STK Push sent. Check your phone to complete payment.',
        };
      } else {
        return {
          'success': false,
          'message': 'Failed to initiate payment. Status: ${response.statusCode}',
        };
      }
    } catch (e) {
      return {
        'success': false,
        'message': 'Network error: $e',
      };
    }
  }
  
  Future<Map<String, dynamic>> checkPaymentStatus(String checkoutRequestId) async {
    try {
      final response = await http.post(
        Uri.parse('$_baseUrl/api/mpesa/status'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'checkoutRequestId': checkoutRequestId,
        }),
      ).timeout(const Duration(seconds: 30));
      
      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);
        print('📊 Status check: $data');
        
        // Handle different response formats
        if (data['ResultCode'] != null) {
          return {
            'ResultCode': data['ResultCode'].toString(),
            'ResultDesc': data['ResultDesc'] ?? '',
          };
        } else if (data['ResponseCode'] != null && data['ResponseCode'] == '0') {
          return {
            'ResultCode': '0',
            'ResultDesc': 'Payment successful',
          };
        } else if (data['Body'] != null && data['Body']['stkCallback'] != null) {
          return {
            'ResultCode': data['Body']['stkCallback']['ResultCode'].toString(),
            'ResultDesc': data['Body']['stkCallback']['ResultDesc'] ?? '',
          };
        }
        
        return data;
      } else {
        return {'ResultCode': 'error', 'ResultDesc': 'Failed to check status'};
      }
    } catch (e) {
      print('❌ Status check error: $e');
      return {'ResultCode': 'error', 'ResultDesc': e.toString()};
    }
  }
  
  String _formatPhoneNumber(String phone) {
    String cleaned = phone.replaceAll(RegExp(r'\D'), '');
    if (cleaned.startsWith('0')) {
      cleaned = '254${cleaned.substring(1)}';
    } else if (cleaned.startsWith('254')) {
      cleaned = cleaned;
    } else if (!cleaned.startsWith('254')) {
      cleaned = '254$cleaned';
    }
    return cleaned;
  }
}