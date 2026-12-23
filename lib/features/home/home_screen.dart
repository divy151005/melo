import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/particle_field.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/melo_brand.dart';
import '../../core/widgets/melo_button.dart';
import '../onboarding/privacy_intro_screen.dart';
import '../preferences/intention_selection_screen.dart';

class HomeScreen extends StatelessWidget {
  const HomeScreen({super.key});

  void _start(BuildContext context) {
    final session = context.read<SessionState>();
    session.startNewSession();
    final nextScreen = (!session.ageConfirmed || session.myIdentity == null)
        ? const PrivacyIntroScreen()
        : const IntentionSelectionScreen();
    Navigator.of(context).push(
      MaterialPageRoute(builder: (_) => nextScreen),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      children: [
        const Positioned.fill(child: ParticleField(count: 12)),
        Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const MeloMark(size: 170),
                const SizedBox(height: AppSpace.md),
                Semantics(
                  header: true,
                  child: Text(
                    "You don't have to\ncarry it alone.",
                    style: AppTextStyles.display,
                    textAlign: TextAlign.center,
                  ),
                ),
                const SizedBox(height: AppSpace.md),
                Text(
                  "You don't need to know someone to be heard by them.",
                  style: AppTextStyles.bodyLarge,
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: AppSpace.xxl),
                MeloPrimaryButton(
                  label: 'Start a conversation',
                  icon: Icons.arrow_forward_rounded,
                  onPressed: () => _start(context),
                ),
                const SizedBox(height: AppSpace.lg),
              ],
            ),
          ),
        ),
      ],
    );
  }
}
