import 'package:flutter/material.dart';
import '../../../core/animations/motion.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/glass_card.dart';

/// Shown around the 2-minute mark. Either end now, or ask to continue —
/// continuing only happens if the other person agrees too.
class AlmostOverBanner extends StatelessWidget {
  const AlmostOverBanner({
    super.key,
    required this.onEnd,
    required this.onContinue,
    required this.waitingForPartner,
    this.partnerRequested = false,
  });

  final VoidCallback onEnd;
  final VoidCallback onContinue;
  final bool waitingForPartner;
  final bool partnerRequested;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.sm),
      child: Semantics(
        liveRegion: true,
        child: GlassCard(
          fillOpacity: 0.85,
          padding: const EdgeInsets.all(AppSpace.md),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(
                partnerRequested && !waitingForPartner
                    ? "They'd like to continue — agree to add 15 min?"
                    : 'Your conversation is almost over.',
                style: AppTextStyles.h3,
              ),
              const SizedBox(height: AppSpace.sm),
              if (waitingForPartner)
                Row(
                  children: [
                    const SizedBox(
                      width: 14,
                      height: 14,
                      child: CircularProgressIndicator(strokeWidth: 2, color: AppColors.violet),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Text('Waiting for them to agree…', style: AppTextStyles.caption),
                    ),
                    TextButton(
                      onPressed: onEnd,
                      style: TextButton.styleFrom(minimumSize: const Size(48, 44)),
                      child: Text('End', style: AppTextStyles.buttonSecondary),
                    ),
                  ],
                )
              else
                Row(
                  children: [
                    Expanded(
                      child: OutlinedButton.icon(
                        onPressed: onEnd,
                        icon: const Icon(Icons.nightlight_round, size: 16),
                        label: const Text('End'),
                        style: OutlinedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          foregroundColor: AppColors.inkSoft,
                          side: const BorderSide(color: AppColors.lavenderSoft),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                      ),
                    ),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      flex: 2,
                      child: ElevatedButton.icon(
                        onPressed: onContinue,
                        icon: const Icon(Icons.handshake_rounded, size: 16),
                        label: const Text('Continue together'),
                        style: ElevatedButton.styleFrom(
                          minimumSize: const Size(48, 48),
                          backgroundColor: AppColors.violet,
                          foregroundColor: Colors.white,
                          elevation: 0,
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-bleed overlay shown when BOTH people have agreed to extend: two
/// indicators drift together, then "BOTH AGREED" and "+15:00".
class BothAgreedOverlay extends StatelessWidget {
  const BothAgreedOverlay({super.key});

  @override
  Widget build(BuildContext context) {
    final reduce = meloReduceMotion(context);

    return Semantics(
      liveRegion: true,
      label: 'Both agreed. Fifteen minutes added.',
      child: ExcludeSemantics(
        child: Container(
          color: Colors.white.withOpacity(0.88),
          alignment: Alignment.center,
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: reduce ? 1 : 0, end: 1),
            duration: reduce ? Duration.zero : AppDurations.slow,
            curve: Curves.easeOutCubic,
            builder: (context, t, _) {
              final gap = (1 - t) * 44;
              return Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  SizedBox(
                    height: 44,
                    width: 140,
                    child: Stack(
                      alignment: Alignment.center,
                      children: [
                        Transform.translate(
                          offset: Offset(-gap - 14, 0),
                          child: const _Dot(colors: [AppColors.lavender, AppColors.violet]),
                        ),
                        Transform.translate(
                          offset: Offset(gap + 14, 0),
                          child: const _Dot(colors: [AppColors.skyBlue, AppColors.periwinkle]),
                        ),
                      ],
                    ),
                  ),
                  const SizedBox(height: AppSpace.md),
                  Opacity(
                    opacity: t,
                    child: Column(
                      children: [
                        Text('BOTH AGREED',
                            style: AppTextStyles.h3.copyWith(letterSpacing: 1.4)),
                        const SizedBox(height: 4),
                        Text('+15:00',
                            style: AppTextStyles.display.copyWith(color: AppColors.violet)),
                      ],
                    ),
                  ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

class _Dot extends StatelessWidget {
  const _Dot({required this.colors});
  final List<Color> colors;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 34,
      height: 34,
      decoration: BoxDecoration(
        shape: BoxShape.circle,
        gradient: LinearGradient(colors: colors),
        boxShadow: [
          BoxShadow(color: colors.first.withOpacity(0.5), blurRadius: 16, spreadRadius: 2),
        ],
      ),
    );
  }
}
