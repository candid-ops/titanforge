import 'dart:math';
import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:flutter/foundation.dart';

class EmailOTPService {
  static String? _currentOTP;
  static String? _currentEmail;
  static DateTime? _otpExpiry;
  static int _attempts = 0;
  static DateTime? _lockoutTime;
  
  // 👇 CONSTANTS
  static const int MAX_ATTEMPTS = 5;  // 👈 ADD THIS
  static const Duration LOCKOUT_DURATION = Duration(minutes: 5);
  static const Duration OTP_EXPIRY_DURATION = Duration(minutes: 5);
  static const Duration RESEND_COOLDOWN = Duration(seconds: 60);
  static DateTime? _lastResendTime;
  
  static const String _baseUrl = 'https://nonphilosophic-alicia-nonadjoining.ngrok-free.dev';
  
  static String _generateOTP() {
    final random = Random();
    return (100000 + random.nextInt(900000)).toString();
  }
  
  static bool _isOTPExpired() {
    if (_otpExpiry == null) return true;
    return DateTime.now().isAfter(_otpExpiry!);
  }
  
  static bool _isLockedOut() {
    if (_lockoutTime == null) return false;
    return DateTime.now().isBefore(_lockoutTime!);
  }
  
  static String? _getLockoutTimeRemaining() {
    if (_lockoutTime == null) return null;
    final remaining = _lockoutTime!.difference(DateTime.now());
    if (remaining.isNegative) return null;
    final minutes = remaining.inMinutes;
    final seconds = remaining.inSeconds.remainder(60);
    return '$minutes:${seconds.toString().padLeft(2, '0')}';
  }
  
  static bool _canResend() {
    if (_lastResendTime == null) return true;
    return DateTime.now().isAfter(_lastResendTime!.add(RESEND_COOLDOWN));
  }
  
  static String? _getResendCooldownRemaining() {
    if (_lastResendTime == null) return null;
    final remaining = _lastResendTime!.add(RESEND_COOLDOWN).difference(DateTime.now());
    if (remaining.isNegative) return null;
    return '${remaining.inSeconds}s';
  }
  
  static Future<bool> sendOTP(String email) async {
    if (!_canResend()) {
      final remaining = _getResendCooldownRemaining();
      print('⚠️ Please wait $remaining before resending OTP');
      throw Exception('Please wait $remaining before requesting a new OTP');
    }
    
    if (_isLockedOut()) {
      final remaining = _getLockoutTimeRemaining();
      print('⛔ Too many failed attempts. Locked out for $remaining');
      throw Exception('Too many failed attempts. Please wait $remaining minutes.');
    }
    
    try {
      _attempts = 0;
      _lockoutTime = null;
      _lastResendTime = DateTime.now();
      
      _currentOTP = _generateOTP();
      _currentEmail = email;
      _otpExpiry = DateTime.now().add(OTP_EXPIRY_DURATION);
      
      if (kDebugMode) {
        print('📧 OTP sent to $email (hidden for security)');
        print('⏰ OTP expires in ${OTP_EXPIRY_DURATION.inMinutes} minutes');
      }
      
      final response = await http.post(
        Uri.parse('$_baseUrl/api/otp/send'),
        headers: {'Content-Type': 'application/json'},
        body: jsonEncode({
          'email': email,
          'otp': _currentOTP,
        }),
      ).timeout(const Duration(seconds: 30));
      
      if (response.statusCode == 200) {
        if (kDebugMode) {
          print('✅ OTP sent successfully');
        }
        return true;
      } else {
        print('❌ Backend error: ${response.body}');
        return false;
      }
    } catch (e) {
      print('❌ Send OTP error: $e');
      return false;
    }
  }
  
  static Future<bool> verifyOTP(String userOTP) async {
    if (_isLockedOut()) {
      final remaining = _getLockoutTimeRemaining();
      print('⛔ Too many failed attempts. Locked out for $remaining');
      throw Exception('Too many failed attempts. Please wait $remaining minutes.');
    }
    
    if (_currentOTP == null) {
      print('⚠️ No OTP has been sent');
      return false;
    }
    
    if (_isOTPExpired()) {
      print('⚠️ OTP has expired');
      _currentOTP = null;
      _currentEmail = null;
      _otpExpiry = null;
      _attempts = 0;
      throw Exception('OTP has expired. Please request a new one.');
    }
    
    final isValid = _currentOTP == userOTP;
    
    if (isValid) {
      if (kDebugMode) {
        print('✅ OTP verified successfully');
      }
      _currentOTP = null;
      _currentEmail = null;
      _otpExpiry = null;
      _attempts = 0;
      _lockoutTime = null;
      _lastResendTime = null;
      return true;
    } else {
      _attempts++;
      final remainingAttempts = MAX_ATTEMPTS - _attempts;
      print('❌ Invalid OTP. Attempts remaining: $remainingAttempts');
      
      if (_attempts >= MAX_ATTEMPTS) {
        _lockoutTime = DateTime.now().add(LOCKOUT_DURATION);
        _currentOTP = null;
        _currentEmail = null;
        _otpExpiry = null;
        print('⛔ Too many failed attempts. Locked out for ${LOCKOUT_DURATION.inMinutes} minutes.');
        throw Exception('Too many failed attempts. Please wait ${LOCKOUT_DURATION.inMinutes} minutes.');
      }
      
      return false;
    }
  }
  
  // 👇 GETTERS FOR UI
  static String? get currentEmail => _currentEmail;
  static int get remainingAttempts => MAX_ATTEMPTS - _attempts;
  static bool get isLockedOut => _isLockedOut();
  static bool get canResend => _canResend();
  static String? get resendCooldown => _getResendCooldownRemaining();
  static String? get lockoutTimeRemaining => _getLockoutTimeRemaining();
  
  static void clearOTP() {
    _currentOTP = null;
    _currentEmail = null;
    _otpExpiry = null;
    _attempts = 0;
    _lockoutTime = null;
    _lastResendTime = null;
  }
}