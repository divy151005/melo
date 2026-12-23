import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/mock/mock_data.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import 'depth_selection_screen.dart';

class TopicSelectionScreen extends StatelessWidget {
  const TopicSelectionScreen({super.key});

  void _next(BuildContext context) {
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const DepthSelectionScreen()));
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();

    return MeloFlowScaffold(
      step: 1,
      totalSteps: 4,
      child: Column(
        children: [
          const StepHeader(
            title: 'Anything specific on your mind?',
            subtitle: 'Optional. Choose up to 3 to help steer the questions.',
          ),
          Expanded(
            child: SingleChildScrollView(
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
              child: Wrap(
                spacing: AppSpace.sm,
                runSpacing: AppSpace.sm,
                children: MockData.topics.map((topic) {
                  return ChoiceChipPill(
                    label: topic.label,
                    selected: session.topicIds.contains(topic.id),
                    onTap: () => session.toggleTopic(topic.id),
                  );
                }).toList(),
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.md, AppSpace.xl, AppSpace.md),
            child: Column(
              children: [
                MeloPrimaryButton(label: 'Continue', onPressed: () => _next(context)),
                TextButton(
                  style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
                  onPressed: () => _next(context),
                  child: Text('Skip', style: AppTextStyles.caption),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
