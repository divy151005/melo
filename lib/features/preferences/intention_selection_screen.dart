import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/mock/mock_data.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import 'topic_selection_screen.dart';

class IntentionSelectionScreen extends StatelessWidget {
  const IntentionSelectionScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();

    return MeloFlowScaffold(
      step: 0,
      totalSteps: 4,
      child: Column(
        children: [
          const StepHeader(
            title: 'What brings you here?',
            subtitle: "Pick whatever fits closest. You can steer once you're talking.",
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
              itemCount: MockData.intentions.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpace.sm),
              itemBuilder: (context, i) {
                final option = MockData.intentions[i];
                return ChoiceCard(
                  label: option.label,
                  emoji: option.emoji,
                  subtitle: option.subtitle,
                  selected: session.intentionId == option.id,
                  onTap: () => session.setIntention(option.id),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.xl),
            child: MeloPrimaryButton(
              label: 'Continue',
              onPressed: session.intentionId == null
                  ? null
                  : () => Navigator.of(context).push(
                        MaterialPageRoute(builder: (_) => const TopicSelectionScreen()),
                      ),
            ),
          ),
        ],
      ),
    );
  }
}
