import 'package:flutter/material.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:cloud_firestore/cloud_firestore.dart';
import '../../../features/auth/presentation/login_screen.dart';

class AdminDashboard extends StatefulWidget {
  const AdminDashboard({super.key});

  @override
  State<AdminDashboard> createState() => _AdminDashboardState();
}

class _AdminDashboardState extends State<AdminDashboard>
    with SingleTickerProviderStateMixin {
  bool _isLoading = true;
  final int _touchedPie = -1;
  String _searchQuery = '';
  late TabController _tabController;

  // ── Colors ─────────────────────────────────────────────────────────────
  static const _bg = Color(0xFFF0F4FF);
  static const _surface = Color(0xFFFFFFFF);
  static const _border = Color(0xFFE8EDF5);
  static const _dark = Color(0xFF1E293B);
  static const _mid = Color(0xFF64748B);
  static const _light = Color(0xFF94A3B8);
  static const _primary = Color(0xFF4F46E5);
  static const _blue = Color(0xFF3B82F6);
  static const _green = Color(0xFF10B981);
  static const _orange = Color(0xFFF97316);
  static const _purple = Color(0xFF8B5CF6);
  static const _yellow = Color(0xFFF59E0B);
  static const _red = Color(0xFFEF4444);
  static const _pink = Color(0xFFEC4899);

  // ── Real data ──────────────────────────────────────────────────────────
  List<Map<String, dynamic>> _allUsers = [];
  List<Map<String, dynamic>> _monthlyData = [];
  List<Map<String, dynamic>> _recentWorkouts = [];

  // ── Admin management ───────────────────────────────────────────────────
  List<Map<String, dynamic>> _allAdmins = [];
  bool _isSuperAdmin = false;
  String _currentAdminId = '';

  int _totalUsers = 0;
  int _activeUsers = 0;
  int _totalWorkouts = 0;
  double _avgStreak = 0;
  int _premiumUsers = 0;
  int _totalXP = 0;
  int _activeToday = 0;
  double _retention = 0;

  bool _parseBool(dynamic value) {
    if (value == null) return false;
    if (value is bool) return value;
    if (value is String) return value.toLowerCase() == 'true';
    if (value is int) return value == 1;
    return false;
  }

  @override
  void initState() {
    super.initState();
    _tabController = TabController(length: 3, vsync: this);
    _loadData();
  }

  @override
  void dispose() {
    _tabController.dispose();
    super.dispose();
  }

  Future<void> _loadData() async {
    setState(() => _isLoading = true);
    try {
      _currentAdminId = FirebaseAuth.instance.currentUser?.uid ?? '';

      final snap = await FirebaseFirestore.instance.collection('users').get();
      _allUsers = snap.docs.map((doc) {
        final d = doc.data();
        return {
          'id': doc.id,
          'name': d['name'] ?? 'Unknown',
          'email': d['email'] ?? '',
          'xp': (d['xp'] ?? 0).toInt(),
          'workouts': (d['workouts'] ?? 0).toInt(),
          'streak': (d['streak'] ?? 0).toInt(),
          'isActive': _parseBool(d['isActive'] ?? true),
          'isPremium': _parseBool(d['isPremium'] ?? false),
          'role': d['role'] ?? 'user',
          'goal': d['fitnessGoal'] ?? 'Not set',
          'joinDate': d['joinDate'] != null
              ? (d['joinDate'] as Timestamp).toDate()
              : DateTime.now(),
        };
      }).toList();

      _allAdmins = _allUsers
          .where((u) => u['role'] == 'admin' || u['role'] == 'super_admin')
          .toList();

      final currentUserDoc = _allUsers.firstWhere(
        (u) => u['id'] == _currentAdminId,
        orElse: () => {},
      );
      _isSuperAdmin = currentUserDoc['role'] == 'super_admin';

      final workoutsSnapshot =
          await FirebaseFirestore.instance.collection('workouts').get();
      _totalWorkouts = workoutsSnapshot.docs.length;

      _recentWorkouts = workoutsSnapshot.docs.take(5).map((doc) {
        final d = doc.data();
        return {
          'title': d['title'] ?? 'Unknown Workout',
          'userEmail': d['userEmail'] ?? 'Unknown User',
          'calories': d['calories'] ?? 0,
          'completedAt': d['completedAt'] != null
              ? (d['completedAt'] as Timestamp).toDate()
              : DateTime.now(),
        };
      }).toList();

      _totalUsers = _allUsers.length;
      _activeUsers = _allUsers.where((u) => u['isActive'] == true).length;
      _premiumUsers = _allUsers.where((u) => u['isPremium'] == true).length;
      _totalXP = _allUsers.fold(0, (s, u) => s + (u['xp'] as int));
      _avgStreak = _allUsers.isNotEmpty
          ? _allUsers.fold(0.0, (s, u) => s + (u['streak'] as int)) /
              _allUsers.length
          : 0;
      _activeToday = _allUsers.where((u) => (u['streak'] as int) > 0).length;
      final thirtyAgo = DateTime.now().subtract(const Duration(days: 30));
      final recent = _allUsers
          .where((u) => (u['joinDate'] as DateTime).isAfter(thirtyAgo))
          .length;
      _retention = _totalUsers > 0 ? (recent / _totalUsers) * 100 : 0;

      final Map<int, int> byMonth = {};
      for (final u in _allUsers) {
        final m = (u['joinDate'] as DateTime).month;
        byMonth[m] = (byMonth[m] ?? 0) + 1;
      }
      const names = [
        'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
        'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec'
      ];
      _monthlyData = List.generate(
        DateTime.now().month,
        (i) => {'month': names[i], 'users': (byMonth[i + 1] ?? 0).toDouble()},
      );
    } catch (e) {
      debugPrint('Load error: $e');
    } finally {
      setState(() => _isLoading = false);
    }
  }

  Future<void> _addUser(String name, String email, String goal) async {
    await FirebaseFirestore.instance.collection('users').add({
      'name': name,
      'email': email,
      'xp': 0,
      'workouts': 0,
      'streak': 0,
      'isActive': true,
      'isPremium': false,
      'role': 'user',
      'fitnessGoal': goal,
      'joinDate': Timestamp.now(),
    });
    _loadData();
  }

  Future<void> _updateUser(String id, Map<String, dynamic> data) async {
    await FirebaseFirestore.instance.collection('users').doc(id).update(data);
    _loadData();
  }

  Future<void> _deleteUser(String id) async {
    await FirebaseFirestore.instance.collection('users').doc(id).delete();
    _loadData();
  }

  Future<void> _createAdmin(
      String name, String email, String password, String role) async {
    try {
      final auth = FirebaseAuth.instance;
      final userCred = await auth.createUserWithEmailAndPassword(
        email: email,
        password: password,
      );

      await FirebaseFirestore.instance
          .collection('users')
          .doc(userCred.user!.uid)
          .set({
        'name': name,
        'email': email,
        'role': role,
        'isActive': true,
        'joinDate': Timestamp.now(),
      });

      _loadData();
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
              content: Text('Admin created successfully!'),
              backgroundColor: _green),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
              content: Text('Error: ${e.toString().substring(0, 100)}'),
              backgroundColor: _red),
        );
      }
    }
  }

  Future<void> _deleteAdmin(String id) async {
    final confirm = await _confirm('Delete Admin',
        'This will permanently delete this admin account. Are you sure?');
    if (confirm) {
      await FirebaseFirestore.instance.collection('users').doc(id).delete();
      _loadData();
    }
  }

  void _showCreateAdminSheet() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    final passCtrl = TextEditingController();
    String selectedRole = 'admin';

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSS) => Container(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          decoration: const BoxDecoration(
            color: _bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                        color: _border, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Create New Admin',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _dark)),
                const SizedBox(height: 4),
                const Text('Add a new administrator to the platform',
                    style: TextStyle(fontSize: 12, color: _mid)),
                const SizedBox(height: 20),
                _sheetField(
                    nameCtrl, 'Full Name', Icons.person_outline_rounded),
                const SizedBox(height: 12),
                _sheetField(emailCtrl, 'Email Address', Icons.email_outlined,
                    type: TextInputType.emailAddress),
                const SizedBox(height: 12),
                _sheetField(passCtrl, 'Password', Icons.lock_outline_rounded,
                    obscure: true),
                const SizedBox(height: 12),
                const Text('Admin Role',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _dark)),
                const SizedBox(height: 8),
                Row(
                  children: [
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setSS(() => selectedRole = 'admin'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: selectedRole == 'admin'
                                ? _purple
                                : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: selectedRole == 'admin'
                                    ? _purple
                                    : _border),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.admin_panel_settings,
                                  color: selectedRole == 'admin'
                                      ? Colors.white
                                      : _purple,
                                  size: 20),
                              const SizedBox(height: 4),
                              Text('Admin',
                                  style: TextStyle(
                                      color: selectedRole == 'admin'
                                          ? Colors.white
                                          : _purple,
                                      fontWeight: FontWeight.w600)),
                              Text('Standard privileges',
                                  style: TextStyle(
                                      color: selectedRole == 'admin'
                                          ? Colors.white70
                                          : _mid,
                                      fontSize: 10)),
                            ],
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: GestureDetector(
                        onTap: () => setSS(() => selectedRole = 'super_admin'),
                        child: Container(
                          padding: const EdgeInsets.symmetric(vertical: 12),
                          decoration: BoxDecoration(
                            color: selectedRole == 'super_admin'
                                ? _pink
                                : Colors.white,
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(
                                color: selectedRole == 'super_admin'
                                    ? _pink
                                    : _border),
                          ),
                          child: Column(
                            children: [
                              Icon(Icons.star_rounded,
                                  color: selectedRole == 'super_admin'
                                      ? Colors.white
                                      : _pink,
                                  size: 20),
                              const SizedBox(height: 4),
                              Text('Super Admin',
                                  style: TextStyle(
                                      color: selectedRole == 'super_admin'
                                          ? Colors.white
                                          : _pink,
                                      fontWeight: FontWeight.w600)),
                              Text('Full system access',
                                  style: TextStyle(
                                      color: selectedRole == 'super_admin'
                                          ? Colors.white70
                                          : _mid,
                                      fontSize: 10)),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          side: const BorderSide(color: _border),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child:
                            const Text('Cancel', style: TextStyle(color: _mid)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          if (nameCtrl.text.isEmpty ||
                              emailCtrl.text.isEmpty ||
                              passCtrl.text.isEmpty) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                  content: Text('Please fill all fields'),
                                  backgroundColor: _red),
                            );
                            return;
                          }
                          if (passCtrl.text.length < 6) {
                            ScaffoldMessenger.of(ctx).showSnackBar(
                              const SnackBar(
                                  content: Text(
                                      'Password must be at least 6 characters'),
                                  backgroundColor: _red),
                            );
                            return;
                          }
                          Navigator.pop(ctx);
                          await _createAdmin(nameCtrl.text, emailCtrl.text,
                              passCtrl.text, selectedRole);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primary,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          elevation: 0,
                        ),
                        child: const Text('Create Admin',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEditAdminSheet(Map<String, dynamic> admin) {
    final isSelf = admin['id'] == _currentAdminId;
    final nameCtrl = TextEditingController(text: admin['name'] as String);
    String? selectedRole = admin['role'] as String;

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSS) => Container(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          decoration: const BoxDecoration(
            color: _bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                        color: _border, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                Text(isSelf ? 'Edit Your Profile' : 'Edit Admin',
                    style: const TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _dark)),
                const SizedBox(height: 20),
                _sheetField(
                    nameCtrl, 'Full Name', Icons.person_outline_rounded),
                const SizedBox(height: 12),
                if (_isSuperAdmin && !isSelf) ...[
                  const Text('Admin Role',
                      style: TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: _dark)),
                  const SizedBox(height: 8),
                  Row(
                    children: [
                      Expanded(
                        child: GestureDetector(
                          onTap: () => setSS(() => selectedRole = 'admin'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: selectedRole == 'admin'
                                  ? _purple
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: selectedRole == 'admin'
                                      ? _purple
                                      : _border),
                            ),
                            child: Column(
                              children: [
                                Icon(Icons.admin_panel_settings,
                                    color: selectedRole == 'admin'
                                        ? Colors.white
                                        : _purple,
                                    size: 20),
                                const SizedBox(height: 4),
                                Text('Admin',
                                    style: TextStyle(
                                        color: selectedRole == 'admin'
                                            ? Colors.white
                                            : _purple)),
                              ],
                            ),
                          ),
                        ),
                      ),
                      const SizedBox(width: 12),
                      Expanded(
                        child: GestureDetector(
                          onTap: () =>
                              setSS(() => selectedRole = 'super_admin'),
                          child: Container(
                            padding: const EdgeInsets.symmetric(vertical: 12),
                            decoration: BoxDecoration(
                              color: selectedRole == 'super_admin'
                                  ? _pink
                                  : Colors.white,
                              borderRadius: BorderRadius.circular(10),
                              border: Border.all(
                                  color: selectedRole == 'super_admin'
                                      ? _pink
                                      : _border),
                            ),
                            child: Column(
                              children: [
                                Icon(Icons.star_rounded,
                                    color: selectedRole == 'super_admin'
                                        ? Colors.white
                                        : _pink,
                                    size: 20),
                                const SizedBox(height: 4),
                                Text('Super Admin',
                                    style: TextStyle(
                                        color: selectedRole == 'super_admin'
                                            ? Colors.white
                                            : _pink)),
                              ],
                            ),
                          ),
                        ),
                      ),
                    ],
                  ),
                  const SizedBox(height: 12),
                ],
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          side: const BorderSide(color: _border),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child:
                            const Text('Cancel', style: TextStyle(color: _mid)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          Navigator.pop(ctx);
                          final updates = {'name': nameCtrl.text};
                          if (_isSuperAdmin &&
                              !isSelf &&
                              selectedRole != null) {
                            updates['role'] = selectedRole!;
                          }
                          await _updateUser(admin['id'] as String, updates);
                          ScaffoldMessenger.of(context).showSnackBar(
                            const SnackBar(
                                content: Text('Profile updated!'),
                                backgroundColor: _green),
                          );
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primary,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          elevation: 0,
                        ),
                        child: const Text('Save Changes',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Future<void> _logout() async {
    final ok = await _confirm('Sign Out', 'Are you sure you want to sign out?');
    if (ok) {
      await FirebaseAuth.instance.signOut();
      if (mounted) {
        Navigator.of(context).pushAndRemoveUntil(
          MaterialPageRoute(builder: (_) => const LoginScreen()),
          (_) => false,
        );
      }
    }
  }

  Future<bool> _confirm(String title, String msg) async {
    return await showDialog<bool>(
          context: context,
          builder: (_) => AlertDialog(
            backgroundColor: Colors.white,
            shape:
                RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
            title: Text(title,
                style: const TextStyle(
                    fontWeight: FontWeight.w700, fontSize: 16, color: _dark)),
            content:
                Text(msg, style: const TextStyle(color: _mid, fontSize: 14)),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('Cancel', style: TextStyle(color: _mid)),
              ),
              ElevatedButton(
                style: ElevatedButton.styleFrom(
                    backgroundColor: _red,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(8))),
                onPressed: () => Navigator.pop(context, true),
                child: const Text('Confirm',
                    style: TextStyle(color: Colors.white)),
              ),
            ],
          ),
        ) ??
        false;
  }

  @override
  Widget build(BuildContext context) {
    if (_isLoading) {
      return const Scaffold(
        backgroundColor: _bg,
        body: Center(
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              CircularProgressIndicator(color: _primary),
              SizedBox(height: 16),
              Text('Loading dashboard...',
                  style: TextStyle(color: _mid, fontSize: 13)),
            ],
          ),
        ),
      );
    }

    final user = FirebaseAuth.instance.currentUser;

    return Scaffold(
      backgroundColor: _bg,
      floatingActionButton: _isSuperAdmin
          ? FloatingActionButton.extended(
              onPressed: _showCreateAdminSheet,
              backgroundColor: _primary,
              icon: const Icon(Icons.admin_panel_settings, color: Colors.white),
              label: const Text('New Admin',
                  style: TextStyle(color: Colors.white)),
            )
          : null,
      body: NestedScrollView(
        headerSliverBuilder: (_, __) => [
          SliverAppBar(
            expandedHeight: 0,
            floating: true,
            snap: true,
            backgroundColor: _surface,
            elevation: 0,
            automaticallyImplyLeading: false,
            flexibleSpace: Container(
              decoration: const BoxDecoration(
                border: Border(bottom: BorderSide(color: _border)),
              ),
            ),
            title: Row(
              children: [
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                    decoration: BoxDecoration(
                      gradient: const LinearGradient(
                          colors: [_primary, Color(0xFF7C3AED)]),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: const Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Icon(Icons.bolt_rounded, color: Colors.white, size: 14),
                        SizedBox(width: 4),
                        Text('TitanForge',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w800,
                                fontSize: 13)),
                      ],
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Flexible(
                  child: Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                    decoration: BoxDecoration(
                      color: _isSuperAdmin
                          ? _pink.withOpacity(0.1)
                          : _purple.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Text(
                      _isSuperAdmin ? 'SUPER ADMIN' : 'ADMIN',
                      style: TextStyle(
                        fontSize: 9,
                        fontWeight: FontWeight.w800,
                        color: _isSuperAdmin ? _pink : _purple,
                        letterSpacing: 1,
                      ),
                    ),
                  ),
                ),
              ],
            ),
            actions: [
              IconButton(
                icon: const Icon(Icons.refresh_rounded, color: _mid, size: 20),
                onPressed: _loadData,
              ),
              Stack(
                children: [
                  IconButton(
                    icon: const Icon(Icons.notifications_rounded,
                        color: _mid, size: 20),
                    onPressed: _showNotificationsPanel,
                  ),
                  if (_recentWorkouts.isNotEmpty)
                    Positioned(
                      right: 8,
                      top: 8,
                      child: Container(
                        width: 8,
                        height: 8,
                        decoration: const BoxDecoration(
                          color: _red,
                          shape: BoxShape.circle,
                        ),
                      ),
                    ),
                ],
              ),
              IconButton(
                icon: const Icon(Icons.logout_rounded, color: _red, size: 20),
                onPressed: _logout,
              ),
            ],
          ),
        ],
        body: RefreshIndicator(
          onRefresh: _loadData,
          color: _primary,
          child: SingleChildScrollView(
            physics: const AlwaysScrollableScrollPhysics(),
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _welcomeBanner(user),
                const SizedBox(height: 16),
                _statCards(),
                const SizedBox(height: 16),
                _keyMetrics(),
                const SizedBox(height: 16),
                _growthChart(),
                const SizedBox(height: 16),
                _recentWorkoutsSection(),
                const SizedBox(height: 16),
                _usersSection(),
                const SizedBox(height: 16),
                if (_isSuperAdmin) _adminsSection(),
                const SizedBox(height: 24),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _adminsSection() {
    if (_allAdmins.isEmpty) {
      return _card(
        child: const Padding(
          padding: EdgeInsets.all(24),
          child: Center(
            child: Column(
              children: [
                Icon(Icons.admin_panel_settings, size: 32, color: _mid),
                SizedBox(height: 8),
                Text('No admins yet', style: TextStyle(color: _mid)),
                Text('Tap + to create the first admin',
                    style: TextStyle(fontSize: 11, color: _light)),
              ],
            ),
          ),
        ),
      );
    }

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.admin_panel_settings, size: 16, color: _pink),
              SizedBox(width: 8),
              Text('Admin Management',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: _dark)),
              Spacer(),
              Text('Super Admin Only',
                  style: TextStyle(fontSize: 10, color: _pink)),
            ],
          ),
          const SizedBox(height: 12),
          ..._allAdmins.map((admin) => _adminTile(admin)),
        ],
      ),
    ).animate().fadeIn(delay: 350.ms);
  }

  Widget _adminTile(Map<String, dynamic> admin) {
    final isSuper = admin['role'] == 'super_admin';
    final isSelf = admin['id'] == _currentAdminId;
    final name = admin['name'] as String;
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Container(
          width: 44,
          height: 44,
          decoration: BoxDecoration(
            gradient: LinearGradient(
                colors: isSuper
                    ? [_pink, _pink.withOpacity(0.6)]
                    : [_purple, _purple.withOpacity(0.6)]),
            borderRadius: BorderRadius.circular(12),
          ),
          child: Center(
            child: Text(initial,
                style: const TextStyle(
                    color: Colors.white,
                    fontWeight: FontWeight.w800,
                    fontSize: 18)),
          ),
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(name,
                  style: const TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: _dark),
                  overflow: TextOverflow.ellipsis),
            ),
            const SizedBox(width: 4),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color:
                      isSuper ? _pink.withOpacity(0.1) : _purple.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isSuper ? 'SUPER ADMIN' : 'ADMIN',
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: isSuper ? _pink : _purple),
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Text(admin['email'] as String,
              style: const TextStyle(fontSize: 11, color: _mid)),
        ),
        trailing: isSelf
            ? GestureDetector(
                onTap: () => _showEditAdminSheet(admin),
                child: Container(
                  width: 34,
                  height: 34,
                  decoration: BoxDecoration(
                    color: _blue.withOpacity(0.1),
                    borderRadius: BorderRadius.circular(8),
                  ),
                  child: const Icon(Icons.edit_rounded, size: 16, color: _blue),
                ),
              )
            : Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (_isSuperAdmin)
                    GestureDetector(
                      onTap: () => _showEditAdminSheet(admin),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: _blue.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.edit_rounded,
                            size: 16, color: _blue),
                      ),
                    ),
                  if (_isSuperAdmin && !isSuper && !isSelf)
                    const SizedBox(width: 8),
                  if (_isSuperAdmin && !isSuper && !isSelf)
                    GestureDetector(
                      onTap: () => _deleteAdmin(admin['id'] as String),
                      child: Container(
                        width: 34,
                        height: 34,
                        decoration: BoxDecoration(
                          color: _red.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(8),
                        ),
                        child: const Icon(Icons.delete_rounded,
                            size: 16, color: _red),
                      ),
                    ),
                ],
              ),
      ),
    );
  }

  Widget _welcomeBanner(User? user) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        gradient: const LinearGradient(
          colors: [Color(0xFF4F46E5), Color(0xFF7C3AED)],
          begin: Alignment.topLeft,
          end: Alignment.bottomRight,
        ),
        borderRadius: BorderRadius.circular(16),
        boxShadow: [
          BoxShadow(
              color: _primary.withOpacity(0.3),
              blurRadius: 20,
              offset: const Offset(0, 8)),
        ],
      ),
      child: Stack(
        children: [
          Positioned(
            top: -20,
            right: -20,
            child: Container(
              width: 100,
              height: 100,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.07)),
            ),
          ),
          Positioned(
            bottom: -30,
            left: 60,
            child: Container(
              width: 70,
              height: 70,
              decoration: BoxDecoration(
                  shape: BoxShape.circle,
                  color: Colors.white.withOpacity(0.05)),
            ),
          ),
          Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Flexible(
                          child: Text(
                            'Welcome, ${user?.email?.split('@')[0] ?? 'Admin'} 👋',
                            style: const TextStyle(
                              color: Colors.white,
                              fontSize: 16,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 4),
                    Text(
                      '$_totalUsers members · $_activeToday active today',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.75), fontSize: 12),
                    ),
                    const SizedBox(height: 12),
                    Wrap(
                      spacing: 6,
                      runSpacing: 6,
                      children: [
                        _badge('⚡ Nova Online'),
                        _badge('🔥 $_totalUsers Users'),
                        _badge('📈 Growing'),
                      ],
                    ),
                  ],
                ),
              ),
              const SizedBox(width: 12),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                decoration: BoxDecoration(
                  color: Colors.white.withOpacity(0.15),
                  borderRadius: BorderRadius.circular(12),
                  border: Border.all(color: Colors.white.withOpacity(0.2)),
                ),
                child: Column(
                  children: [
                    Text(
                      '${_retention.toStringAsFixed(0)}%',
                      style: const TextStyle(
                          color: Colors.white,
                          fontSize: 22,
                          fontWeight: FontWeight.w900),
                    ),
                    Text(
                      'Retention',
                      style: TextStyle(
                          color: Colors.white.withOpacity(0.7), fontSize: 10),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: 50.ms).slideY(begin: 0.05, end: 0);
  }

  Widget _badge(String text) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.15),
        borderRadius: BorderRadius.circular(20),
      ),
      child: Text(text,
          style: const TextStyle(
              color: Colors.white, fontSize: 10, fontWeight: FontWeight.w600)),
    );
  }

  Widget _statCards() {
    final cards = [
      {
        'title': 'Members',
        'value': '$_totalUsers',
        'sub': '$_activeUsers active',
        'icon': Icons.people_rounded,
        'color': _blue,
        'trend': '+12%',
      },
      {
        'title': 'Workouts',
        'value': '$_totalWorkouts',
        'sub': 'All time',
        'icon': Icons.fitness_center_rounded,
        'color': _green,
        'trend': '+8%',
      },
      {
        'title': 'Avg Streak',
        'value': '${_avgStreak.toStringAsFixed(1)}d',
        'sub': 'Per user',
        'icon': Icons.local_fire_department_rounded,
        'color': _orange,
        'trend': '+5%',
      },
      {
        'title': 'Premium',
        'value': '$_premiumUsers',
        'sub': _totalUsers > 0
            ? '${((_premiumUsers / _totalUsers) * 100).toStringAsFixed(0)}% conv'
            : '0%',
        'icon': Icons.stars_rounded,
        'color': _purple,
        'trend': '+15%',
      },
    ];

    return GridView.builder(
      shrinkWrap: true,
      physics: const NeverScrollableScrollPhysics(),
      gridDelegate: const SliverGridDelegateWithFixedCrossAxisCount(
        crossAxisCount: 2,
        crossAxisSpacing: 10,
        mainAxisSpacing: 10,
        childAspectRatio: 1.5,
      ),
      itemCount: cards.length,
      itemBuilder: (_, i) {
        final c = cards[i];
        final color = c['color'] as Color;
        return Container(
          padding: const EdgeInsets.all(14),
          decoration: BoxDecoration(
            color: _surface,
            borderRadius: BorderRadius.circular(14),
            border: Border.all(color: _border),
            boxShadow: [
              BoxShadow(
                  color: Colors.black.withOpacity(0.04),
                  blurRadius: 8,
                  offset: const Offset(0, 2)),
            ],
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Row(
                children: [
                  Container(
                    padding: const EdgeInsets.all(7),
                    decoration: BoxDecoration(
                      color: color.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(8),
                    ),
                    child: Icon(c['icon'] as IconData, size: 14, color: color),
                  ),
                  const Spacer(),
                  Container(
                    padding:
                        const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
                    decoration: BoxDecoration(
                      color: _green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(20),
                    ),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        const Icon(Icons.arrow_upward_rounded,
                            size: 9, color: _green),
                        const SizedBox(width: 2),
                        Text(c['trend'] as String,
                            style: const TextStyle(
                                fontSize: 9,
                                color: _green,
                                fontWeight: FontWeight.w700)),
                      ],
                    ),
                  ),
                ],
              ),
              const Spacer(),
              Text(c['value'] as String,
                  style: TextStyle(
                      fontSize: 22, fontWeight: FontWeight.w900, color: color)),
              const SizedBox(height: 2),
              Text(c['title'] as String,
                  style: const TextStyle(
                      fontSize: 11, fontWeight: FontWeight.w600, color: _dark)),
              Text(c['sub'] as String,
                  style: const TextStyle(fontSize: 10, color: _light)),
            ],
          ),
        ).animate().fadeIn(delay: (i * 60 + 100).ms);
      },
    );
  }

  Widget _keyMetrics() {
    final items = [
      {
        'label': 'Active Today',
        'value': '$_activeToday',
        'color': _blue,
        'icon': Icons.people_alt_rounded
      },
      {
        'label': 'Avg Workouts',
        'value': _totalUsers > 0
            ? (_totalWorkouts / _totalUsers).toStringAsFixed(1)
            : '0',
        'color': _green,
        'icon': Icons.trending_up_rounded
      },
      {
        'label': 'Total XP',
        'value': '${(_totalXP / 1000).toStringAsFixed(0)}K',
        'color': _orange,
        'icon': Icons.bolt_rounded
      },
      {
        'label': 'Retention',
        'value': '${_retention.toStringAsFixed(0)}%',
        'color': _purple,
        'icon': Icons.refresh_rounded
      },
    ];

    return Row(
      children: items.asMap().entries.map((e) {
        final i = e.key;
        final item = e.value;
        final color = item['color'] as Color;
        return Expanded(
          child: Padding(
            padding: EdgeInsets.only(left: i == 0 ? 0 : 8),
            child: Container(
              padding: const EdgeInsets.all(10),
              decoration: BoxDecoration(
                color: color.withOpacity(0.07),
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: color.withOpacity(0.15)),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(item['icon'] as IconData, size: 14, color: color),
                  const SizedBox(height: 6),
                  Text(item['value'] as String,
                      style: TextStyle(
                          fontSize: 16,
                          fontWeight: FontWeight.w900,
                          color: color)),
                  const SizedBox(height: 1),
                  Text(item['label'] as String,
                      style: const TextStyle(fontSize: 9, color: _mid),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis),
                ],
              ),
            ).animate().fadeIn(delay: (i * 60 + 200).ms),
          ),
        );
      }).toList(),
    );
  }

  Widget _growthChart() {
    if (_monthlyData.isEmpty) {
      return _card(
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Text('No data yet', style: TextStyle(color: _mid)),
          ),
        ),
      );
    }

    final spots = _monthlyData
        .asMap()
        .entries
        .map((e) => FlSpot(e.key.toDouble(), (e.value['users'] as double)))
        .toList();
    final maxY = _monthlyData
            .map((e) => (e['users'] as double))
            .reduce((a, b) => a > b ? a : b) +
        2;

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text('Member Growth',
                        style: TextStyle(
                            fontSize: 14,
                            fontWeight: FontWeight.w700,
                            color: _dark)),
                    SizedBox(height: 2),
                    Text('Monthly user acquisition',
                        style: TextStyle(fontSize: 11, color: _mid)),
                  ],
                ),
              ),
              Container(
                padding:
                    const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
                decoration: BoxDecoration(
                  color: _green.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                  border: Border.all(color: _green.withOpacity(0.2)),
                ),
                child: const Row(
                  children: [
                    Icon(Icons.arrow_upward_rounded, size: 11, color: _green),
                    SizedBox(width: 3),
                    Text('+12.5%',
                        style: TextStyle(
                            fontSize: 10,
                            color: _green,
                            fontWeight: FontWeight.w700)),
                  ],
                ),
              ),
            ],
          ),
          const SizedBox(height: 4),
          Row(
            children: [
              Text(
                '$_totalUsers',
                style: const TextStyle(
                    fontSize: 28, fontWeight: FontWeight.w900, color: _blue),
              ),
              const SizedBox(width: 8),
              const Text('total members',
                  style: TextStyle(fontSize: 12, color: _light)),
            ],
          ),
          const SizedBox(height: 16),
          SizedBox(
            height: 180,
            child: LineChart(
              LineChartData(
                lineBarsData: [
                  LineChartBarData(
                    spots: spots,
                    isCurved: true,
                    curveSmoothness: 0.4,
                    color: _blue,
                    barWidth: 2.5,
                    belowBarData: BarAreaData(
                      show: true,
                      gradient: LinearGradient(
                        begin: Alignment.topCenter,
                        end: Alignment.bottomCenter,
                        colors: [
                          _blue.withOpacity(0.15),
                          _blue.withOpacity(0.01),
                        ],
                      ),
                    ),
                    dotData: FlDotData(
                      show: true,
                      getDotPainter: (s, p, b, i) => FlDotCirclePainter(
                        radius: i == spots.length - 1 ? 5 : 3,
                        color: _blue,
                        strokeWidth: 2,
                        strokeColor: _surface,
                      ),
                    ),
                  ),
                ],
                gridData: FlGridData(
                  show: true,
                  drawVerticalLine: false,
                  getDrawingHorizontalLine: (_) => const FlLine(
                    color: _border,
                    strokeWidth: 0.8,
                    dashArray: [4, 4],
                  ),
                ),
                borderData: FlBorderData(show: false),
                titlesData: FlTitlesData(
                  leftTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      reservedSize: 28,
                      getTitlesWidget: (v, _) => Text(
                        v.toInt().toString(),
                        style: const TextStyle(fontSize: 9, color: _light),
                      ),
                    ),
                  ),
                  bottomTitles: AxisTitles(
                    sideTitles: SideTitles(
                      showTitles: true,
                      interval: 1,
                      getTitlesWidget: (v, _) {
                        final i = v.toInt();
                        if (i < 0 || i >= _monthlyData.length) {
                          return const SizedBox();
                        }
                        return Padding(
                          padding: const EdgeInsets.only(top: 5),
                          child: Text(
                            _monthlyData[i]['month'] as String,
                            style: const TextStyle(fontSize: 9, color: _mid),
                          ),
                        );
                      },
                    ),
                  ),
                  rightTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                  topTitles: const AxisTitles(
                      sideTitles: SideTitles(showTitles: false)),
                ),
                minX: 0,
                maxX: (_monthlyData.length - 1).toDouble(),
                minY: 0,
                maxY: maxY,
                lineTouchData: LineTouchData(
                  touchTooltipData: LineTouchTooltipData(
                    getTooltipColor: (_) => _dark,
                    tooltipRoundedRadius: 8,
                    getTooltipItems: (spots) => spots
                        .map((s) => LineTooltipItem(
                              '${s.y.toInt()} users\n',
                              const TextStyle(
                                  color: _blue,
                                  fontWeight: FontWeight.w800,
                                  fontSize: 12),
                              children: [
                                TextSpan(
                                  text: _monthlyData[s.x.toInt()]['month']
                                      as String,
                                  style: TextStyle(
                                      color: Colors.white.withOpacity(0.6),
                                      fontSize: 10,
                                      fontWeight: FontWeight.w400),
                                ),
                              ],
                            ))
                        .toList(),
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          const Divider(height: 1, color: _border),
          const SizedBox(height: 10),
          Row(
            children: [
              _miniStat('Total', '$_totalUsers', _blue),
              Container(width: 1, height: 28, color: _border),
              _miniStat('Active', '$_activeUsers', _green),
              Container(width: 1, height: 28, color: _border),
              _miniStat('Premium', '$_premiumUsers', _purple),
              Container(width: 1, height: 28, color: _border),
              _miniStat(
                  'Retention', '${_retention.toStringAsFixed(0)}%', _orange),
            ],
          ),
        ],
      ),
    ).animate().fadeIn(delay: 250.ms).slideY(begin: 0.05, end: 0);
  }

  Widget _miniStat(String label, String value, Color color) {
    return Expanded(
      child: Column(
        children: [
          Text(value,
              style: TextStyle(
                  fontSize: 13, fontWeight: FontWeight.w800, color: color)),
          Text(label, style: const TextStyle(fontSize: 9, color: _light)),
        ],
      ),
    );
  }

  Widget _recentWorkoutsSection() {
    if (_recentWorkouts.isEmpty) {
      return _card(
        child: const Center(
          child: Padding(
            padding: EdgeInsets.all(24),
            child: Column(
              children: [
                Icon(Icons.fitness_center, size: 32, color: _mid),
                SizedBox(height: 8),
                Text('No workouts yet', style: TextStyle(color: _mid)),
                SizedBox(height: 4),
                Text('Workouts will appear here when users complete them',
                    style: TextStyle(fontSize: 11, color: _light)),
              ],
            ),
          ),
        ),
      );
    }

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Row(
            children: [
              Icon(Icons.fitness_center, size: 16, color: _green),
              SizedBox(width: 8),
              Text('Recent Workouts',
                  style: TextStyle(
                      fontSize: 14, fontWeight: FontWeight.w700, color: _dark)),
              Spacer(),
              Text('Live feed', style: TextStyle(fontSize: 10, color: _green)),
            ],
          ),
          const SizedBox(height: 12),
          ..._recentWorkouts.map((workout) {
            final timeAgo = _timeAgo(workout['completedAt'] as DateTime);
            return Container(
              margin: const EdgeInsets.only(bottom: 10),
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(12),
                border: Border.all(color: _border),
              ),
              child: Row(
                children: [
                  Container(
                    width: 40,
                    height: 40,
                    decoration: BoxDecoration(
                      color: _green.withOpacity(0.1),
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child:
                        const Icon(Icons.check_circle, color: _green, size: 20),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(workout['title'],
                            style: const TextStyle(
                                fontWeight: FontWeight.w700,
                                fontSize: 13,
                                color: _dark)),
                        Text(workout['userEmail'],
                            style: const TextStyle(fontSize: 11, color: _mid)),
                      ],
                    ),
                  ),
                  Column(
                    crossAxisAlignment: CrossAxisAlignment.end,
                    children: [
                      Container(
                        padding: const EdgeInsets.symmetric(
                            horizontal: 8, vertical: 3),
                        decoration: BoxDecoration(
                          color: _orange.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(20),
                        ),
                        child: Text('+${workout['calories']} cal',
                            style: const TextStyle(
                                fontSize: 10,
                                fontWeight: FontWeight.w600,
                                color: _orange)),
                      ),
                      const SizedBox(height: 4),
                      Text(timeAgo,
                          style: const TextStyle(fontSize: 9, color: _light)),
                    ],
                  ),
                ],
              ),
            );
          }),
        ],
      ),
    );
  }

  String _timeAgo(DateTime dateTime) {
    final diff = DateTime.now().difference(dateTime);
    if (diff.inDays > 0) return '${diff.inDays}d ago';
    if (diff.inHours > 0) return '${diff.inHours}h ago';
    if (diff.inMinutes > 0) return '${diff.inMinutes}m ago';
    return 'Just now';
  }

  Widget _usersSection() {
    final filtered = _allUsers
        .where((u) =>
            _searchQuery.isEmpty ||
            (u['name'] as String)
                .toLowerCase()
                .contains(_searchQuery.toLowerCase()) ||
            (u['email'] as String)
                .toLowerCase()
                .contains(_searchQuery.toLowerCase()))
        .toList()
      ..sort((a, b) => (b['xp'] as int).compareTo(a['xp'] as int));

    return _card(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Text('Members',
              style: TextStyle(
                  fontSize: 14, fontWeight: FontWeight.w700, color: _dark)),
          const SizedBox(height: 8),
          Container(
            decoration: BoxDecoration(
              color: _surface,
              borderRadius: BorderRadius.circular(12),
              border: Border.all(color: _border),
              boxShadow: [
                BoxShadow(
                  color: Colors.black.withOpacity(0.02),
                  blurRadius: 4,
                ),
              ],
            ),
            child: TextField(
              onChanged: (v) => setState(() => _searchQuery = v),
              style: const TextStyle(fontSize: 14, color: _dark),
              decoration: const InputDecoration(
                hintText: 'Search by name or email...',
                hintStyle: TextStyle(color: _mid, fontSize: 13),
                prefixIcon: Icon(Icons.search_rounded, color: _mid, size: 18),
                border: InputBorder.none,
                contentPadding:
                    EdgeInsets.symmetric(horizontal: 16, vertical: 14),
                filled: true,
                fillColor: _surface,
              ),
            ),
          ),
          const SizedBox(height: 16),
          if (filtered.isEmpty)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 24),
              child: Center(
                child: Text('No users found', style: TextStyle(color: _mid)),
              ),
            )
          else
            ...filtered.asMap().entries.map((e) {
              final i = e.key;
              final user = e.value;
              return _userTile(user, i);
            }),
        ],
      ),
    ).animate().fadeIn(delay: 300.ms).slideY(begin: 0.05, end: 0);
  }

  Widget _userTile(Map<String, dynamic> user, int index) {
    final isPremium = user['isPremium'] as bool;
    final isActive = user['isActive'] as bool;
    final name = user['name'] as String;
    final initial = name.isNotEmpty ? name[0].toUpperCase() : '?';
    final avatarColors = [_blue, _green, _purple, _orange, _red];
    final avatarColor = avatarColors[index % avatarColors.length];

    return Container(
      margin: const EdgeInsets.only(bottom: 8),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.02),
            blurRadius: 2,
          ),
        ],
      ),
      child: ListTile(
        contentPadding: const EdgeInsets.symmetric(horizontal: 12, vertical: 4),
        leading: Stack(
          children: [
            Container(
              width: 44,
              height: 44,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                    colors: [avatarColor, avatarColor.withOpacity(0.6)]),
                borderRadius: BorderRadius.circular(12),
              ),
              child: Center(
                child: Text(initial,
                    style: const TextStyle(
                        color: Colors.white,
                        fontWeight: FontWeight.w800,
                        fontSize: 18)),
              ),
            ),
            if (isPremium)
              Positioned(
                bottom: 0,
                right: 0,
                child: Container(
                  width: 16,
                  height: 16,
                  decoration: BoxDecoration(
                    color: _yellow,
                    shape: BoxShape.circle,
                    border: Border.all(color: _surface, width: 2),
                  ),
                  child: const Icon(Icons.star_rounded,
                      size: 10, color: Colors.white),
                ),
              ),
          ],
        ),
        title: Row(
          children: [
            Flexible(
              child: Text(
                user['name'] as String,
                style: const TextStyle(
                    fontSize: 14, fontWeight: FontWeight.w700, color: _dark),
                overflow: TextOverflow.ellipsis,
              ),
            ),
            const SizedBox(width: 8),
            Flexible(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
                decoration: BoxDecoration(
                  color: isActive
                      ? _green.withOpacity(0.1)
                      : _red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(20),
                ),
                child: Text(
                  isActive ? 'Active' : 'Inactive',
                  style: TextStyle(
                      fontSize: 9,
                      fontWeight: FontWeight.w700,
                      color: isActive ? _green : _red),
                ),
              ),
            ),
          ],
        ),
        subtitle: Padding(
          padding: const EdgeInsets.only(top: 4),
          child: Row(
            children: [
              Expanded(
                child: Text(
                  user['email'] as String,
                  style: const TextStyle(fontSize: 11, color: _mid),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
              const SizedBox(width: 8),
              const Icon(Icons.bolt_rounded, size: 12, color: _yellow),
              const SizedBox(width: 2),
              Text(' ${user['xp']}',
                  style: const TextStyle(
                      fontSize: 11,
                      color: _orange,
                      fontWeight: FontWeight.w600)),
              const SizedBox(width: 8),
              const Icon(Icons.fitness_center_rounded, size: 10, color: _mid),
              const SizedBox(width: 2),
              Text(' ${user['workouts']}',
                  style: const TextStyle(fontSize: 11, color: _mid)),
            ],
          ),
        ),
        trailing: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            GestureDetector(
              onTap: () => _showEditUserSheet(user),
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _blue.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.edit_rounded, size: 16, color: _blue),
              ),
            ),
            const SizedBox(width: 8),
            GestureDetector(
              onTap: () async {
                final ok = await _confirm('Delete User',
                    'Delete ${user['name']}? This cannot be undone.');
                if (ok) await _deleteUser(user['id'] as String);
              },
              child: Container(
                width: 34,
                height: 34,
                decoration: BoxDecoration(
                  color: _red.withOpacity(0.1),
                  borderRadius: BorderRadius.circular(8),
                ),
                child: const Icon(Icons.delete_rounded, size: 16, color: _red),
              ),
            ),
          ],
        ),
      ),
    );
  }

  void _showNotificationsPanel() {
    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
      ),
      builder: (context) => Container(
        decoration: const BoxDecoration(
          color: _surface,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                margin: const EdgeInsets.only(top: 12),
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: _border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Padding(
              padding: const EdgeInsets.all(20),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Container(
                        padding: const EdgeInsets.all(8),
                        decoration: BoxDecoration(
                          color: _primary.withOpacity(0.1),
                          borderRadius: BorderRadius.circular(12),
                        ),
                        child: const Icon(Icons.notifications_rounded,
                            color: _primary, size: 20),
                      ),
                      const SizedBox(width: 12),
                      const Text('Notifications',
                          style: TextStyle(
                              fontSize: 20,
                              fontWeight: FontWeight.w700,
                              color: _dark)),
                      const Spacer(),
                      TextButton(
                        onPressed: () => Navigator.pop(context),
                        child:
                            const Text('Close', style: TextStyle(color: _mid)),
                      ),
                    ],
                  ),
                  const SizedBox(height: 20),
                  _buildNotificationItem(
                    '🎉 Total Workouts',
                    '$_totalWorkouts workouts completed across all users!',
                    DateTime.now(),
                    _green,
                  ),
                  _buildNotificationItem(
                    '👥 New Members',
                    '$_totalUsers total members on TitanForge',
                    DateTime.now().subtract(const Duration(hours: 1)),
                    _blue,
                  ),
                  _buildNotificationItem(
                    '⭐ Premium Growth',
                    '$_premiumUsers premium members (${_totalUsers > 0 ? ((_premiumUsers / _totalUsers) * 100).toStringAsFixed(0) : 0}% conversion)',
                    DateTime.now().subtract(const Duration(hours: 3)),
                    _purple,
                  ),
                  _buildNotificationItem(
                    '🔥 Streak Record',
                    'Average streak: ${_avgStreak.toStringAsFixed(1)} days',
                    DateTime.now().subtract(const Duration(days: 1)),
                    _orange,
                  ),
                  const SizedBox(height: 20),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _buildNotificationItem(
      String title, String subtitle, DateTime time, Color color) {
    final timeAgo = _timeAgo(time);
    return Container(
      margin: const EdgeInsets.only(bottom: 12),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(14),
        border: Border.all(color: _border),
      ),
      child: Row(
        children: [
          Container(
            width: 44,
            height: 44,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Icon(Icons.notifications_active_rounded,
                color: color, size: 22),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontWeight: FontWeight.w700,
                        fontSize: 14,
                        color: _dark)),
                const SizedBox(height: 4),
                Text(subtitle,
                    style: const TextStyle(fontSize: 12, color: _mid)),
              ],
            ),
          ),
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
            decoration: BoxDecoration(
              color: _light.withOpacity(0.1),
              borderRadius: BorderRadius.circular(12),
            ),
            child: Text(timeAgo,
                style: const TextStyle(fontSize: 10, color: _light)),
          ),
        ],
      ),
    );
  }

  Widget _card({required Widget child}) {
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: _surface,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: _border),
        boxShadow: [
          BoxShadow(
              color: Colors.black.withOpacity(0.04),
              blurRadius: 8,
              offset: const Offset(0, 2)),
        ],
      ),
      child: child,
    );
  }

  Widget _sheetField(
    TextEditingController ctrl,
    String hint,
    IconData icon, {
    TextInputType type = TextInputType.text,
    bool obscure = false,
  }) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.grey.shade900,
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: _primary.withOpacity(0.5)),
        boxShadow: [
          BoxShadow(
            color: Colors.black.withOpacity(0.2),
            blurRadius: 4,
            offset: const Offset(0, 2),
          ),
        ],
      ),
      child: TextField(
        controller: ctrl,
        keyboardType: type,
        obscureText: obscure,
        style: const TextStyle(
          fontSize: 14,
          color: Colors.white,
          fontWeight: FontWeight.w500,
        ),
        decoration: InputDecoration(
          hintText: hint,
          hintStyle: TextStyle(color: Colors.grey.shade500, fontSize: 13),
          prefixIcon: Icon(icon, color: _primary, size: 18),
          border: InputBorder.none,
          contentPadding:
              const EdgeInsets.symmetric(horizontal: 12, vertical: 13),
        ),
      ),
    );
  }

  void _showAddUserSheet() {
    final nameCtrl = TextEditingController();
    final emailCtrl = TextEditingController();
    String goal = 'Muscle Gain';

    final goals = [
      'Muscle Gain',
      'Weight Loss',
      'Strength',
      'Endurance',
      'Bulking',
      'Cutting'
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSS) => Container(
          padding: EdgeInsets.fromLTRB(
              20, 20, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
          decoration: const BoxDecoration(
            color: _bg,
            borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
          ),
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 36,
                    height: 4,
                    decoration: BoxDecoration(
                        color: _border, borderRadius: BorderRadius.circular(2)),
                  ),
                ),
                const SizedBox(height: 16),
                const Text('Add New Member',
                    style: TextStyle(
                        fontSize: 18,
                        fontWeight: FontWeight.w800,
                        color: _dark)),
                const SizedBox(height: 4),
                const Text('Create a new TitanForge account',
                    style: TextStyle(fontSize: 12, color: _mid)),
                const SizedBox(height: 20),
                _sheetField(
                    nameCtrl, 'Full Name', Icons.person_outline_rounded),
                const SizedBox(height: 12),
                _sheetField(emailCtrl, 'Email Address', Icons.email_outlined,
                    type: TextInputType.emailAddress),
                const SizedBox(height: 12),
                const Text('Fitness Goal',
                    style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: _dark)),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: goals.map((g) {
                    final selected = goal == g;
                    return GestureDetector(
                      onTap: () => setSS(() => goal = g),
                      child: AnimatedContainer(
                        duration: 150.ms,
                        padding: const EdgeInsets.symmetric(
                            horizontal: 12, vertical: 7),
                        decoration: BoxDecoration(
                          color: selected ? _primary : Colors.white,
                          borderRadius: BorderRadius.circular(20),
                          border: Border.all(
                            color: selected ? _primary : _border,
                          ),
                        ),
                        child: Text(g,
                            style: TextStyle(
                                fontSize: 11,
                                fontWeight: selected
                                    ? FontWeight.w700
                                    : FontWeight.w400,
                                color: selected ? Colors.white : _mid)),
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 20),
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton(
                        onPressed: () => Navigator.pop(ctx),
                        style: OutlinedButton.styleFrom(
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          side: const BorderSide(color: _border),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                        ),
                        child:
                            const Text('Cancel', style: TextStyle(color: _mid)),
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: ElevatedButton(
                        onPressed: () async {
                          if (nameCtrl.text.isEmpty || emailCtrl.text.isEmpty) {
                            return;
                          }
                          Navigator.pop(ctx);
                          await _addUser(nameCtrl.text, emailCtrl.text, goal);
                        },
                        style: ElevatedButton.styleFrom(
                          backgroundColor: _primary,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(10)),
                          elevation: 0,
                        ),
                        child: const Text('Add Member',
                            style: TextStyle(
                                color: Colors.white,
                                fontWeight: FontWeight.w700)),
                      ),
                    ),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  void _showEditUserSheet(Map<String, dynamic> user) {
    final nameCtrl = TextEditingController(text: user['name'] as String);
    final xpCtrl = TextEditingController(text: user['xp'].toString());
    final workoutsCtrl =
        TextEditingController(text: user['workouts'].toString());
    final streakCtrl = TextEditingController(text: user['streak'].toString());
    bool isActive = user['isActive'] as bool;
    bool isPremium = user['isPremium'] as bool;
    String goal = user['goal'] as String;

    final goals = [
      'Muscle Gain',
      'Weight Loss',
      'Strength',
      'Endurance',
      'Bulking',
      'Cutting'
    ];

    showModalBottomSheet(
      context: context,
      isScrollControlled: true,
      backgroundColor: Colors.transparent,
      builder: (_) => StatefulBuilder(
        builder: (ctx, setSS) => DraggableScrollableSheet(
          initialChildSize: 0.85,
          minChildSize: 0.5,
          maxChildSize: 0.95,
          expand: false,
          builder: (ctx2, scroll) => Container(
            decoration: const BoxDecoration(
              color: _bg,
              borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
            ),
            child: Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 0),
                  child: Column(
                    children: [
                      Center(
                        child: Container(
                          width: 36,
                          height: 4,
                          decoration: BoxDecoration(
                              color: _border,
                              borderRadius: BorderRadius.circular(2)),
                        ),
                      ),
                      const SizedBox(height: 16),
                      Row(
                        children: [
                          Container(
                            width: 44,
                            height: 44,
                            decoration: BoxDecoration(
                              gradient: const LinearGradient(
                                  colors: [_primary, Color(0xFF7C3AED)]),
                              borderRadius: BorderRadius.circular(12),
                            ),
                            child: Center(
                              child: Text(
                                (user['name'] as String).isNotEmpty
                                    ? (user['name'] as String)[0].toUpperCase()
                                    : '?',
                                style: const TextStyle(
                                    color: Colors.white,
                                    fontWeight: FontWeight.w800,
                                    fontSize: 18),
                              ),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(user['name'] as String,
                                    style: const TextStyle(
                                        fontSize: 16,
                                        fontWeight: FontWeight.w800,
                                        color: _dark)),
                                Text(user['email'] as String,
                                    style: const TextStyle(
                                        fontSize: 12, color: _light)),
                              ],
                            ),
                          ),
                          Column(
                            crossAxisAlignment: CrossAxisAlignment.end,
                            children: [
                              _statusBadge(isActive ? 'Active' : 'Inactive',
                                  isActive ? _green : _red),
                              const SizedBox(height: 4),
                              if (isPremium) _statusBadge('Premium ⭐', _yellow),
                            ],
                          ),
                        ],
                      ),
                      const SizedBox(height: 16),
                      const Divider(height: 1, color: _border),
                    ],
                  ),
                ),
                Expanded(
                  child: ListView(
                    controller: scroll,
                    padding: EdgeInsets.fromLTRB(
                        20, 16, 20, MediaQuery.of(ctx).viewInsets.bottom + 24),
                    children: [
                      _sectionLabel('Profile Info'),
                      const SizedBox(height: 10),
                      _sheetField(
                          nameCtrl, 'Full Name', Icons.person_outline_rounded),
                      const SizedBox(height: 12),
                      _sectionLabel('Stats'),
                      const SizedBox(height: 10),
                      Row(
                        children: [
                          Expanded(
                            child: _sheetField(
                              xpCtrl,
                              'XP Points',
                              Icons.bolt_rounded,
                              type: TextInputType.number,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _sheetField(
                              workoutsCtrl,
                              'Workouts',
                              Icons.fitness_center_rounded,
                              type: TextInputType.number,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 10),
                      _sheetField(
                        streakCtrl,
                        'Current Streak (days)',
                        Icons.local_fire_department_rounded,
                        type: TextInputType.number,
                      ),
                      const SizedBox(height: 16),
                      _sectionLabel('Fitness Goal'),
                      const SizedBox(height: 10),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        children: goals.map((g) {
                          final sel = goal == g;
                          return GestureDetector(
                            onTap: () => setSS(() => goal = g),
                            child: AnimatedContainer(
                              duration: 150.ms,
                              padding: const EdgeInsets.symmetric(
                                  horizontal: 12, vertical: 7),
                              decoration: BoxDecoration(
                                color: sel ? _primary : Colors.white,
                                borderRadius: BorderRadius.circular(20),
                                border: Border.all(
                                  color: sel ? _primary : _border,
                                ),
                              ),
                              child: Text(g,
                                  style: TextStyle(
                                      fontSize: 11,
                                      fontWeight: sel
                                          ? FontWeight.w700
                                          : FontWeight.w400,
                                      color: sel ? Colors.white : _mid)),
                            ),
                          );
                        }).toList(),
                      ),
                      const SizedBox(height: 16),
                      _sectionLabel('Account Status'),
                      const SizedBox(height: 10),
                      Container(
                        decoration: BoxDecoration(
                          color: _bg,
                          borderRadius: BorderRadius.circular(12),
                          border: Border.all(color: _border),
                        ),
                        child: Column(
                          children: [
                            _toggleRow(
                              'Active Account',
                              'User can log in and use the app',
                              Icons.check_circle_outline_rounded,
                              _green,
                              isActive,
                              (v) => setSS(() => isActive = v),
                            ),
                            const Divider(
                                height: 1,
                                color: _border,
                                indent: 16,
                                endIndent: 16),
                            _toggleRow(
                              'Premium Member',
                              'Unlock all premium features',
                              Icons.stars_rounded,
                              _yellow,
                              isPremium,
                              (v) => setSS(() => isPremium = v),
                            ),
                          ],
                        ),
                      ),
                      const SizedBox(height: 20),
                      Row(
                        children: [
                          Expanded(
                            child: OutlinedButton(
                              onPressed: () => Navigator.pop(ctx),
                              style: OutlinedButton.styleFrom(
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                side: const BorderSide(color: _border),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                              ),
                              child: const Text('Cancel',
                                  style: TextStyle(color: _mid)),
                            ),
                          ),
                          const SizedBox(width: 12),
                          Expanded(
                            child: ElevatedButton(
                              onPressed: () async {
                                Navigator.pop(ctx);
                                await _updateUser(user['id'] as String, {
                                  'name': nameCtrl.text,
                                  'xp': int.tryParse(xpCtrl.text) ?? 0,
                                  'workouts':
                                      int.tryParse(workoutsCtrl.text) ?? 0,
                                  'streak': int.tryParse(streakCtrl.text) ?? 0,
                                  'isActive': isActive,
                                  'isPremium': isPremium,
                                  'fitnessGoal': goal,
                                });
                              },
                              style: ElevatedButton.styleFrom(
                                backgroundColor: _primary,
                                padding:
                                    const EdgeInsets.symmetric(vertical: 13),
                                shape: RoundedRectangleBorder(
                                    borderRadius: BorderRadius.circular(10)),
                                elevation: 0,
                              ),
                              child: const Text('Save Changes',
                                  style: TextStyle(
                                      color: Colors.white,
                                      fontWeight: FontWeight.w700)),
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      GestureDetector(
                        onTap: () async {
                          Navigator.pop(ctx);
                          final ok = await _confirm('Delete User',
                              'Permanently delete ${user['name']}? This cannot be undone.');
                          if (ok) {
                            await _deleteUser(user['id'] as String);
                          }
                        },
                        child: Container(
                          width: double.infinity,
                          padding: const EdgeInsets.symmetric(vertical: 13),
                          decoration: BoxDecoration(
                            color: _red.withOpacity(0.06),
                            borderRadius: BorderRadius.circular(10),
                            border: Border.all(color: _red.withOpacity(0.2)),
                          ),
                          child: const Row(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              Icon(Icons.delete_forever_rounded,
                                  color: _red, size: 16),
                              SizedBox(width: 6),
                              Text('Delete This User',
                                  style: TextStyle(
                                      color: _red,
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700)),
                            ],
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _sectionLabel(String text) {
    return Text(text,
        style: const TextStyle(
            fontSize: 11,
            fontWeight: FontWeight.w700,
            color: _mid,
            letterSpacing: 0.5));
  }

  Widget _statusBadge(String text, Color color) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 3),
      decoration: BoxDecoration(
        color: color.withOpacity(0.1),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: color.withOpacity(0.3)),
      ),
      child: Text(text,
          style: TextStyle(
              fontSize: 9, fontWeight: FontWeight.w700, color: color)),
    );
  }

  Widget _toggleRow(
    String title,
    String subtitle,
    IconData icon,
    Color color,
    bool value,
    ValueChanged<bool> onChanged,
  ) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: BoxDecoration(
              color: color.withOpacity(0.1),
              borderRadius: BorderRadius.circular(9),
            ),
            child: Icon(icon, color: color, size: 16),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title,
                    style: const TextStyle(
                        fontSize: 13,
                        fontWeight: FontWeight.w600,
                        color: _dark)),
                Text(subtitle,
                    style: const TextStyle(fontSize: 10, color: _light)),
              ],
            ),
          ),
          Switch(
            value: value,
            onChanged: onChanged,
            activeColor: color,
            materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
          ),
        ],
      ),
    );
  }
}