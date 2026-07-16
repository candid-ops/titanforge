import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'dart:async';
import '../../../core/constants/app_colors.dart';
import '../../../core/constants/app_sizes.dart';
import '../../../core/widgets/glow_button.dart';
import '../../../core/widgets/glass_card.dart';
import '../../../core/widgets/neon_text.dart';
import '../../dashboard/presentation/main_shell.dart';
import '../../admin/presentation/admin_dashboard.dart';
import '../../../services/auth_service.dart';
import '../../../services/email_otp_service.dart';
import '../../../services/email_service.dart';
import 'login_screen.dart';

class RegisterScreen extends StatefulWidget {
  const RegisterScreen({super.key});

  @override
  State<RegisterScreen> createState() => _RegisterScreenState();
}

class _RegisterScreenState extends State<RegisterScreen> {
  final _nameController = TextEditingController();
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _obscurePassword = true;
  bool _isLoading = false;
  String _errorMessage = '';

  final AuthService _auth = AuthService();

  @override
  void dispose() {
    _nameController.dispose();
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _showOTPDialog(String email, String password, User firebaseUser) async {
    final mainContext = context;
    
    Timer? lockoutTimer;
    bool lockoutTimerRunning = false;
    
    await showDialog(
      context: mainContext,
      barrierDismissible: false,
      builder: (BuildContext dialogContext) {
        TextEditingController otpController = TextEditingController();
        bool isVerifying = false;
        bool isResending = false;
        String verificationStatus = '';
        bool isError = false;
        int resendCooldown = 0;
        Timer? resendTimer;
        int lockoutSeconds = 0;
        
        void startLockoutTimerIfNeeded(StateSetter setStateDialog) {
          if (EmailOTPService.isLockedOut && !lockoutTimerRunning) {
            final remaining = EmailOTPService.lockoutTimeRemaining;
            if (remaining != null) {
              final parts = remaining.split(':');
              lockoutSeconds = int.parse(parts[0]) * 60 + int.parse(parts[1]);
              lockoutTimerRunning = true;
              
              lockoutTimer?.cancel();
              lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
                setStateDialog(() {
                  lockoutSeconds--;
                  if (lockoutSeconds <= 0) {
                    timer.cancel();
                    lockoutTimerRunning = false;
                    lockoutSeconds = 0;
                  }
                });
              });
            }
          }
        }
        
        return StatefulBuilder(
          builder: (context, setStateDialog) {
            WidgetsBinding.instance.addPostFrameCallback((_) {
              startLockoutTimerIfNeeded(setStateDialog);
            });
            
            String formatTime(int seconds) {
              final minutes = seconds ~/ 60;
              final remainingSeconds = seconds % 60;
              return '$minutes:${remainingSeconds.toString().padLeft(2, '0')}';
            }
            
            void startLockoutTimer() {
              if (lockoutTimerRunning) return;
              lockoutTimerRunning = true;
              
              final remaining = EmailOTPService.lockoutTimeRemaining;
              if (remaining != null) {
                final parts = remaining.split(':');
                lockoutSeconds = int.parse(parts[0]) * 60 + int.parse(parts[1]);
              } else {
                lockoutSeconds = 300;
              }
              
              lockoutTimer?.cancel();
              lockoutTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
                setStateDialog(() {
                  lockoutSeconds--;
                  if (lockoutSeconds <= 0) {
                    timer.cancel();
                    lockoutTimerRunning = false;
                    lockoutSeconds = 0;
                  }
                });
              });
            }
            
            void startResendCooldown() {
              resendCooldown = 60;
              resendTimer?.cancel();
              resendTimer = Timer.periodic(const Duration(seconds: 1), (timer) {
                setStateDialog(() {
                  resendCooldown--;
                  if (resendCooldown <= 0) {
                    timer.cancel();
                  }
                });
              });
            }
            
            Future<void> verifyOTP() async {
              final otp = otpController.text.trim();
              
              if (otp.length != 6) {
                setStateDialog(() {
                  isError = true;
                  verificationStatus = 'Please enter a valid 6-digit code';
                });
                return;
              }

              setStateDialog(() {
                isVerifying = true;
                isError = false;
                verificationStatus = '🔐 Verifying code...';
              });

              try {
                final isValid = await EmailOTPService.verifyOTP(otp);
                
                if (isValid) {
                  setStateDialog(() {
                    verificationStatus = '✓ Code verified!';
                    isError = false;
                  });
                  
                  // ✅ Update Firestore - email verified
                  await FirebaseFirestore.instance.collection('users').doc(firebaseUser.uid).update({
                    'isEmailVerified': true,
                  });
                  
                  // ✅ SEND WELCOME EMAIL AFTER VERIFICATION
                  final userDoc = await FirebaseFirestore.instance
                      .collection('users')
                      .doc(firebaseUser.uid)
                      .get();
                  final userName = userDoc.data()?['name'] ?? firebaseUser.email?.split('@')[0] ?? 'User';
                  
                  // Send welcome email (don't wait for it)
                  EmailService.sendWelcomeEmail(email, userName).then((success) {
                    if (success) {
                      print('✅ Welcome email sent to $email');
                    } else {
                      print('⚠️ Welcome email failed - user can still use the app');
                    }
                  });
                  
                  await Future.delayed(const Duration(milliseconds: 500));
                  
                  if (dialogContext.mounted) {
                    Navigator.of(dialogContext).pop();
                  }
                  
                  final userRole = userDoc.data()?['role'] as String?;
                  final isAdmin = userRole == 'admin' || userRole == 'super_admin';
                  
                  await Future.delayed(const Duration(milliseconds: 100));
                  
                  if (mainContext.mounted) {
                    Navigator.of(mainContext).pushAndRemoveUntil(
                      MaterialPageRoute(
                        builder: (_) => isAdmin ? const AdminDashboard() : const MainShell(),
                      ),
                      (route) => false,
                    );
                  }
                } else {
                  if (EmailOTPService.isLockedOut) {
                    startLockoutTimer();
                    setStateDialog(() {
                      isError = true;
                      verificationStatus = '';
                    });
                  } else {
                    final remaining = EmailOTPService.remainingAttempts;
                    setStateDialog(() {
                      isError = true;
                      verificationStatus = remaining > 0 
                          ? 'Invalid code. $remaining attempts remaining'
                          : 'Invalid code. Please resend.';
                    });
                  }
                  otpController.clear();
                }
              } catch (e) {
                setStateDialog(() {
                  isError = true;
                  verificationStatus = e.toString();
                });
              } finally {
                setStateDialog(() => isVerifying = false);
              }
            }
            
            Future<void> resendOTP() async {
              if (EmailOTPService.isLockedOut) {
                setStateDialog(() {
                  isError = true;
                  verificationStatus = 'Too many failed attempts. Please wait ${formatTime(lockoutSeconds)}';
                });
                return;
              }

              setStateDialog(() {
                isResending = true;
                verificationStatus = '📧 Sending code...';
                isError = false;
              });

              try {
                final sent = await EmailOTPService.sendOTP(email);
                
                if (sent) {
                  setStateDialog(() {
                    verificationStatus = '✓ New code sent! Check your email.';
                    isError = false;
                  });
                  startResendCooldown();
                  otpController.clear();
                  
                  Future.delayed(const Duration(seconds: 3), () {
                    setStateDialog(() {
                      if (verificationStatus.contains('New code sent')) {
                        verificationStatus = '';
                      }
                    });
                  });
                } else {
                  setStateDialog(() {
                    isError = true;
                    verificationStatus = '✗ Failed to send code. Try again.';
                  });
                }
              } catch (e) {
                setStateDialog(() {
                  isError = true;
                  verificationStatus = e.toString();
                });
              } finally {
                setStateDialog(() => isResending = false);
              }
            }

            return AlertDialog(
              backgroundColor: const Color(0xFF1A1A2E),
              shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(24)),
              title: const Text('Verify Your Email', style: TextStyle(color: Colors.white)),
              content: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  const Icon(Icons.email_outlined, color: Color(0xFFFF6600), size: 48),
                  const SizedBox(height: 16),
                  Text('Enter the 6-digit code sent to:', style: const TextStyle(color: Colors.white70)),
                  const SizedBox(height: 8),
                  Text(email, style: const TextStyle(color: Color(0xFFFF6600), fontWeight: FontWeight.bold)),
                  const SizedBox(height: 20),
                  Container(
                    decoration: BoxDecoration(
                      borderRadius: BorderRadius.circular(12),
                      border: Border.all(
                        color: isError 
                            ? Colors.red.withOpacity(0.5) 
                            : Colors.white.withOpacity(0.2),
                      ),
                    ),
                    child: TextField(
                      controller: otpController,
                      style: const TextStyle(color: Colors.white, fontSize: 20, fontWeight: FontWeight.bold),
                      keyboardType: TextInputType.number,
                      maxLength: 6,
                      textAlign: TextAlign.center,
                      enabled: !(lockoutSeconds > 0),
                      decoration: InputDecoration(
                        hintText: '000000',
                        hintStyle: const TextStyle(color: Colors.white38, fontSize: 20),
                        counterText: '',
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(vertical: 16),
                      ),
                      onChanged: (value) {
                        if (isError) {
                          setStateDialog(() {
                            isError = false;
                            verificationStatus = '';
                          });
                        }
                        if (value.length == 6) {
                          verifyOTP();
                        }
                      },
                    ),
                  ),
                  if (lockoutSeconds > 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: Colors.orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(color: Colors.orange.withOpacity(0.3)),
                        ),
                        child: Row(
                          children: [
                            const Icon(Icons.timer, color: Colors.orange, size: 18),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                'Please wait ${formatTime(lockoutSeconds)} before trying again',
                                style: const TextStyle(
                                  color: Colors.orange,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (verificationStatus.isNotEmpty && lockoutSeconds == 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Container(
                        padding: const EdgeInsets.all(10),
                        decoration: BoxDecoration(
                          color: isError 
                              ? Colors.red.withOpacity(0.1) 
                              : Colors.green.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: isError 
                                ? Colors.red.withOpacity(0.3) 
                                : Colors.green.withOpacity(0.3),
                          ),
                        ),
                        child: Row(
                          children: [
                            Icon(
                              isError ? Icons.error_outline : Icons.check_circle,
                              color: isError ? Colors.red : Colors.green,
                              size: 18,
                            ),
                            const SizedBox(width: 10),
                            Expanded(
                              child: Text(
                                verificationStatus,
                                style: TextStyle(
                                  color: isError ? Colors.red : Colors.green,
                                  fontSize: 13,
                                  fontWeight: FontWeight.w500,
                                ),
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                  if (!EmailOTPService.isLockedOut && lockoutSeconds == 0)
                    Padding(
                      padding: const EdgeInsets.only(top: 12),
                      child: Row(
                        mainAxisAlignment: MainAxisAlignment.spaceBetween,
                        children: [
                          Text(
                            'Attempts remaining: ${EmailOTPService.remainingAttempts}',
                            style: TextStyle(
                              color: EmailOTPService.remainingAttempts <= 2 
                                  ? Colors.orange 
                                  : Colors.white54,
                              fontSize: 12,
                            ),
                          ),
                          GestureDetector(
                            onTap: (resendCooldown > 0 || isResending || lockoutSeconds > 0) 
                                ? null 
                                : resendOTP,
                            child: Text(
                              resendCooldown > 0 
                                  ? 'Resend in ${resendCooldown}s' 
                                  : 'Resend Code',
                              style: TextStyle(
                                color: resendCooldown > 0 
                                    ? Colors.white38 
                                    : const Color(0xFFFF6600),
                                fontWeight: resendCooldown > 0 
                                    ? FontWeight.normal 
                                    : FontWeight.bold,
                                fontSize: 13,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ),
              actions: [
                TextButton(
                  onPressed: () {
                    resendTimer?.cancel();
                    lockoutTimer?.cancel();
                    lockoutTimerRunning = false;
                    Navigator.of(dialogContext).pop();
                    if (mainContext.mounted) {
                      Navigator.of(mainContext).pushReplacement(
                        MaterialPageRoute(builder: (_) => const LoginScreen()),
                      );
                    }
                  },
                  child: const Text('BACK', style: TextStyle(color: Colors.white54)),
                ),
                Expanded(
                  child: ElevatedButton(
                    onPressed: (isVerifying || lockoutSeconds > 0) 
                        ? null 
                        : verifyOTP,
                    style: ElevatedButton.styleFrom(
                      backgroundColor: const Color(0xFFFF6600),
                      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                    ),
                    child: isVerifying 
                        ? const SizedBox(width: 20, height: 20, child: CircularProgressIndicator(strokeWidth: 2))
                        : const Text('VERIFY', style: TextStyle(color: Colors.white)),
                  ),
                ),
              ],
            );
          },
        );
      },
    );
  }

  Future<void> _handleRegister() async {
    if (_nameController.text.isEmpty) {
      setState(() => _errorMessage = 'Please enter your name');
      return;
    }
    if (_emailController.text.isEmpty) {
      setState(() => _errorMessage = 'Please enter your email');
      return;
    }
    if (_passwordController.text.length < 6) {
      setState(() => _errorMessage = 'Password must be at least 6 characters');
      return;
    }

    setState(() {
      _isLoading = true;
      _errorMessage = '';
    });

    try {
      final user = await _auth.registerWithEmail(
        _emailController.text.trim(),
        _passwordController.text,
        _nameController.text.trim(),
      );

      if (user != null && mounted) {
        final sent = await EmailOTPService.sendOTP(_emailController.text.trim());
        setState(() => _isLoading = false);
        
        if (sent && mounted) {
          await _showOTPDialog(_emailController.text.trim(), _passwordController.text, user);
        } else if (mounted) {
          setState(() => _errorMessage = 'Failed to send OTP. Please try again.');
        }
      } else {
        setState(() => _isLoading = false);
      }
    } on FirebaseAuthException catch (e) {
      String message;
      switch (e.code) {
        case 'email-already-in-use':
          message = 'Email already registered. Please login instead.';
          break;
        case 'weak-password':
          message = 'Password is too weak';
          break;
        case 'invalid-email':
          message = 'Invalid email address';
          break;
        default:
          message = 'Registration failed. Please try again.';
      }
      setState(() => _errorMessage = message);
      setState(() => _isLoading = false);
    } catch (e) {
      print('Registration error: $e');
      setState(() => _errorMessage = 'Something went wrong. Please try again.');
      setState(() => _isLoading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      backgroundColor: AppColors.background,
      appBar: AppBar(
        backgroundColor: Colors.transparent,
        leading: IconButton(
          icon: const Icon(Icons.arrow_back_ios_rounded,
              color: AppColors.textSecondary),
          onPressed: () => Navigator.of(context).pop(),
        ),
      ),
      body: Stack(
        children: [
          Positioned(
            top: -60,
            right: -60,
            child: Container(
              width: 250,
              height: 250,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                gradient: RadialGradient(
                  colors: [
                    AppColors.neonPurple.withOpacity(0.12),
                    Colors.transparent,
                  ],
                ),
              ),
            ),
          ),
          SafeArea(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: 24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const SizedBox(height: 16),

                  Center(
                    child: Column(
                      children: [
                        const NeonText(
                          'Create Account',
                          fontSize: 28,
                          color: AppColors.neonPurple,
                        ).animate().fadeIn(),

                        const SizedBox(height: 6),

                        const Text(
                          'Join thousands forging their best body',
                          style: TextStyle(
                            color: AppColors.textSecondary,
                            fontSize: 14,
                          ),
                        ).animate().fadeIn(delay: 100.ms),
                      ],
                    ),
                  ),

                  const SizedBox(height: 32),

                  if (_errorMessage.isNotEmpty)
                    Container(
                      margin: const EdgeInsets.only(bottom: 16),
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.red.withOpacity(0.1),
                        borderRadius: BorderRadius.circular(12),
                        border: Border.all(color: Colors.red.withOpacity(0.3)),
                      ),
                      child: Row(
                        children: [
                          const Icon(Icons.error_outline, color: Colors.red, size: 20),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Text(
                              _errorMessage,
                              style: const TextStyle(color: Colors.red, fontSize: 13),
                            ),
                          ),
                        ],
                      ),
                    ).animate().fadeIn(delay: 150.ms),

                  GlassCard(
                    borderColor: AppColors.neonPurple.withOpacity(0.2),
                    padding: const EdgeInsets.all(AppSizes.lg),
                    child: Column(
                      children: [
                        _buildTextField(
                          controller: _nameController,
                          hint: 'Full name',
                          icon: Icons.person_outline_rounded,
                        ).animate().fadeIn(delay: 200.ms),

                        const SizedBox(height: 16),

                        _buildTextField(
                          controller: _emailController,
                          hint: 'Email address',
                          icon: Icons.email_outlined,
                          keyboardType: TextInputType.emailAddress,
                        ).animate().fadeIn(delay: 300.ms),

                        const SizedBox(height: 16),

                        _buildTextField(
                          controller: _passwordController,
                          hint: 'Password (min 6 characters)',
                          icon: Icons.lock_outline_rounded,
                          obscure: _obscurePassword,
                          suffix: IconButton(
                            icon: Icon(
                              _obscurePassword
                                  ? Icons.visibility_outlined
                                  : Icons.visibility_off_outlined,
                              color: AppColors.textMuted,
                              size: 20,
                            ),
                            onPressed: () => setState(
                                () => _obscurePassword = !_obscurePassword),
                          ),
                        ).animate().fadeIn(delay: 400.ms),

                        const SizedBox(height: 24),

                        GlowButton(
                          text: 'Create Account',
                          icon: Icons.rocket_launch_rounded,
                          color: AppColors.neonPurple,
                          isLoading: _isLoading,
                          onTap: _handleRegister,
                        ).animate().fadeIn(delay: 500.ms),
                      ],
                    ),
                  ).animate().fadeIn(delay: 150.ms).slideY(begin: 0.1),

                  const SizedBox(height: 20),

                  const Center(
                    child: Text(
                      'By creating an account you agree to our\nTerms of Service and Privacy Policy',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                        color: AppColors.textMuted,
                        fontSize: 12,
                        height: 1.6,
                      ),
                    ),
                  ).animate().fadeIn(delay: 600.ms),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildTextField({
    required TextEditingController controller,
    required String hint,
    required IconData icon,
    bool obscure = false,
    TextInputType? keyboardType,
    Widget? suffix,
  }) {
    return TextField(
      controller: controller,
      obscureText: obscure,
      keyboardType: keyboardType,
      style: const TextStyle(color: AppColors.textPrimary, fontSize: 14),
      decoration: InputDecoration(
        hintText: hint,
        prefixIcon: Icon(icon, color: AppColors.textMuted, size: 20),
        suffixIcon: suffix,
        contentPadding: const EdgeInsets.symmetric(
          horizontal: 16,
          vertical: 16,
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: BorderSide(color: Colors.white.withOpacity(0.1)),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(12),
          borderSide: const BorderSide(color: Color(0xFFFF6600)),
        ),
      ),
    );
  }
}