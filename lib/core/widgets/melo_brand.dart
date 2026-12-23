import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_theme.dart';

/// The official MELO mark. Always use this widget rather than re-drawing
/// the logo — it wraps the provided brand asset unchanged.
class MeloMark extends StatelessWidget {
  const MeloMark({super.key, this.size = 96});
  final double size;

  @override
  Widget build(BuildContext context) {
    return Image.asset(
      'assets/images/melo_logo.png',
      width: size,
      height: size,
      fit: BoxFit.contain,
      semanticLabel: 'MELO logo',
    );
  }
}

/// Wordmark + tagline, for headers where the full mark would be too heavy.
class MeloWordmark extends StatelessWidget {
  const MeloWordmark({super.key, this.showTagline = false});
  final bool showTagline;

  @override
  Widget build(BuildContext context) {
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        Text('melo', style: AppTextStyles.wordmark),
        if (showTagline) ...[
          const SizedBox(height: AppSpace.xs),
          Text('Leave a little lighter.', style: AppTextStyles.tagline),
        ],
      ],
    );
  }
}

/// Step indicator used across the onboarding / preferences flow.
class MeloProgressDots extends StatelessWidget {
  const MeloProgressDots({super.key, required this.step, required this.total});
  final int step; // 0-indexed
  final int total;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: 'Step ${step + 1} of $total',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: List.generate(total, (i) {
            final active = i == step;
            return AnimatedContainer(
              duration: AppDurations.medium,
              curve: Curves.easeOut,
              margin: const EdgeInsets.symmetric(horizontal: 3),
              width: active ? 20 : 6,
              height: 6,
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                color: active ? AppColors.violet : AppColors.lavenderSoft,
              ),
            );
          }),
        ),
      ),
    );
  }
}
