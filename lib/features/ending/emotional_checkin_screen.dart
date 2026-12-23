import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/mock/mock_data.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/gradient_background.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import '../reflection/private_reflection_screen.dart';
import '../safety/safety_help_sheet.dart';

const _feelings = [
  ('worse', '😔', 'Worse'),
  ('same', '😐', 'Same'),
  ('better', '🙂', 'A little better'),
  ('much_better', '😊', 'Much better'),
];

/// "How do you feel now?" → "What helped?" Both steps are optional.
class EmotionalCheckinScreen extends StatelessWidget {
  const EmotionalCheckinScreen({super.key});

  void _toReflection(BuildContext context) {
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => const PrivateReflectionScreen()),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();
    final answeredFeeling = session.feelingAfter != null;

    return PopScope(
      canPop: false,
      child: Scaffold(
        body: GradientBackground(
          intensity: 0.6,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
                child: AnimatedSwitcher(
                  duration: AppDurations.medium,
                  child: answeredFeeling
                      ? _WhatHelped(key: const ValueKey('helped'), onDone: () => _toReflection(context))
                      : _HowDoYouFeel(key: const ValueKey('feel'), onSkip: () => _toReflection(context)),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class _HowDoYouFeel extends StatelessWidget {
  const _HowDoYouFeel({super.key, required this.onSkip});
  final VoidCallback onSkip;

  @override
  Widget build(BuildContext context) {
    final session = context.read<SessionState>();

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text('How do you feel now?', style: AppTextStyles.h1, textAlign: TextAlign.center),
        ),
        const SizedBox(height: AppSpace.xl),
        Wrap(
          spacing: AppSpace.md,
          runSpacing: AppSpace.md,
          alignment: WrapAlignment.center,
          children: _feelings.map((f) {
            return Semantics(
              button: true,
              label: f.$3,
              child: ExcludeSemantics(
                child: GestureDetector(
                  onTap: () => session.setFeeling(f.$1),
                  child: SizedBox(
                    width: 76,
                    child: Column(
                      children: [
                        Container(
                          width: 68,
                          height: 68,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.75),
                            border: Border.all(color: AppColors.glassBorder),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.glassShadow,
                                blurRadius: 16,
                                offset: const Offset(0, 8),
                              ),
                            ],
                          ),
                          alignment: Alignment.center,
                          child: Text(f.$2, style: const TextStyle(fontSize: 30)),
                        ),
                        const SizedBox(height: 6),
                        Text(f.$3, style: AppTextStyles.caption, textAlign: TextAlign.center),
                      ],
                    ),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpace.xl),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: onSkip,
          child: Text('Skip', style: AppTextStyles.caption),
        ),
      ],
    );
  }
}

class _WhatHelped extends StatelessWidget {
  const _WhatHelped({super.key, required this.onDone});
  final VoidCallback onDone;

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();
    final feltWorse = session.feelingAfter == 'worse';

    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text('What helped?', style: AppTextStyles.h1, textAlign: TextAlign.center),
        ),
        const SizedBox(height: AppSpace.sm),
        Text('Pick as many as fit, or none.', style: AppTextStyles.body, textAlign: TextAlign.center),
        const SizedBox(height: AppSpace.xl),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          alignment: WrapAlignment.center,
          children: MockData.helpedOptions.map((option) {
            return ChoiceChipPill(
              label: option,
              selected: session.helpedBy.contains(option),
              onTap: () => session.toggleHelpedBy(option),
            );
          }).toList(),
        ),
        if (feltWorse) ...[
          const SizedBox(height: AppSpace.lg),
          Text(
            'Thanks for being honest. If things feel heavy, support is available.',
            style: AppTextStyles.caption.copyWith(color: AppColors.inkSoft),
            textAlign: TextAlign.center,
          ),
          MeloSecondaryButton(
            label: 'View support lines',
            icon: Icons.health_and_safety_rounded,
            onPressed: () => showSafetyHelpSheet(context),
          ),
        ],
        const SizedBox(height: AppSpace.xl),
        SizedBox(
          width: 240,
          child: MeloPrimaryButton(label: 'Continue', onPressed: onDone),
        ),
      ],
    );
  }
}
