import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/glow_orb.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import '../preferences/intention_selection_screen.dart';

class IdentityCreationScreen extends StatefulWidget {
  const IdentityCreationScreen({super.key});

  @override
  State<IdentityCreationScreen> createState() => _IdentityCreationScreenState();
}

class _IdentityCreationScreenState extends State<IdentityCreationScreen>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(duration: AppDurations.medium, vsync: this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      final session = context.read<SessionState>();
      if (session.myIdentity == null) session.generateMyIdentity();
      _controller.forward(from: 0);
    });
  }

  void _shuffle() {
    context.read<SessionState>().generateMyIdentity();
    _controller.forward(from: 0);
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final identity = context.watch<SessionState>().myIdentity ?? '…';

    return MeloFlowScaffold(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height * 0.65),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
              Semantics(
                header: true,
                child: Text('This is you here', style: AppTextStyles.h1, textAlign: TextAlign.center),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                'No real name. No photo. Just this, for your conversations.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyLarge,
              ),
              const SizedBox(height: AppSpace.xxl),
              Stack(
                alignment: Alignment.center,
                children: [
                  const GlowOrb(size: 130),
                  ScaleTransition(
                    scale: CurvedAnimation(parent: _controller, curve: Curves.easeOutBack),
                    child: FadeTransition(
                      opacity: _controller,
                      child: Semantics(
                        label: 'Your anonymous identity: $identity',
                        child: ExcludeSemantics(
                          child: Container(
                            padding: const EdgeInsets.symmetric(
                              horizontal: AppSpace.lg,
                              vertical: AppSpace.sm,
                            ),
                            decoration: BoxDecoration(
                              color: Colors.white.withOpacity(0.9),
                              borderRadius: BorderRadius.circular(AppRadius.pill),
                              boxShadow: [
                                BoxShadow(
                                  color: AppColors.glassShadow,
                                  blurRadius: 20,
                                  offset: const Offset(0, 8),
                                ),
                              ],
                            ),
                            child: Text(
                              identity,
                              style: AppTextStyles.h3.copyWith(color: AppColors.violet),
                            ),
                          ),
                        ),
                      ),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.xxl),
              MeloSecondaryButton(
                label: 'Shuffle identity',
                icon: Icons.refresh_rounded,
                onPressed: _shuffle,
              ),
              const SizedBox(height: AppSpace.md),
              MeloPrimaryButton(
                label: 'Continue',
                onPressed: () => Navigator.of(context).push(
                  MaterialPageRoute(builder: (_) => const IntentionSelectionScreen()),
                ),
              ),
              const SizedBox(height: AppSpace.lg),
            ],
          ),
        ),
      ),
    );
  }
}
