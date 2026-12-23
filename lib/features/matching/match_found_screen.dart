import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/glow_orb.dart';
import '../../core/animations/motion.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/gradient_background.dart';
import '../../core/widgets/melo_button.dart';
import '../conversation/conversation_screen.dart';

class MatchFoundScreen extends StatefulWidget {
  const MatchFoundScreen({super.key});

  @override
  State<MatchFoundScreen> createState() => _MatchFoundScreenState();
}

class _MatchFoundScreenState extends State<MatchFoundScreen> with SingleTickerProviderStateMixin {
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
    final partner = context.watch<SessionState>().partnerIdentity ?? '…';

    return Scaffold(
      body: GradientBackground(
        intensity: 0.9,
        child: SafeArea(
          child: Center(
            child: FadeTransition(
              opacity: _controller,
              child: ScaleTransition(
                scale: Tween(begin: 0.92, end: 1.0).animate(
                  CurvedAnimation(parent: _controller, curve: Curves.easeOutCubic),
                ),
                child: Padding(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Stack(
                        alignment: Alignment.center,
                        children: const [
                          GlowOrb(size: 150),
                          Icon(Icons.favorite_rounded, color: Colors.white, size: 26),
                        ],
                      ),
                      const SizedBox(height: AppSpace.xl),
                      Semantics(
                        header: true,
                        child: Text("You've been matched.",
                            style: AppTextStyles.h1, textAlign: TextAlign.center),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Container(
                        padding: const EdgeInsets.symmetric(
                          horizontal: AppSpace.lg,
                          vertical: AppSpace.sm,
                        ),
                        decoration: BoxDecoration(
                          color: Colors.white.withOpacity(0.8),
                          borderRadius: BorderRadius.circular(AppRadius.pill),
                        ),
                        child: Text(partner,
                            style: AppTextStyles.h3.copyWith(color: AppColors.violet)),
                      ),
                      const SizedBox(height: AppSpace.sm),
                      Text("They're ready to talk.",
                          style: AppTextStyles.bodyLarge, textAlign: TextAlign.center),
                      const SizedBox(height: AppSpace.xxl),
                      SizedBox(
                        width: 260,
                        child: MeloPrimaryButton(
                          label: 'Enter conversation',
                          icon: Icons.arrow_forward_rounded,
                          onPressed: () => Navigator.of(context).pushReplacement(
                            MaterialPageRoute(builder: (_) => const ConversationScreen()),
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
