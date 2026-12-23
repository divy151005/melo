import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/motion.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/gradient_background.dart';
import '../../core/widgets/melo_button.dart';
import 'emotional_checkin_screen.dart';

/// "This conversation has ended." — the conversation UI gently fades into
/// reflection mode rather than cutting away.
class ConversationEndingScreen extends StatefulWidget {
  const ConversationEndingScreen({super.key});

  @override
  State<ConversationEndingScreen> createState() => _ConversationEndingScreenState();
}

class _ConversationEndingScreenState extends State<ConversationEndingScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  bool _started = false;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: AppDurations.slow, vsync: this);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_started) return;
    _started = true;
    if (meloReduceMotion(context)) {
      _controller.value = 1;
    } else {
      _controller.forward();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();
    final note = session.partnerBlocked
        ? "They've been blocked."
        : session.reportedCategory != null
            ? 'Thanks for reporting. We\'ll review it.'
            : null;

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: GradientBackground(
          intensity: 0.8,
          child: SafeArea(
            child: Center(
              child: FadeTransition(
                opacity: _controller,
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Icon(Icons.nightlight_round, size: 36, color: AppColors.violet),
                      const SizedBox(height: AppSpace.lg),
                      Semantics(
                        header: true,
                        child: Text(
                          'This conversation has ended.',
                          style: AppTextStyles.h1,
                          textAlign: TextAlign.center,
                        ),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Text(
                        "You shared something today. That's enough.",
                        style: AppTextStyles.bodyLarge,
                        textAlign: TextAlign.center,
                      ),
                      if (note != null) ...[
                        const SizedBox(height: AppSpace.md),
                        Text(note, style: AppTextStyles.caption, textAlign: TextAlign.center),
                      ],
                      const SizedBox(height: AppSpace.xxl),
                      SizedBox(
                        width: 240,
                        child: MeloPrimaryButton(
                          label: 'Continue',
                          onPressed: () => Navigator.of(context).pushReplacement(
                            MaterialPageRoute(builder: (_) => const EmotionalCheckinScreen()),
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
