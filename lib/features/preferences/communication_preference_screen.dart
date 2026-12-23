import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/mock/mock_data.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import '../matching/matching_screen.dart';

class CommunicationPreferenceScreen extends StatelessWidget {
  const CommunicationPreferenceScreen({super.key});

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();

    return MeloFlowScaffold(
      step: 3,
      totalSteps: 4,
      child: Column(
        children: [
          const StepHeader(
            title: 'One last thing',
            subtitle: 'How do you like to show up in a conversation?',
          ),
          Expanded(
            child: ListView.separated(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
              itemCount: MockData.communicationStyles.length,
              separatorBuilder: (_, __) => const SizedBox(height: AppSpace.sm),
              itemBuilder: (context, i) {
                final option = MockData.communicationStyles[i];
                return ChoiceCard(
                  label: option.label,
                  emoji: option.emoji,
                  selected: session.communicationStyleId == option.id,
                  onTap: () => session.setCommunicationStyle(option.id),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(AppSpace.xl),
            child: MeloPrimaryButton(
              label: 'Find someone to talk to',
              onPressed: session.communicationStyleId == null
                  ? null
                  : () => Navigator.of(context).pushReplacement(
                        MaterialPageRoute(builder: (_) => const MatchingScreen()),
                      ),
            ),
          ),
        ],
      ),
    );
  }
}
