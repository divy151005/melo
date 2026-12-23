import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';

/// Conversations are temporary, so there is deliberately no chat history
/// or inbox here — just a calm explanation. (Public feeds, likes and
/// follower lists are out of scope by design.)
class ConversationsTab extends StatelessWidget {
  const ConversationsTab({super.key});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 80,
              height: 80,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: Colors.white.withOpacity(0.7),
                border: Border.all(color: AppColors.glassBorder),
              ),
              child: const Icon(Icons.hourglass_empty_rounded, size: 32, color: AppColors.violet),
            ),
            const SizedBox(height: AppSpace.lg),
            Semantics(
              header: true,
              child: Text('Nothing to scroll back to', style: AppTextStyles.h2, textAlign: TextAlign.center),
            ),
            const SizedBox(height: AppSpace.sm),
            Text(
              'MELO conversations are temporary, so there is no chat history here. Start a new one from Home whenever you like.',
              style: AppTextStyles.body,
              textAlign: TextAlign.center,
            ),
          ],
        ),
      ),
    );
  }
}
