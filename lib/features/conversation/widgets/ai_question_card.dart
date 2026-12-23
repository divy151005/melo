import 'package:flutter/material.dart';
import '../../../core/animations/motion.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_card.dart';

/// A MELO question floating into the conversation. Questions are selected
/// from the curated bank and validated by MELO GUARD before they appear.
class AiQuestionCard extends StatelessWidget {
  const AiQuestionCard({super.key, required this.question, this.onAnswer});

  final String question;

  /// Shown only on the latest question; focuses the message field.
  final VoidCallback? onAnswer;

  @override
  Widget build(BuildContext context) {
    final reduce = meloReduceMotion(context);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduce ? 1 : 0, end: 1),
      duration: reduce ? Duration.zero : AppDurations.medium,
      curve: Curves.easeOutCubic,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 14), child: child),
      ),
      child: Align(
        alignment: Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 320),
          child: Semantics(
            label: 'MELO asks: $question',
            child: ExcludeSemantics(
              child: GlassCard(
                padding: const EdgeInsets.all(AppSpace.md),
                fillOpacity: 0.78,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded, size: 15, color: AppColors.violet),
                        const SizedBox(width: 6),
                        Text(
                          'MELO asks',
                          style: AppTextStyles.caption.copyWith(
                            color: AppColors.violet,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 6),
                    Text(
                      question,
                      style: AppTextStyles.bodyOnGlass.copyWith(fontWeight: FontWeight.w600),
                    ),
                    if (onAnswer != null) ...[
                      const SizedBox(height: AppSpace.sm),
                      Align(
                        alignment: Alignment.centerRight,
                        child: TextButton(
                          onPressed: onAnswer,
                          style: TextButton.styleFrom(
                            foregroundColor: AppColors.violet,
                            minimumSize: const Size(48, 44),
                          ),
                          child: Text('Answer →', style: AppTextStyles.buttonSecondary),
                        ),
                      ),
                    ],
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
