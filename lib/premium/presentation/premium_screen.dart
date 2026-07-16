import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import 'package:firebase_auth/firebase_auth.dart';
import '../../services/mpesa_service.dart';
import '../../services/email_service.dart';

class PremiumScreen extends StatefulWidget {
  const PremiumScreen({super.key});

  @override
  State<PremiumScreen> createState() => _PremiumScreenState();
}

class _PremiumScreenState extends State<PremiumScreen>
    with TickerProviderStateMixin {
  final MpesaService _mpesaService = MpesaService();
  final TextEditingController _phoneController = TextEditingController();

  String? _selectedPlanId;
  bool _isProcessing = false;
  String? _checkoutRequestId;
  bool _isLoading = true;
  bool _isPremium = false;
  String? _premiumPlan;
  DateTime? _premiumExpiry;

  late AnimationController _pulseController;
  late AnimationController _shimmerController;
  late Animation<double> _pulseAnimation;
  late Animation<double> _shimmerAnimation;

  // Brand colors
  static const Color _gold = Color(0xFFD4A843);
  static const Color _goldLight = Color(0xFFF0C96A);
  static const Color _goldDim = Color(0xFF8B6914);
  static const Color _bg = Color(0xFF080810);
  static const Color _surface = Color(0xFF0F0F1A);
  static const Color _surfaceHigh = Color(0xFF161628);
  static const Color _border = Color(0xFF1E1E35);
  static const Color _borderGold = Color(0xFF2A2210);
  static const Color _textPrimary = Color(0xFFF0EDE8);
  static const Color _textSecondary = Color(0xFF7A7890);
  static const Color _textMuted = Color(0xFF3D3C55);

  @override
  void initState() {
    super.initState();

    _pulseController = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);

    _shimmerController = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1800),
    )..repeat();

    _pulseAnimation = Tween<double>(begin: 0.85, end: 1.0).animate(
      CurvedAnimation(parent: _pulseController, curve: Curves.easeInOut),
    );

    _shimmerAnimation = Tween<double>(begin: -1.5, end: 2.5).animate(
      CurvedAnimation(parent: _shimmerController, curve: Curves.easeInOut),
    );

    _checkPremiumStatus();
  }

  @override
  void dispose() {
    _phoneController.dispose();
    _pulseController.dispose();
    _shimmerController.dispose();
    super.dispose();
  }

  Future<void> _checkPremiumStatus() async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      setState(() => _isLoading = false);
      return;
    }

    try {
      final userDocRef = FirebaseFirestore.instance.collection('users').doc(user.uid);
      final userDoc = await userDocRef.get();

      if (!userDoc.exists) {
        await userDocRef.set({
          'name': user.email?.split('@')[0] ?? 'User',
          'email': user.email ?? '',
          'xp': 0,
          'workouts': 0,
          'streak': 0,
          'isActive': true,
          'isPremium': false,
          'joinDate': Timestamp.now(),
          'caloriesConsumed': 0,
          'caloriesGoal': 2000,
          'waterGlasses': 0,
          'waterGoal': 8,
          'fitnessLevel': 1,
          'fitnessGoal': 'Muscle Gain',
        });
      }

      final updatedDoc = await userDocRef.get();
      bool isPremiumValue = updatedDoc.data()?['isPremium'] == true;
      String? planName = updatedDoc.data()?['premiumPlan'];
      DateTime? expiry;

      if (isPremiumValue) {
        final subs = await FirebaseFirestore.instance
            .collection('subscriptions')
            .where('userId', isEqualTo: user.uid)
            .where('status', isEqualTo: 'active')
            .limit(1)
            .get();

        if (subs.docs.isNotEmpty) {
          expiry = (subs.docs.first.data()['endDate'] as Timestamp).toDate();
          
          if (expiry.isBefore(DateTime.now())) {
            print('⚠️ Subscription expired on $expiry - downgrading user');
            await userDocRef.update({
              'isPremium': false,
              'premiumPlan': null,
            });
            await subs.docs.first.reference.update({
              'status': 'expired',
              'expiredAt': Timestamp.now(),
            });
            isPremiumValue = false;
            planName = null;
            expiry = null;
          }
        } else {
          print('⚠️ No active subscription found - fixing isPremium');
          await userDocRef.update({
            'isPremium': false,
            'premiumPlan': null,
          });
          isPremiumValue = false;
          planName = null;
        }
      }

      setState(() {
        _isPremium = isPremiumValue;
        _premiumPlan = planName;
        _premiumExpiry = expiry;
      });
    } catch (e) {
      debugPrint('Error checking premium: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _initiatePayment() async {
    if (_selectedPlanId == null) {
      _showSnackBar('Select a plan first', _gold);
      return;
    }
    if (_phoneController.text.isEmpty) {
      _showSnackBar('Enter your M-Pesa number', _gold);
      return;
    }

    final selectedPlan =
        _mpesaService.plans.firstWhere((p) => p['id'] == _selectedPlanId);
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnackBar('Please login first', Colors.redAccent);
      return;
    }

    setState(() => _isProcessing = true);
    HapticFeedback.mediumImpact();

    final result = await _mpesaService.initiatePayment(
      phoneNumber: _phoneController.text,
      amount: selectedPlan['priceMpesa'],
      planId: selectedPlan['id'],
      userId: user.uid,
    );

    if (result['success']) {
      _checkoutRequestId = result['checkoutRequestId'];
      _showSnackBar('Check your phone — enter M-Pesa PIN', _gold);
      await _waitForPaymentConfirmation(selectedPlan);
    } else {
      _showSnackBar(result['message'], Colors.redAccent);
      setState(() => _isProcessing = false);
    }
  }

  Future<void> _waitForPaymentConfirmation(
      Map<String, dynamic> selectedPlan) async {
    _showProcessingDialog();
    await Future.delayed(const Duration(seconds: 10));
    await _checkPremiumStatus();

    if (_isPremium) {
      if (mounted) Navigator.pop(context);
      setState(() => _isProcessing = false);
      _showSuccessDialog(selectedPlan['name']);
      return;
    }

    String? transactionId;
    String? receiptNumber;

    for (int i = 0; i < 12; i++) {
      await Future.delayed(const Duration(seconds: 5));
      try {
        final status =
            await _mpesaService.checkPaymentStatus(_checkoutRequestId!);
        final resultCode = status['ResultCode']?.toString();

        if (resultCode == '0') {
          if (status['CallbackMetadata'] != null) {
            final items = status['CallbackMetadata']['Item'];
            for (var item in items) {
              if (item['Name'] == 'MpesaReceiptNumber') {
                transactionId = item['Value'];
                receiptNumber = item['Value'];
                break;
              }
            }
          }
          if (mounted) Navigator.pop(context);
          await _activatePremium(selectedPlan,
              transactionId: transactionId, receiptNumber: receiptNumber);
          return;
        }
        if (resultCode == 'error') continue;
        if (resultCode != null &&
            resultCode != '1037' &&
            resultCode != '4999' &&
            resultCode != 'error') {
          if (mounted) Navigator.pop(context);
          setState(() => _isProcessing = false);
          _showSnackBar('Payment failed. Please try again.', Colors.redAccent);
          return;
        }
      } catch (e) {
        debugPrint('Status check error: $e');
      }
    }

    if (mounted) Navigator.pop(context);
    await Future.delayed(const Duration(seconds: 5));
    await _checkPremiumStatus();

    if (_isPremium) {
      setState(() => _isProcessing = false);
      _showSuccessDialog(selectedPlan['name']);
    } else {
      setState(() => _isProcessing = false);
      _showSnackBar('Payment received — activating premium shortly.', _gold);
      await Future.delayed(const Duration(seconds: 15));
      await _checkPremiumStatus();
      if (_isPremium && mounted) _showSuccessDialog(selectedPlan['name']);
    }
  }

  void _showProcessingDialog() {
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(32),
          decoration: BoxDecoration(
            color: _surfaceHigh,
            borderRadius: BorderRadius.circular(28),
            border: Border.all(color: _border),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              SizedBox(
                width: 52,
                height: 52,
                child: CircularProgressIndicator(
                  color: _gold,
                  strokeWidth: 2,
                  strokeCap: StrokeCap.round,
                ),
              ),
              const SizedBox(height: 24),
              Text('Processing payment',
                  style: TextStyle(
                      color: _textPrimary,
                      fontSize: 17,
                      fontWeight: FontWeight.w600)),
              const SizedBox(height: 8),
              Text('Enter your M-Pesa PIN to confirm',
                  style: TextStyle(color: _textSecondary, fontSize: 13),
                  textAlign: TextAlign.center),
            ],
          ),
        ),
      ),
    );
  }

  Future<void> _activatePremium(Map<String, dynamic> selectedPlan,
      {String? transactionId, String? receiptNumber}) async {
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) {
      _showSnackBar('User not found. Please login again.', Colors.redAccent);
      return;
    }

    Duration duration;
    if (selectedPlan['id'] == 'test_plan') {
      duration = const Duration(hours: 24);
    } else if (selectedPlan['duration'] == '30 days') {
      duration = const Duration(days: 30);
    } else {
      duration = const Duration(days: 365);
    }

    final endDate = DateTime.now().add(duration);
    final transactionDate = DateTime.now();
    final generatedReceiptNumber = receiptNumber ??
        'TF${transactionDate.year}${transactionDate.month}${transactionDate.day}${transactionDate.millisecondsSinceEpoch}';

    try {
      await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .update({
        'isPremium': true,
        'premiumSince': Timestamp.now(),
        'premiumPlan': selectedPlan['name'],
      });

      await FirebaseFirestore.instance.collection('subscriptions').add({
        'userId': user.uid,
        'planId': selectedPlan['id'],
        'planName': selectedPlan['name'],
        'amount': selectedPlan['price'],
        'startDate': Timestamp.now(),
        'endDate': Timestamp.fromDate(endDate),
        'status': 'active',
        'lastPaymentDate': Timestamp.now(),
        'transactionId': transactionId ?? 'MANUAL_$generatedReceiptNumber',
        'receiptNumber': generatedReceiptNumber,
      });

      final userDoc = await FirebaseFirestore.instance
          .collection('users')
          .doc(user.uid)
          .get();
      final userName =
          userDoc.data()?['name'] ?? user.email?.split('@')[0] ?? 'User';
      final phoneNumber = _phoneController.text;

      EmailService.sendPremiumReceiptEmail(
        userEmail: user.email!,
        userName: userName,
        planName: selectedPlan['name'],
        amount: selectedPlan['price'].toDouble(),
        transactionId: transactionId ?? 'MANUAL_$generatedReceiptNumber',
        transactionDate:
            '${transactionDate.day}/${transactionDate.month}/${transactionDate.year}',
        expiryDate: '${endDate.day}/${endDate.month}/${endDate.year}',
        phoneNumber: phoneNumber,
      );

      EmailService.sendPaymentReceiptEmail(
        userEmail: user.email!,
        userName: userName,
        planName: selectedPlan['name'],
        amount: selectedPlan['price'].toDouble(),
        transactionId: transactionId ?? 'MANUAL_$generatedReceiptNumber',
        transactionDate:
            '${transactionDate.day}/${transactionDate.month}/${transactionDate.year}',
        phoneNumber: phoneNumber,
        receiptNumber: generatedReceiptNumber,
      );

      setState(() {
        _isProcessing = false;
        _isPremium = true;
        _premiumPlan = selectedPlan['name'];
        _premiumExpiry = endDate;
      });

      HapticFeedback.heavyImpact();
      _showSuccessDialog(selectedPlan['name']);
    } catch (e) {
      debugPrint('Error activating premium: $e');
      setState(() => _isProcessing = false);
      _showSnackBar('Activation failed. Contact support.', _gold);
    }
  }

  void _showSnackBar(String message, Color color) {
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(message,
            style: const TextStyle(fontSize: 13, fontWeight: FontWeight.w500)),
        backgroundColor: color == _gold ? _surfaceHigh : color,
        behavior: SnackBarBehavior.floating,
        margin: const EdgeInsets.fromLTRB(16, 0, 16, 24),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(14),
          side: BorderSide(color: color.withOpacity(0.4)),
        ),
      ),
    );
  }

  void _showSuccessDialog(String planName) {
    showDialog(
      context: context,
      barrierDismissible: false,
      barrierColor: Colors.black87,
      builder: (context) => Dialog(
        backgroundColor: Colors.transparent,
        child: Container(
          padding: const EdgeInsets.all(28),
          decoration: BoxDecoration(
            color: _surfaceHigh,
            borderRadius: BorderRadius.circular(32),
            border: Border.all(color: _borderGold, width: 1.5),
          ),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Container(
                width: 72,
                height: 72,
                decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: _goldDim,
                  border: Border.all(color: _gold.withOpacity(0.5), width: 1),
                ),
                child: Icon(Icons.verified_rounded,
                    color: _gold, size: 36),
              )
                  .animate()
                  .scale(
                      begin: const Offset(0.4, 0.4),
                      duration: 500.ms,
                      curve: Curves.elasticOut)
                  .fadeIn(duration: 300.ms),
              const SizedBox(height: 20),
              Text('Welcome to Premium',
                      style: TextStyle(
                          color: _textPrimary,
                          fontSize: 20,
                          fontWeight: FontWeight.w700,
                          letterSpacing: -0.3))
                  .animate()
                  .fadeIn(delay: 200.ms)
                  .slideY(begin: 0.2, end: 0),
              const SizedBox(height: 6),
              Text('$planName · Active',
                      style:
                          TextStyle(color: _gold, fontSize: 13, letterSpacing: 0.4))
                  .animate()
                  .fadeIn(delay: 300.ms),
              const SizedBox(height: 6),
              Text('Receipt sent to your email',
                      style:
                          TextStyle(color: _textSecondary, fontSize: 12))
                  .animate()
                  .fadeIn(delay: 350.ms),
              const SizedBox(height: 24),
              Container(
                padding: const EdgeInsets.symmetric(vertical: 12),
                decoration: BoxDecoration(
                  color: _surface,
                  borderRadius: BorderRadius.circular(14),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceEvenly,
                  children: [
                    _successStat(Icons.bolt_rounded, 'Unlimited'),
                    Container(width: 1, height: 28, color: _border),
                    _successStat(Icons.stars_rounded, 'All features'),
                    Container(width: 1, height: 28, color: _border),
                    _successStat(Icons.offline_bolt_rounded, 'Offline'),
                  ],
                ),
              ).animate().fadeIn(delay: 400.ms),
              const SizedBox(height: 20),
              GestureDetector(
                onTap: () {
                  Navigator.pop(context);
                  Navigator.pop(context);
                },
                child: Container(
                  width: double.infinity,
                  padding: const EdgeInsets.symmetric(vertical: 15),
                  decoration: BoxDecoration(
                    color: _gold,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Text('Start Training',
                      textAlign: TextAlign.center,
                      style: TextStyle(
                          color: _bg,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 0.2)),
                ),
              ).animate().fadeIn(delay: 500.ms).slideY(begin: 0.2, end: 0),
            ],
          ),
        ),
      ),
    );
  }

  Widget _successStat(IconData icon, String label) {
    return Column(
      children: [
        Icon(icon, color: _gold, size: 18),
        const SizedBox(height: 4),
        Text(label,
            style:
                TextStyle(color: _textSecondary, fontSize: 11)),
      ],
    );
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return Scaffold(
        backgroundColor: _bg,
        body: Center(
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              SizedBox(
                width: 36,
                height: 36,
                child: CircularProgressIndicator(
                    color: _gold, strokeWidth: 1.5, strokeCap: StrokeCap.round),
              ),
              const SizedBox(height: 16),
              Text('Loading...',
                  style: TextStyle(color: _textMuted, fontSize: 13)),
            ],
          ),
        ),
      );
    }

    if (_isPremium) return _buildActiveSubscription();
    return _buildUpgradeScreen();
  }

  Widget _buildUpgradeScreen() {
    return Scaffold(
      backgroundColor: _bg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            backgroundColor: _bg,
            elevation: 0,
            pinned: true,
            leading: _backButton(),
            title: Text('Premium',
                style: TextStyle(
                    color: _textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
            centerTitle: true,
          ),
          SliverToBoxAdapter(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _buildHero(),
                const SizedBox(height: 28),
                Padding(
                  padding: const EdgeInsets.symmetric(horizontal: 20),
                  child: Column(
                    children: _mpesaService.plans
                        .asMap()
                        .entries
                        .map((e) => _buildPlanCard(e.value, e.key))
                        .toList(),
                  ),
                ),
                const SizedBox(height: 24),
                _buildPaymentSection(),
                const SizedBox(height: 16),
                _buildTrustRow(),
                const SizedBox(height: 48),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _backButton() {
    return Padding(
      padding: const EdgeInsets.all(8),
      child: GestureDetector(
        onTap: () => Navigator.pop(context),
        child: Container(
          decoration: BoxDecoration(
            color: _surface,
            shape: BoxShape.circle,
            border: Border.all(color: _border),
          ),
          child: Icon(Icons.arrow_back_ios_new_rounded,
              color: _textPrimary, size: 16),
        ),
      ),
    );
  }

  Widget _buildHero() {
    return Padding(
      padding: const EdgeInsets.fromLTRB(24, 8, 24, 0),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
            decoration: BoxDecoration(
              color: _goldDim,
              borderRadius: BorderRadius.circular(20),
              border: Border.all(color: _gold.withOpacity(0.25)),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(Icons.auto_awesome_rounded, color: _gold, size: 12),
                const SizedBox(width: 5),
                Text('UNLOCK EVERYTHING',
                    style: TextStyle(
                        color: _goldLight,
                        fontSize: 10,
                        fontWeight: FontWeight.w700,
                        letterSpacing: 1.2)),
              ],
            ),
          )
              .animate()
              .fadeIn(duration: 400.ms)
              .slideX(begin: -0.1, end: 0),
          const SizedBox(height: 14),
          RichText(
            text: TextSpan(
              style: const TextStyle(
                  fontSize: 34,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -1,
                  height: 1.1),
              children: [
                TextSpan(
                    text: 'Train without\n',
                    style: TextStyle(color: _textPrimary)),
                TextSpan(text: 'limits.', style: TextStyle(color: _gold)),
              ],
            ),
          )
              .animate()
              .fadeIn(delay: 100.ms, duration: 500.ms)
              .slideY(begin: 0.15, end: 0),
          const SizedBox(height: 10),
          Text('AI-powered plans, advanced analytics\nand everything in between.',
              style: TextStyle(
                  color: _textSecondary, fontSize: 14, height: 1.5))
              .animate()
              .fadeIn(delay: 200.ms, duration: 400.ms),
        ],
      ),
    );
  }

  Widget _buildPlanCard(Map<String, dynamic> plan, int index) {
    final isSelected = _selectedPlanId == plan['id'];
    final isTest = plan['test'] == true;
    final isPopular = plan['popular'] == true;

    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        setState(() => _selectedPlanId = plan['id']);
      },
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 250),
        curve: Curves.easeOutCubic,
        margin: const EdgeInsets.only(bottom: 12),
        decoration: BoxDecoration(
          color: isSelected ? _surfaceHigh : _surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(
            color: isSelected
                ? _gold.withOpacity(0.6)
                : isPopular
                    ? _border.withOpacity(0.8)
                    : _border,
            width: isSelected ? 1.5 : 1,
          ),
        ),
        child: Column(
          children: [
            if (isTest || isPopular)
              Container(
                width: double.infinity,
                padding: const EdgeInsets.symmetric(vertical: 7),
                decoration: BoxDecoration(
                  color: isTest
                      ? const Color(0xFF0D2B1A)
                      : _goldDim.withOpacity(0.8),
                  borderRadius:
                      const BorderRadius.vertical(top: Radius.circular(21)),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.center,
                  children: [
                    Icon(
                      isTest
                          ? Icons.science_rounded
                          : Icons.local_fire_department_rounded,
                      size: 12,
                      color: isTest
                          ? const Color(0xFF4ADE80)
                          : _goldLight,
                    ),
                    const SizedBox(width: 5),
                    Text(
                      isTest ? 'TEST MODE · 1 KSH' : 'MOST POPULAR',
                      style: TextStyle(
                          color: isTest
                              ? const Color(0xFF4ADE80)
                              : _goldLight,
                          fontSize: 10,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1.2),
                    ),
                  ],
                ),
              ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(plan['name'],
                                style: TextStyle(
                                    color: _textPrimary,
                                    fontSize: 18,
                                    fontWeight: FontWeight.w700)),
                            const SizedBox(height: 3),
                            Text(plan['duration'],
                                style: TextStyle(
                                    color: _textMuted, fontSize: 12)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text('KSh ${plan['price']}',
                              style: TextStyle(
                                  color: isSelected ? _gold : _textPrimary,
                                  fontSize: 26,
                                  fontWeight: FontWeight.w800,
                                  letterSpacing: -0.5)),
                          if (plan['save'] != null)
                            Container(
                              margin: const EdgeInsets.only(top: 4),
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 8, vertical: 3),
                              decoration: BoxDecoration(
                                color: _goldDim,
                                borderRadius: BorderRadius.circular(20),
                              ),
                              child: Text(plan['save'],
                                  style: TextStyle(
                                      color: _goldLight,
                                      fontSize: 10,
                                      fontWeight: FontWeight.w700)),
                            ),
                        ],
                      ),
                      if (isSelected) ...[
                        const SizedBox(width: 10),
                        Container(
                          width: 22,
                          height: 22,
                          decoration: BoxDecoration(
                            color: _gold,
                            shape: BoxShape.circle,
                          ),
                          child: Icon(Icons.check_rounded,
                              color: _bg, size: 13),
                        ),
                      ]
                    ],
                  ),
                  const SizedBox(height: 16),
                  Divider(color: _border, height: 1),
                  const SizedBox(height: 14),
                  ...(plan['features'] as List<String>).map((f) => Padding(
                        padding: const EdgeInsets.only(bottom: 9),
                        child: Row(
                          children: [
                            Icon(
                              isTest
                                  ? Icons.science_outlined
                                  : Icons.check_circle_outline_rounded,
                              color: isTest
                                  ? const Color(0xFF4ADE80)
                                  : _gold.withOpacity(0.7),
                              size: 14,
                            ),
                            const SizedBox(width: 10),
                            Text(f,
                                style: TextStyle(
                                    color: _textSecondary, fontSize: 13)),
                          ],
                        ),
                      )),
                ],
              ),
            ),
          ],
        ),
      )
          .animate()
          .fadeIn(delay: Duration(milliseconds: 100 + index * 80))
          .slideY(begin: 0.12, end: 0, curve: Curves.easeOutCubic),
    );
  }

  Widget _buildPaymentSection() {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Container(
        padding: const EdgeInsets.all(20),
        decoration: BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.circular(22),
          border: Border.all(color: _border),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  width: 38,
                  height: 38,
                  decoration: BoxDecoration(
                    color: _goldDim,
                    borderRadius: BorderRadius.circular(12),
                  ),
                  child:
                      Icon(Icons.phone_android_rounded, color: _gold, size: 18),
                ),
                const SizedBox(width: 12),
                Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('M-Pesa',
                        style: TextStyle(
                            color: _textPrimary,
                            fontSize: 16,
                            fontWeight: FontWeight.w700)),
                    Text('Instant · Secure',
                        style:
                            TextStyle(color: _textMuted, fontSize: 11)),
                  ],
                ),
              ],
            ),
            const SizedBox(height: 18),
            Text('Phone number',
                style: TextStyle(
                    color: _textSecondary,
                    fontSize: 12,
                    fontWeight: FontWeight.w600,
                    letterSpacing: 0.3)),
            const SizedBox(height: 8),
            Container(
              decoration: BoxDecoration(
                color: _surfaceHigh,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: _border),
              ),
              child: Row(
                children: [
                  Container(
                    padding: const EdgeInsets.symmetric(
                        horizontal: 14, vertical: 14),
                    decoration: BoxDecoration(
                      border: Border(
                          right: BorderSide(color: _border)),
                    ),
                    child: Text('+254',
                        style: TextStyle(
                            color: _textPrimary,
                            fontWeight: FontWeight.w600,
                            fontSize: 14)),
                  ),
                  Expanded(
                    child: TextField(
                      controller: _phoneController,
                      keyboardType: TextInputType.phone,
                      style: TextStyle(color: _textPrimary, fontSize: 14),
                      decoration: InputDecoration(
                        hintText: '712 345 678',
                        hintStyle: TextStyle(color: _textMuted),
                        border: InputBorder.none,
                        contentPadding: const EdgeInsets.symmetric(
                            horizontal: 14, vertical: 14),
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 8),
            Text('You\'ll receive an STK push to confirm',
                style: TextStyle(color: _textMuted, fontSize: 11)),
            const SizedBox(height: 20),
            _buildSubscribeButton(),
          ],
        ),
      )
          .animate()
          .fadeIn(delay: 400.ms)
          .slideY(begin: 0.1, end: 0),
    );
  }

  Widget _buildSubscribeButton() {
    final isReady = !_isProcessing && _selectedPlanId != null;
    return GestureDetector(
      onTap: isReady ? _initiatePayment : null,
      child: AnimatedContainer(
        duration: const Duration(milliseconds: 200),
        width: double.infinity,
        padding: const EdgeInsets.symmetric(vertical: 16),
        decoration: BoxDecoration(
          color: isReady ? _gold : _surface,
          borderRadius: BorderRadius.circular(16),
          border: Border.all(
            color: isReady ? Colors.transparent : _border,
          ),
        ),
        child: _isProcessing
            ? Center(
                child: SizedBox(
                  width: 20,
                  height: 20,
                  child: CircularProgressIndicator(
                      color: _bg, strokeWidth: 2, strokeCap: StrokeCap.round),
                ),
              )
            : Text(
                _selectedPlanId == null ? 'Select a plan above' : 'Subscribe Now',
                textAlign: TextAlign.center,
                style: TextStyle(
                    color: isReady ? _bg : _textMuted,
                    fontSize: 15,
                    fontWeight: FontWeight.w700,
                    letterSpacing: 0.1),
              ),
      ),
    );
  }

  // FIXED: Removed "Cancel anytime" from trust row
  Widget _buildTrustRow() {
    final items = [
      (Icons.lock_outline_rounded, 'Encrypted'),
      (Icons.flash_on_rounded, 'Instant access'),
      (Icons.verified_rounded, 'Premium Features'),
    ];
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 20),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceEvenly,
        children: items
            .map((item) => Row(
                  children: [
                    Icon(item.$1, color: _textMuted, size: 13),
                    const SizedBox(width: 5),
                    Text(item.$2,
                        style: TextStyle(color: _textMuted, fontSize: 11)),
                  ],
                ))
            .toList(),
      ).animate().fadeIn(delay: 500.ms),
    );
  }

  Widget _buildActiveSubscription() {
    int daysRemaining = 0;
    if (_premiumExpiry != null) {
      daysRemaining = _premiumExpiry!.difference(DateTime.now()).inDays;
      if (daysRemaining < 0) daysRemaining = 0;
    } else {
      daysRemaining = 30;
    }
    
    final planName = _premiumPlan ?? 'Premium';

    return Scaffold(
      backgroundColor: _bg,
      body: CustomScrollView(
        slivers: [
          SliverAppBar(
            backgroundColor: _bg,
            elevation: 0,
            pinned: true,
            leading: _backButton(),
            title: Text('Premium',
                style: TextStyle(
                    color: _textPrimary,
                    fontSize: 16,
                    fontWeight: FontWeight.w600)),
            centerTitle: true,
          ),
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                children: [
                  const SizedBox(height: 8),
                  _buildActiveBadge(planName, daysRemaining),
                  const SizedBox(height: 16),
                  _buildActiveFeatures(),
                  const SizedBox(height: 40),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildActiveBadge(String planName, int daysRemaining) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(24),
      decoration: BoxDecoration(
        color: _surfaceHigh,
        borderRadius: BorderRadius.circular(28),
        border: Border.all(color: _borderGold, width: 1.5),
      ),
      child: Column(
        children: [
          AnimatedBuilder(
            animation: _pulseAnimation,
            builder: (_, child) => Transform.scale(
              scale: _pulseAnimation.value,
              child: child,
            ),
            child: Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: _goldDim,
                border: Border.all(color: _gold.withOpacity(0.4)),
              ),
              child: Icon(Icons.verified_rounded, color: _gold, size: 36),
            ),
          ),
          const SizedBox(height: 16),
          Text('PREMIUM ACTIVE',
              style: TextStyle(
                  color: _gold,
                  fontSize: 11,
                  fontWeight: FontWeight.w700,
                  letterSpacing: 1.5)),
          const SizedBox(height: 6),
          Text(planName,
              style: TextStyle(
                  color: _textPrimary,
                  fontSize: 22,
                  fontWeight: FontWeight.w800,
                  letterSpacing: -0.4)),
          const SizedBox(height: 20),
          Container(
            padding: const EdgeInsets.symmetric(vertical: 14),
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(16),
            ),
            child: Row(
              mainAxisAlignment: MainAxisAlignment.spaceEvenly,
              children: [
                _statCell('$daysRemaining', 'days left'),
                Container(width: 1, height: 32, color: _border),
                _statCell('∞', 'workouts'),
                Container(width: 1, height: 32, color: _border),
                _statCell('All', 'features'),
              ],
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 500.ms)
        .slideY(begin: 0.08, end: 0, curve: Curves.easeOutCubic);
  }

  Widget _statCell(String value, String label) {
    return Column(
      children: [
        Text(value,
            style: TextStyle(
                color: _gold,
                fontSize: 22,
                fontWeight: FontWeight.w800)),
        const SizedBox(height: 2),
        Text(label,
            style: TextStyle(color: _textMuted, fontSize: 11)),
      ],
    );
  }

  Widget _buildActiveFeatures() {
    final features = [
      (Icons.all_inclusive_rounded, 'Unlimited workouts', 'No daily caps'),
      (Icons.psychology_rounded, 'AI-powered plans',
          'Personalized to your goals'),
      (Icons.analytics_outlined, 'Advanced analytics',
          'Deep performance insights'),
      (Icons.headset_mic_rounded, 'Priority support', 'Response within 2hrs'),
      (Icons.download_rounded, 'Offline access', 'Train without internet'),
      (Icons.workspace_premium_rounded, 'Exclusive content',
          'Challenges & programs'),
    ];

    return Container(
      padding: const EdgeInsets.all(20),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(24),
        border: Border.all(color: _border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('Your benefits',
              style: TextStyle(
                  color: _textPrimary,
                  fontSize: 16,
                  fontWeight: FontWeight.w700)),
          const SizedBox(height: 16),
          ...features.asMap().entries.map((e) {
            final i = e.key;
            final f = e.value;
            return Padding(
              padding: const EdgeInsets.only(bottom: 14),
              child: Row(
                children: [
                  Container(
                    width: 38,
                    height: 38,
                    decoration: BoxDecoration(
                      color: _goldDim.withOpacity(0.5),
                      borderRadius: BorderRadius.circular(11),
                    ),
                    child: Icon(f.$1, color: _gold, size: 17),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(f.$2,
                            style: TextStyle(
                                color: _textPrimary,
                                fontSize: 13,
                                fontWeight: FontWeight.w600)),
                        Text(f.$3,
                            style: TextStyle(
                                color: _textSecondary, fontSize: 12)),
                      ],
                    ),
                  ),
                ],
              )
                  .animate()
                  .fadeIn(delay: Duration(milliseconds: 200 + i * 60))
                  .slideX(begin: 0.08, end: 0, curve: Curves.easeOutCubic),
            );
          }),
        ],
      ),
    );
  }
}