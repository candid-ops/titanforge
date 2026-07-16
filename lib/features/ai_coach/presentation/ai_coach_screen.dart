import 'dart:math' as math;
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_animate/flutter_animate.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import '../../../core/constants/app_colors.dart';
import '../../../services/ai_service.dart';
import '../../../services/usage_tracker.dart';
import '../../../premium/presentation/premium_screen.dart';

// ── Models ───────────────────────────────────────────────────────────────────

class ChatMessage {
  final String id;
  final String text;
  final bool isUser;
  final DateTime time;

  ChatMessage({
    required this.id,
    required this.text,
    required this.isUser,
    required this.time,
  });
}

// ── State ─────────────────────────────────────────────────────────────────────

class ChatState {
  final List<ChatMessage> messages;
  final bool isTyping;

  const ChatState({required this.messages, this.isTyping = false});

  ChatState copyWith({List<ChatMessage>? messages, bool? isTyping}) {
    return ChatState(
      messages: messages ?? this.messages,
      isTyping: isTyping ?? this.isTyping,
    );
  }
}

// ── Notifier ──────────────────────────────────────────────────────────────────

class ChatNotifier extends StateNotifier<ChatState> {
  final AiService _ai = AiService();

  ChatNotifier()
      : super(ChatState(messages: [
          ChatMessage(
            id: 'welcome',
            text: "Yo! Nova here 🤙 What's on your mind?",
            isUser: false,
            time: DateTime.now(),
          ),
        ]));

  Future<void> sendMessage(String text) async {
    if (text.trim().isEmpty) return;

    final userMsg = ChatMessage(
      id: DateTime.now().millisecondsSinceEpoch.toString(),
      text: text.trim(),
      isUser: true,
      time: DateTime.now(),
    );

    final history = state.messages.map((m) {
      return {
        'role': m.isUser ? 'user' : 'assistant',
        'content': m.text,
      };
    }).toList();
    
    history.add({'role': 'user', 'content': text.trim()});

    state = state.copyWith(
      messages: [...state.messages, userMsg],
      isTyping: true,
    );

    final responseText = await _ai.chat(history);

    state = state.copyWith(
      messages: [
        ...state.messages,
        ChatMessage(
          id: '${DateTime.now().millisecondsSinceEpoch}_ai',
          text: responseText,
          isUser: false,
          time: DateTime.now(),
        ),
      ],
      isTyping: false,
    );
  }

  void clearChat() {
    state = ChatState(messages: [
      ChatMessage(
        id: 'welcome',
        text: "Yo! Nova here 🤙 What's on your mind?",
        isUser: false,
        time: DateTime.now(),
      ),
    ]);
  }
}

final chatProvider =
    StateNotifierProvider<ChatNotifier, ChatState>((ref) => ChatNotifier());

// ── Screen ────────────────────────────────────────────────────────────────────

class AiCoachScreen extends ConsumerStatefulWidget {
  const AiCoachScreen({super.key});

  @override
  ConsumerState<AiCoachScreen> createState() => _AiCoachScreenState();
}

