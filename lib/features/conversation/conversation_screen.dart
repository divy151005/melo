import 'dart:async';
import 'dart:convert';
import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:provider/provider.dart';
import 'package:web_socket_channel/web_socket_channel.dart';
import '../../core/animations/motion.dart';
import '../../core/mock/mock_data.dart';
import '../../core/network/melo_api_client.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/gradient_background.dart';
import '../ending/conversation_ending_screen.dart';
import '../safety/safety_help_sheet.dart';
import '../timer/countdown_timer.dart';
import 'widgets/ai_question_card.dart';
import 'widgets/extension_prompt.dart';
import 'widgets/message_bubble.dart';
import 'widgets/report_block_sheet.dart';
import 'widgets/safe_rewrite_sheet.dart';

// ---------------------------------------------------------------------------
// PROTOTYPE STAND-INS FOR MELO GUARD.
// Real moderation is NEVER done on the client: every message is validated
// server-side (rules → AI classifier → risk score → SAFE / REVIEW / UNSAFE)
// before it is delivered. These two helpers only exist so the Safe Rewrite
// and Safety Help flows have something to demonstrate.
// ---------------------------------------------------------------------------
bool _looksUnsafe(String text) {
  const flagged = ['nudes', 'nude pic', 'send pic', 'sex pic'];
  final lower = text.toLowerCase();
  return flagged.any(lower.contains);
}

bool _looksLikeSafetyRisk(String text) {
  const signals = ['kill myself', 'end my life', 'suicide', 'hurt myself'];
  final lower = text.toLowerCase();
  return signals.any(lower.contains);
}

class ConversationScreen extends StatefulWidget {
  const ConversationScreen({super.key});

  @override
  State<ConversationScreen> createState() => _ConversationScreenState();
}

class _ConversationScreenState extends State<ConversationScreen> {
  final _input = TextEditingController();
  final _focus = FocusNode();
  final _scroll = ScrollController();
  final List<Timer> _timers = [];
  Timer? _ticker;
  final MeloApiClient _api = MeloApiClient();
  WebSocketChannel? _channel;
  StreamSubscription<dynamic>? _wsSub;

  late SessionState _session;
  bool _started = false;
  bool _showBothAgreed = false;
  int _userMessages = 0;
  int _nextQuestion = 1; // index 0 is shown when the conversation opens

  List<String> get _bank =>
      MockData.questionBank[_session.depthId ?? 'personal'] ?? MockData.questionBank['personal']!;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    _session = context.read<SessionState>();

