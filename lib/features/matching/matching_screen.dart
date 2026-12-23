import 'dart:async';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/glow_orb.dart';
import '../../core/animations/motion.dart';
import '../../core/animations/particle_field.dart';
import '../../core/mock/mock_data.dart';
import '../../core/network/melo_api_client.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/gradient_background.dart';
import 'match_found_screen.dart';

class MatchingScreen extends StatefulWidget {
  const MatchingScreen({super.key});

  @override
  State<MatchingScreen> createState() => _MatchingScreenState();
}

class _MatchingScreenState extends State<MatchingScreen> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _approach;
  final List<Timer> _timers = [];
  final MeloApiClient _api = MeloApiClient();
  String? _activeTicketId;
  bool _found = false;
  bool _started = false;
  bool _disposed = false;
  int _messageIndex = 0;

  static const _messages = [
    'Finding someone who understands…',
    'Matching on what matters to you…',
    'Almost there…',
  ];

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 3));
    _approach = CurvedAnimation(parent: _controller, curve: Curves.easeInOutCubic);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;

    final reduce = meloReduceMotion(context);
    if (reduce) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }

    _timers.add(Timer.periodic(const Duration(milliseconds: 1100), (_) {
      if (!mounted || _found) return;
      setState(() => _messageIndex = (_messageIndex + 1) % _messages.length);
    }));

    _startMatchmaking();
  }

  Future<void> _startMatchmaking() async {
    final session = context.read<SessionState>();
    session.myIdentity ??= MockData.generateIdentity();
    final startedAt = DateTime.now();

    try {
      var res = await _api.joinMatch(
        identity: session.myIdentity!,
        intentionId: session.intentionId,
        topicIds: session.topicIds.toList(),
        depthId: session.depthId,
        communicationStyleId: session.communicationStyleId,
      );
      _activeTicketId = res.ticketId;

      while (!res.isMatched && mounted && !_disposed) {
        await Future<void>.delayed(const Duration(seconds: 1));
        if (!mounted || _disposed) return;
        res = await _api.pollMatchStatus(res.ticketId);
      }

      if (!mounted || _disposed || !res.isMatched) return;
      _activeTicketId = null;

      // Ensure the calming approach animation gets a minimum beat before reveal.
      final elapsed = DateTime.now().difference(startedAt);
      const minWait = Duration(milliseconds: 1400);
      if (elapsed < minWait) {
        await Future<void>.delayed(minWait - elapsed);
      }
      if (!mounted || _disposed) return;

      session.setMatchedRoom(
        roomId: res.roomId!,
        participantId: res.participantId,
        partnerIdentity: res.partnerIdentity ?? 'Anonymous',
        secondsRemaining: res.secondsRemaining,
      );
      _finishMatch();
    } catch (_) {
      // Server unreachable: fall back gracefully to local prototype matching.
      if (!mounted || _disposed) return;
      final elapsed = DateTime.now().difference(startedAt);
      const mockWait = Duration(milliseconds: 3400);
      final remaining = mockWait > elapsed ? mockWait - elapsed : Duration.zero;
      _timers.add(Timer(remaining, () {
        if (!mounted || _disposed) return;
        session.matchWithPartner();
        _finishMatch();
      }));
    }
  }

  void _finishMatch() {
    if (!mounted || _disposed) return;
    setState(() => _found = true);
    _timers.add(Timer(const Duration(milliseconds: 1000), () {
      if (!mounted || _disposed) return;
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(builder: (_) => const MatchFoundScreen()),
      );
    }));
  }

  @override
  void dispose() {
    _disposed = true;
    final ticketId = _activeTicketId;
    if (ticketId != null) {
      unawaited(_api.cancelMatch(ticketId));
    }
    _api.dispose();
    for (final t in _timers) {
      t.cancel();
    }
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final label = _found ? 'Someone is here.' : _messages[_messageIndex];

    return Scaffold(
      body: GradientBackground(
        child: Stack(
          children: [
            const Positioned.fill(child: ParticleField(count: 14)),
            SafeArea(
              child: Center(
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    SizedBox(
                      height: 160,
                      width: 260,
                      child: AnimatedBuilder(
                        animation: _approach,
                        builder: (context, _) {
                          final gap = (1 - _approach.value) * 70;
                          return Stack(
                            alignment: Alignment.center,
                            children: [
                              Transform.translate(
                                offset: Offset(-gap, 0),
                                child: const GlowOrb(
                                  size: 88,
                                  colors: [AppColors.lavender, AppColors.violet],
                                ),
                              ),
                              Transform.translate(
                                offset: Offset(gap, 0),
                                child: const GlowOrb(
                                  size: 88,
                                  colors: [AppColors.skyBlue, AppColors.periwinkle],
                                ),
                              ),
                              if (_found)
                                const Icon(Icons.auto_awesome_rounded, color: Colors.white, size: 20),
                            ],
                          );
                        },
                      ),
                    ),
                    const SizedBox(height: AppSpace.xl),
                    Semantics(
                      liveRegion: true,
                      label: label,
                      child: ExcludeSemantics(
                        child: AnimatedSwitcher(
                          duration: AppDurations.medium,
                          child: Text(
                            label,
                            key: ValueKey(label),
                            textAlign: TextAlign.center,
                            style: AppTextStyles.h3.copyWith(color: AppColors.inkSoft),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
