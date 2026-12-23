import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/mock/mock_data.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import 'communication_preference_screen.dart';

class DepthSelectionScreen extends StatelessWidget {
  const DepthSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();

    return MeloFlowScaffold(
      step: 2,
      totalSteps: 4,
      child: Column(
        children: [
          const StepHeader(
            title: 'How deep do you want to go?',
            subtitle: "This isn't a mental-health assessment, just a comfort level.",
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
              itemCount: MockData.depths.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpace.sm),
              itemBuilder: (context, i) {
                final option = MockData.depths[i];
                return ChoiceCard(
                  label: option.label,
                  emoji: option.emoji,
                  subtitle: option.subtitle,
                  selected: session.depthId == option.id,
                  onTap: () => session.setDepth(option.id),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.xl),
            child: MeloPrimaryButton(
              label: 'Continue',
              onPressed: session.depthId == null
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const CommunicationPreferenceScreen()),
                      ),
            ),
          ),
        ],
      ),
    );
  }
}