    if (_session.isLiveRoom) {
      _connectLiveRoom();
      return;
    }

    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      _session.receiveAiQuestion(_bank.first);
      _scrollToBottom();
    });

    // Prototype clock. In production the countdown is server-authoritative
    // (WebSocket) so both people always see the same time.
    _ticker = Timer.periodic(const Duration(seconds: 1), (_) {
      if (!mounted || _session.conversationEnded) return;
      _session.tickSecond();
      if (_session.secondsRemaining <= 0) _endConversation();
    });
  }

  void _connectLiveRoom() {
    final channel = _api.connectRoom(_session.roomId!, _session.participantId!);
    _channel = channel;
    _wsSub = channel.stream.listen(
      (raw) {
        if (!mounted || _session.conversationEnded) return;
        final data = jsonDecode(raw as String) as Map<String, dynamic>;
        final type = data['type'] as String?;

        switch (type) {
          case 'room_state':
            _session.syncTimer(
              (data['seconds_remaining'] as num?)?.toInt() ?? SessionState.sessionSecondsInitial,
              extensionsGranted: (data['extensions_granted'] as num?)?.toInt(),
            );
            final initialQ = data['initial_question'] as String?;
            if (initialQ != null && _session.messages.isEmpty) {
              _session.receiveAiQuestion(initialQ);
              _scrollToBottom();
            }
          case 'timer_tick':
            final sec = (data['seconds_remaining'] as num?)?.toInt();
            if (sec != null) _session.syncTimer(sec);
          case 'message_ack':
            final text = data['text'] as String?;
            if (text != null) {
              _session.sendMyMessage(text);
              _scrollToBottom();
            }
            if (data['safety_risk'] == true) {
              showSafetyHelpSheet(context);
            }
          case 'message_blocked':
            final suggested = data['suggested_rewrite'] as String?;
            showModalBottomSheet<void>(
              context: context,
              backgroundColor: Colors.transparent,
              builder: (_) => SafeRewriteSheet(
                suggestedRewrite: suggested,
                onApprove: _sendLiveMessage,
              ),
            );
          case 'partner_message':
            final text = data['text'] as String?;
            if (text != null) {
              _session.receivePartnerMessage(text);
              _scrollToBottom();
            }
          case 'ai_question':
            final text = data['text'] as String?;
            if (text != null) {
              _session.receiveAiQuestion(text);
              _scrollToBottom();
            }
          case 'partner_requested_extension':
            _session.setPartnerRequestedExtension(true);
          case 'extension_granted':
            _session.applyServerExtension(
              secondsRemaining: (data['seconds_remaining'] as num).toInt(),
              extensionsGranted: (data['extensions_granted'] as num).toInt(),
            );
            setState(() => _showBothAgreed = true);
            _scrollToBottom();
            _timers.add(Timer(const Duration(milliseconds: 1900), () {
              if (mounted) setState(() => _showBothAgreed = false);
            }));
          case 'session_ended':
            _endConversation(notifyServer: false);
        }
      },
      onError: (_) {
        if (mounted && !_session.conversationEnded) {
          _session.addSystemMessage('Connection lost. Try starting a new session.');
        }
      },
    );
  }

  void _sendLiveMessage(String text) {
    _channel?.sink.add(jsonEncode({'type': 'message', 'text': text}));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    _wsSub?.cancel();
    _channel?.sink.close();
    _api.dispose();
    for (final t in _timers) {
      t.cancel();
    }
    _input.dispose();
    _focus.dispose();
    _scroll.dispose();
    super.dispose();
  }

  void _scrollToBottom() {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !_scroll.hasClients) return;
      final target = _scroll.position.maxScrollExtent;
      if (meloReduceMotionNow(context)) {
        _scroll.jumpTo(target);
      } else {
        _scroll.animateTo(target, duration: AppDurations.medium, curve: Curves.easeOut);
      }
    });
  }

  // ------------------------------------------------------------------ send
  void _send() {
    final text = _input.text.trim();
    if (text.isEmpty || _session.conversationEnded) return;
    _input.clear();

    if (_session.isLiveRoom) {
      _sendLiveMessage(text);
      return;
    }

    if (_looksUnsafe(text)) {
      // Blocked: nothing is delivered. The person may choose a rewrite,
      // which they must approve before it is sent.
      showModalBottomSheet<void>(
        context: context,
        backgroundColor: Colors.transparent,
        builder: (_) => SafeRewriteSheet(onApprove: _deliver),
      );
      return;
    }

    _deliver(text);
    if (_looksLikeSafetyRisk(text)) showSafetyHelpSheet(context);
  }

  void _deliver(String text) {
    if (!mounted || _session.conversationEnded) return;
    _session.sendMyMessage(text);
    _userMessages++;
    _scrollToBottom();
    _scheduleMockReplies();
  }

  /// Canned partner replies + follow-up questions, standing in for the
  /// real WebSocket stream and the FastAPI question engine.
  void _scheduleMockReplies() {
    _timers.add(Timer(const Duration(milliseconds: 1000), () {
      if (!mounted || _session.conversationEnded) return;
      _session.receivePartnerMessage(
        MockData.partnerReplies[(_userMessages - 1) % MockData.partnerReplies.length],
      );
      _scrollToBottom();

      if (_userMessages.isOdd && _nextQuestion < _bank.length) {
        _timers.add(Timer(const Duration(milliseconds: 1400), () {
          if (!mounted || _session.conversationEnded) return;
          _session.receiveAiQuestion(_bank[_nextQuestion++]);
          _scrollToBottom();
        }));
      }
    }));
  }

  // ------------------------------------------------------------- extension
  void _requestExtension() {
    _session.requestExtension();
    if (_session.isLiveRoom) {
      _channel?.sink.add(jsonEncode({'type': 'extend_request'}));
      return;
    }

    // Mock: the other person agrees after a moment. In production the
    // backend only grants +15:00 once BOTH people have explicitly agreed,
    // and either person can decline or leave at any time.
    _timers.add(Timer(const Duration(milliseconds: 1400), () {
      if (!mounted || _session.conversationEnded || !_session.extensionRequestedByMe) return;
      _session.grantExtension();
      setState(() => _showBothAgreed = true);
      _scrollToBottom();
      _timers.add(Timer(const Duration(milliseconds: 1900), () {
        if (mounted) setState(() => _showBothAgreed = false);
      }));
    }));
  }

  // ---------------------------------------------------------------- ending
  void _endConversation({bool notifyServer = true, String serverAction = 'end'}) {
    if (!mounted || _session.conversationEnded) return;
    _ticker?.cancel();
    if (notifyServer && _session.isLiveRoom) {
      _channel?.sink.add(jsonEncode({'type': serverAction}));
    }
    _wsSub?.cancel();
    _channel?.sink.close();
    _session.endConversation();
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const ConversationEndingScreen()),
    );
  }

  Future<void> _confirmLeave() async {
    final leave = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        title: Text('Leave this conversation?', style: AppTextStyles.h3),
        content: Text(
          'You can leave any time. This will end it for both of you.',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Stay', style: AppTextStyles.buttonSecondary),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text('Leave', style: AppTextStyles.buttonSecondary),
          ),
        ],
      ),
    );
    if (leave == true) _endConversation();
  }

  void _openSafetyMenu() {
    showModalBottomSheet<void>(
      context: context,
      backgroundColor: Colors.transparent,
      builder: (_) => ReportBlockSheet(
        onReport: (category) {
          _session.reportPartner(category);
          if (_session.isLiveRoom) {
            unawaited(_api.reportUser(
              roomId: _session.roomId!,
              reporterId: _session.participantId!,
              reportedIdentity: _session.partnerIdentity ?? 'Anonymous',
              category: category,
            ));
          }
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(content: Text("Thanks for letting us know. We'll review this report.")),
          );
        },
        onBlock: () {
          _session.blockPartner();
          _endConversation(serverAction: 'block');
        },
        onEnd: _endConversation,
        onSafetyHelp: () => showSafetyHelpSheet(context),
      ),
    );
  }

  // ----------------------------------------------------------------- build
  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();
    final almostOver = (session.secondsRemaining <= 120 || session.partnerRequestedExtension) &&
        session.secondsRemaining > 0 &&
        session.canExtend;
    final lastQuestion = session.messages.lastIndexWhere((m) => m.sender == MessageSender.aiQuestion);
    final partner = session.partnerIdentity ?? 'Anonymous';

    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) _confirmLeave();
      },
      child: Scaffold(
        body: GradientBackground(
          intensity: 0.5,
          child: SafeArea(
            child: Stack(
              children: [
                Column(
                  children: [
                    _TopBar(
                      partner: partner,
                      secondsRemaining: session.secondsRemaining,
                      onMore: _openSafetyMenu,
                    ),
                    if (almostOver)
                      AlmostOverBanner(
                        waitingForPartner: session.extensionRequestedByMe,
                        partnerRequested: session.partnerRequestedExtension,
                        onEnd: _endConversation,
                        onContinue: _requestExtension,
                      ),
                    Expanded(
                      child: ListView.builder(
                        controller: _scroll,
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.md,
                          vertical: AppSpace.sm,
                        ),
                        itemCount: session.messages.length,
                        itemBuilder: (context, i) {
                          final m = session.messages[i];
                          return Padding(
                            padding: const EdgeInsets.symmetric(vertical: 4),
                            child: m.sender == MessageSender.aiQuestion
                                ? AiQuestionCard(
                                    question: m.text,
                                    onAnswer: i == lastQuestion ? _focus.requestFocus : null,
                                  )
                                : MessageBubble(message: m, partnerName: partner),
                          );
                        },
                      ),
                    ),
                    _InputBar(
                      controller: _input,
                      focusNode: _focus,
                      showStarters: !session.messages.any((m) => m.sender == MessageSender.me),
                      onSend: _send,
                    ),
                  ],
                ),
                if (_showBothAgreed) const Positioned.fill(child: BothAgreedOverlay()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _TopBar extends StatelessWidget {
  const _TopBar({required this.partner, required this.secondsRemaining, required this.onMore});

  final String partner;
  final int secondsRemaining;
  final VoidCallback onMore;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, AppSpace.sm, AppSpace.xs, AppSpace.sm),
      child: Row(
        children: [
          Container(
            width: 34,
            height: 34,
            decoration: const BoxDecoration(
              shape: BoxShape.circle,
              gradient: LinearGradient(colors: AppColors.orbGradient),
            ),
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(
            child: Text(partner, style: AppTextStyles.h3, overflow: TextOverflow.ellipsis),
          ),
          CountdownTimer(secondsRemaining: secondsRemaining),
          IconButton(
            tooltip: 'Safety options',
            icon: const Icon(Icons.more_horiz_rounded, color: AppColors.inkSoft),
            onPressed: onMore,
          ),
        ],
      ),
    );
  }
}

class _InputBar extends StatelessWidget {
  const _InputBar({
    required this.controller,
    required this.focusNode,
    required this.showStarters,
    required this.onSend,
  });

  final TextEditingController controller;
  final FocusNode focusNode;
  final bool showStarters;
  final VoidCallback onSend;

  void _useStarter(String prompt) {
    controller.text = prompt;
    controller.selection = TextSelection.collapsed(offset: prompt.length);
    focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.md),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          if (showStarters) ...[
            Padding(
              padding: const EdgeInsets.only(left: 4, bottom: 6),
              child: Text('✨ Help me start', style: AppTextStyles.caption),
            ),
            SizedBox(
              height: 44,
              child: ListView.separated(
                scrollDirection: Axis.horizontal,
                itemCount: MockData.helpMeStartPrompts.length,
                separatorBuilder: (_, __) => const SizedBox(width: 8),
                itemBuilder: (context, i) {
                  final prompt = MockData.helpMeStartPrompts[i];
                  return Semantics(
                    button: true,
                    label: 'Start with: $prompt',
                    child: ExcludeSemantics(
                      child: GestureDetector(
                        onTap: () => _useStarter(prompt),
                        child: Container(
                          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
                          alignment: Alignment.center,
                          decoration: BoxDecoration(
                            color: Colors.white.withOpacity(0.75),
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                            border: Border.all(color: AppColors.glassBorder),
                          ),
                          child: Text(
                            prompt,
                            style: AppTextStyles.caption.copyWith(color: AppColors.inkSoft),
                          ),
                        ),
                      ),
                    ),
                  );
                },
              ),
            ),
            const SizedBox(height: AppSpace.sm),
          ],
          Container(
            padding: const EdgeInsets.only(left: AppSpace.md, right: 4),
            decoration: BoxDecoration(
              color: Colors.white.withOpacity(0.85),
              borderRadius: BorderRadius.circular(AppRadius.lg),
              border: Border.all(color: AppColors.glassBorder),
              boxShadow: [
                BoxShadow(color: AppColors.glassShadow, blurRadius: 16, offset: const Offset(0, 6)),
              ],
            ),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.center,
              children: [
                Expanded(
                  child: TextField(
                    controller: controller,
                    focusNode: focusNode,
                    minLines: 1,
                    maxLines: 4,
                    keyboardType: TextInputType.multiline,
                    textCapitalization: TextCapitalization.sentences,
                    inputFormatters: [LengthLimitingTextInputFormatter(1000)],
                    style: AppTextStyles.bodyOnGlass,
                    decoration: InputDecoration(
                      hintText: 'Type something…',
                      hintStyle: AppTextStyles.body.copyWith(color: AppColors.inkFaint),
                      border: InputBorder.none,
                      isDense: true,
                      contentPadding: const EdgeInsets.symmetric(vertical: 14),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Send',
                  constraints: const BoxConstraints(minWidth: 48, minHeight: 48),
                  icon: const Icon(Icons.send_rounded, color: AppColors.violet),
                  onPressed: onSend,
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