class _AiCoachScreenState extends ConsumerState<AiCoachScreen>
    with TickerProviderStateMixin {
  final TextEditingController _controller = TextEditingController();
  final ScrollController _scroll = ScrollController();
  final FocusNode _focusNode = FocusNode();

  late AnimationController _pulseCtrl;
  late AnimationController _orbitCtrl;

  bool _showSuggestions = true;
  bool _isSending = false;

  final List<String> _suggestions = [
    '💪 Build me a workout plan',
    '🥗 What should I eat to lose fat?',
    '⚡ How do I gain muscle?',
    '🔥 Give me a HIIT routine',
    '🥩 How much protein do I need?',
    '🚀 Motivate me to train',
  ];

  @override
  void initState() {
    super.initState();
    _pulseCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 2),
    )..repeat(reverse: true);
    _orbitCtrl = AnimationController(
      vsync: this,
      duration: const Duration(seconds: 6),
    )..repeat();
    _focusNode.addListener(() => setState(() {}));
  }

  @override
  void dispose() {
    _pulseCtrl.dispose();
    _orbitCtrl.dispose();
    _controller.dispose();
    _scroll.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    Future.delayed(const Duration(milliseconds: 120), () {
      if (_scroll.hasClients) {
        _scroll.animateTo(
          _scroll.position.maxScrollExtent,
          duration: const Duration(milliseconds: 350),
          curve: Curves.easeOut,
        );
      }
    });
  }

  Future<void> _sendWithLimitCheck(String text) async {
    if (text.trim().isEmpty || _isSending) return;
    
    final canSend = await UsageTracker.canSendNovaMessage();
    
    if (!canSend) {
      _showLimitReachedDialog();
      return;
    }
    
    setState(() {
      _isSending = true;
    });
    
    _controller.clear();
    setState(() {
      _showSuggestions = false;
    });
    _focusNode.unfocus();
    
    await ref.read(chatProvider.notifier).sendMessage(text.trim());
    
    await UsageTracker.incrementNovaMessages();
    
    _scrollToBottom();
    
    await Future.delayed(const Duration(seconds: 1));
    
    if (mounted) {
      setState(() {
        _isSending = false;
      });
    }
  }

  void _showLimitReachedDialog() {
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        backgroundColor: const Color(0xFF1A1A2E),
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(20)),
        title: const Text('Daily Limit Reached', style: TextStyle(color: Colors.white)),
        content: const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('You have reached your daily limit of 4 messages with Nova AI.', style: TextStyle(color: Colors.white70)),
            SizedBox(height: 16),
            Text('Upgrade to Premium for:', style: TextStyle(fontWeight: FontWeight.bold, color: Colors.white)),
            SizedBox(height: 8),
            Text('✓ Unlimited messages', style: TextStyle(color: Colors.white70)),
            Text('✓ Advanced AI insights', style: TextStyle(color: Colors.white70)),
            Text('✓ Personalized coaching', style: TextStyle(color: Colors.white70)),
            Text('✓ Unlimited body & food pics', style: TextStyle(color: Colors.white70)),
          ],
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Later', style: TextStyle(color: Colors.white54)),
          ),
          ElevatedButton(
            onPressed: () {
              Navigator.pop(context);
              Navigator.push(
                context,
                MaterialPageRoute(builder: (_) => const PremiumScreen()),
              );
            },
            style: ElevatedButton.styleFrom(backgroundColor: const Color(0xFFF59E0B)),
            child: const Text('Upgrade Now', style: TextStyle(color: Colors.white)),
          ),
        ],
      ),
    );
  }

  void _showClearDialog() {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        backgroundColor: AppColors.card,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
        title: const Text(
          'Clear Chat',
          style: TextStyle(
              color: AppColors.textPrimary, fontWeight: FontWeight.w700),
        ),
        content: const Text(
          'Start a fresh conversation with Nova?',
          style: TextStyle(color: AppColors.textSecondary),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text('Cancel',
                style: TextStyle(color: AppColors.textMuted)),
          ),
          TextButton(
            onPressed: () {
              ref.read(chatProvider.notifier).clearChat();
              setState(() => _showSuggestions = true);
              Navigator.pop(context);
            },
            child: const Text(
              'Clear',
              style: TextStyle(
                  color: AppColors.neonPink, fontWeight: FontWeight.w700),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final chatState = ref.watch(chatProvider);

    ref.listen(chatProvider, (_, next) {
      if (!next.isTyping) _scrollToBottom();
    });

    return Scaffold(
      backgroundColor: AppColors.background,
      body: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: Column(
          children: [
            _buildHeader(),
            Expanded(
              child: ListView.builder(
                controller: _scroll,
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
                physics: const BouncingScrollPhysics(),
                itemCount: _itemCount(chatState),
                itemBuilder: (ctx, i) => _itemBuilder(ctx, i, chatState),
              ),
            ),
            _buildInputBar(chatState.isTyping),
          ],
        ),
      ),
    );
  }

  int _itemCount(ChatState state) {
    int count = state.messages.length;
    if (_showSuggestions && state.messages.length == 1) count += 1;
    if (state.isTyping) count += 1;
    return count;
  }

  Widget _itemBuilder(BuildContext ctx, int i, ChatState state) {
    final hassuggestions = _showSuggestions && state.messages.length == 1;

    if (i == 0) return _buildBubble(state.messages[0]);

    if (hassuggestions && i == 1) return _buildSuggestions();

    if (state.isTyping && i == _itemCount(state) - 1) {
      return _buildTypingIndicator();
    }

    final msgIndex = hassuggestions ? i - 1 : i;
    if (msgIndex < state.messages.length) {
      return _buildBubble(state.messages[msgIndex]);
    }

    return const SizedBox.shrink();
  }

  Widget _buildHeader() {
    return Container(
      padding: EdgeInsets.fromLTRB(
          16, MediaQuery.of(context).padding.top + 10, 16, 14),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border:
            Border(bottom: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      child: Row(
        children: [
          AnimatedBuilder(
            animation: Listenable.merge([_pulseCtrl, _orbitCtrl]),
            builder: (_, __) {
              return SizedBox(
                width: 50,
                height: 50,
                child: Stack(
                  alignment: Alignment.center,
                  children: [
                    Transform.rotate(
                      angle: _orbitCtrl.value * 2 * math.pi,
                      child: CustomPaint(
                        size: const Size(50, 50),
                        painter: _OrbitPainter(
                          color: AppColors.neonPurple.withOpacity(0.45),
                        ),
                      ),
                    ),
                    Container(
                      width: 34 + _pulseCtrl.value * 3,
                      height: 34 + _pulseCtrl.value * 3,
                      decoration: BoxDecoration(
                        shape: BoxShape.circle,
                        gradient: const LinearGradient(
                          colors: [AppColors.neonPurple, AppColors.neonBlue],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        ),
                        boxShadow: [
                          BoxShadow(
                            color: AppColors.neonPurple.withOpacity(
                                0.3 + _pulseCtrl.value * 0.3),
                            blurRadius: 10 + _pulseCtrl.value * 8,
                          ),
                        ],
                      ),
                      child: const Icon(
                        Icons.auto_awesome_rounded,
                        color: Colors.black,
                        size: 16,
                      ),
                    ),
                  ],
                ),
              );
            },
          ),

          const SizedBox(width: 12),

          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Nova AI',
                  style: TextStyle(
                    fontSize: 17,
                    fontWeight: FontWeight.w800,
                    color: AppColors.textPrimary,
                  ),
                ),
                const SizedBox(height: 3),
                Row(
                  children: [
                    Container(
                      width: 7,
                      height: 7,
                      decoration: const BoxDecoration(
                        shape: BoxShape.circle,
                        color: AppColors.neonGreen,
                      ),
                    )
                        .animate(onPlay: (c) => c.repeat())
                        .fadeIn(duration: 700.ms)
                        .then()
                        .fadeOut(duration: 700.ms),
                    const SizedBox(width: 5),
                    const Text(
                      'Online · Powered by Gemini',
                      style:
                          TextStyle(fontSize: 11, color: AppColors.textMuted),
                    ),
                  ],
                ),
              ],
            ),
          ),

          GestureDetector(
            onTap: () {
              HapticFeedback.lightImpact();
              _showClearDialog();
            },
            child: Container(
              padding: const EdgeInsets.all(9),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.border),
              ),
              child: const Icon(Icons.refresh_rounded,
                  color: AppColors.textMuted, size: 18),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildSuggestions() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 20, top: 4),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          const Padding(
            padding: EdgeInsets.only(bottom: 10, left: 4),
            child: Text(
              'Try asking...',
              style: TextStyle(
                fontSize: 12,
                color: AppColors.textMuted,
                letterSpacing: 0.3,
              ),
            ),
          ),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: _suggestions.asMap().entries.map((e) {
              return GestureDetector(
                onTap: () => _sendWithLimitCheck(e.value),
                child: Container(
                  padding: const EdgeInsets.symmetric(
                      horizontal: 14, vertical: 9),
                  decoration: BoxDecoration(
                    color: AppColors.card,
                    borderRadius: BorderRadius.circular(22),
                    border: Border.all(
                      color: AppColors.neonPurple.withOpacity(0.25),
                    ),
                  ),
                  child: Text(
                    e.value,
                    style: const TextStyle(
                      fontSize: 13,
                      color: AppColors.textSecondary,
                    ),
                  ),
                )
              )
                  .animate()
                  .fadeIn(delay: (e.key * 60).ms, duration: 300.ms)
                  .slideY(
                    begin: 0.2,
                    end: 0,
                    delay: (e.key * 60).ms,
                    duration: 300.ms,
                  );
            }).toList(),
          ),
        ],
      ),
    );
  }

  Widget _buildBubble(ChatMessage msg) {
    final isUser = msg.isUser;

    return Padding(
      padding: EdgeInsets.only(
        bottom: 10,
        left: isUser ? 52 : 0,
        right: isUser ? 0 : 52,
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        mainAxisAlignment:
            isUser ? MainAxisAlignment.end : MainAxisAlignment.start,
        children: [
          if (!isUser)
            Container(
              width: 30,
              height: 30,
              margin: const EdgeInsets.only(right: 8, bottom: 2),
              decoration: const BoxDecoration(
                shape: BoxShape.circle,
                gradient: LinearGradient(
                  colors: [AppColors.neonPurple, AppColors.neonBlue],
                ),
              ),
              child: const Icon(
                Icons.auto_awesome_rounded,
                color: Colors.black,
                size: 13,
              ),
            ),

          Flexible(
            child: GestureDetector(
              onLongPress: () {
                HapticFeedback.mediumImpact();
                Clipboard.setData(ClipboardData(text: msg.text));
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: const Text('Copied!'),
                    backgroundColor: AppColors.card,
                    behavior: SnackBarBehavior.floating,
                    shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(10)),
                    duration: const Duration(seconds: 1),
                  ),
                );
              },
              child: Container(
                padding: const EdgeInsets.symmetric(
                    horizontal: 14, vertical: 11),
                decoration: BoxDecoration(
                  gradient: isUser
                      ? const LinearGradient(
                          colors: [
                            AppColors.neonBlue,
                            AppColors.neonPurple,
                          ],
                          begin: Alignment.topLeft,
                          end: Alignment.bottomRight,
                        )
                      : null,
                  color: isUser ? null : AppColors.card,
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(18),
                    topRight: const Radius.circular(18),
                    bottomLeft: Radius.circular(isUser ? 18 : 4),
                    bottomRight: Radius.circular(isUser ? 4 : 18),
                  ),
                  border: isUser
                      ? null
                      : Border.all(color: AppColors.border),
                  boxShadow: isUser
                      ? [
                          BoxShadow(
                            color: AppColors.neonBlue.withOpacity(0.2),
                            blurRadius: 12,
                            offset: const Offset(0, 4),
                          )
                        ]
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      msg.text,
                      style: TextStyle(
                        fontSize: 14,
                        color: isUser
                            ? Colors.black
                            : AppColors.textPrimary,
                        height: 1.55,
                        fontWeight: isUser
                            ? FontWeight.w600
                            : FontWeight.w400,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      _formatTime(msg.time),
                      style: TextStyle(
                        fontSize: 10,
                        color: isUser
                            ? Colors.black.withOpacity(0.45)
                            : AppColors.textMuted,
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    )
        .animate()
        .fadeIn(duration: 250.ms)
        .slideY(
            begin: 0.15,
            end: 0,
            duration: 250.ms,
            curve: Curves.easeOut);
  }

  Widget _buildTypingIndicator() {
    return Padding(
      padding: const EdgeInsets.only(bottom: 10, right: 52),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Container(
            width: 30,
            height: 30,
            margin: const EdgeInsets.only(right: 8, bottom: 2),
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(
                colors: [AppColors.neonPurple, AppColors.neonBlue],
              ),
            ),
            child: const Icon(
              Icons.auto_awesome_rounded,
              color: Colors.black,
              size: 13,
            ),
          ),
          Container(
            padding:
                const EdgeInsets.symmetric(horizontal: 16, vertical: 14),
            decoration: BoxDecoration(
              color: AppColors.card,
              borderRadius: const BorderRadius.only(
                topLeft: Radius.circular(18),
                topRight: Radius.circular(18),
                bottomLeft: Radius.circular(4),
                bottomRight: Radius.circular(18),
              ),
              border: Border.all(color: AppColors.border),
            ),
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: List.generate(3, (i) {
                return Container(
                  width: 7,
                  height: 7,
                  margin: const EdgeInsets.symmetric(horizontal: 2.5),
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: AppColors.neonPurple.withOpacity(0.8),
                  ),
                )
                    .animate(onPlay: (c) => c.repeat())
                    .moveY(
                      begin: 0,
                      end: -6,
                      delay: (i * 160).ms,
                      duration: 380.ms,
                      curve: Curves.easeInOut,
                    )
                    .then()
                    .moveY(
                      begin: -6,
                      end: 0,
                      duration: 380.ms,
                      curve: Curves.easeInOut,
                    );
              }),
            ),
          ),
        ],
      ),
    ).animate().fadeIn(duration: 200.ms);
  }

  Widget _buildInputBar(bool isTyping) {
    final hasText = _controller.text.trim().isNotEmpty;

    return Container(
      padding: EdgeInsets.fromLTRB(
          12, 10, 12, MediaQuery.of(context).padding.bottom + 10),
      decoration: const BoxDecoration(
        color: AppColors.surface,
        border:
            Border(top: BorderSide(color: AppColors.border, width: 0.5)),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.end,
        children: [
          Expanded(
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              constraints: const BoxConstraints(maxHeight: 120),
              decoration: BoxDecoration(
                color: AppColors.card,
                borderRadius: BorderRadius.circular(24),
                border: Border.all(
                  color: _focusNode.hasFocus
                      ? AppColors.neonPurple.withOpacity(0.5)
                      : AppColors.border,
                  width: _focusNode.hasFocus ? 1.5 : 1,
                ),
              ),
              child: TextField(
                controller: _controller,
                focusNode: _focusNode,
                style: const TextStyle(
                  color: AppColors.textPrimary,
                  fontSize: 14,
                  height: 1.4,
                ),
                maxLines: 5,
                minLines: 1,
                textCapitalization: TextCapitalization.sentences,
                enabled: !isTyping && !_isSending,
                decoration: InputDecoration(
                  hintText: (isTyping || _isSending) ? 'Nova is thinking...' : 'Message Nova...',
                  hintStyle: const TextStyle(
                    color: AppColors.textMuted,
                    fontSize: 14,
                  ),
                  border: InputBorder.none,
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 18,
                    vertical: 12,
                  ),
                ),
                onChanged: (_) => setState(() {}),
                onSubmitted: (isTyping || _isSending) ? null : (v) => _sendWithLimitCheck(v),
              ),
            ),
          ),

          const SizedBox(width: 10),

          GestureDetector(
            onTap: (hasText && !isTyping && !_isSending) ? () => _sendWithLimitCheck(_controller.text) : null,
            child: AnimatedContainer(
              duration: const Duration(milliseconds: 200),
              width: 46,
              height: 46,
              decoration: BoxDecoration(
                gradient: LinearGradient(
                  colors: (hasText && !isTyping && !_isSending)
                      ? [AppColors.neonPurple, AppColors.neonBlue]
                      : [
                          AppColors.textMuted.withOpacity(0.25),
                          AppColors.textMuted.withOpacity(0.25),
                        ],
                ),
                borderRadius: BorderRadius.circular(15),
                boxShadow: (hasText && !isTyping && !_isSending)
                    ? [
                        BoxShadow(
                          color: AppColors.neonPurple.withOpacity(0.4),
                          blurRadius: 14,
                        )
                      ]
                    : null,
              ),
              child: isTyping || _isSending
                  ? const Padding(
                      padding: EdgeInsets.all(13),
                      child: CircularProgressIndicator(
                        color: Colors.white,
                        strokeWidth: 2,
                      ),
                    )
                  : Icon(
                      Icons.arrow_upward_rounded,
                      color: hasText ? Colors.white : AppColors.textMuted,
                      size: 20,
                    ),
            ),
          ),
        ],
      ),
    );
  }

  String _formatTime(DateTime t) {
    final h = t.hour.toString().padLeft(2, '0');
    final m = t.minute.toString().padLeft(2, '0');
    return '$h:$m';
  }
}

class _OrbitPainter extends CustomPainter {
  final Color color;
  _OrbitPainter({required this.color});

  @override
  void paint(Canvas canvas, Size size) {
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 1;

    final center = Offset(size.width / 2, size.height / 2);
    final radius = size.width / 2 - 1;

    for (int i = 0; i < 12; i++) {
      if (i % 2 == 0) {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          (2 * math.pi / 12) * i,
          math.pi / 12,
          false,
          paint,
        );
      }
    }

    canvas.drawCircle(
      Offset(center.dx, center.dy - radius),
      3,
      Paint()..color = AppColors.neonPurple,
    );
  }

  @override
  bool shouldRepaint(covariant CustomPainter old) => false;
}