import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_theme.dart';
import 'gradient_background.dart';
import 'melo_brand.dart';

/// Standard flow-screen layout: gradient backdrop, a top row with an
/// optional back button and step dots, then the screen's content.
class MeloFlowScaffold extends StatelessWidget {
  const MeloFlowScaffold({
    super.key,
    required this.child,
    this.step,
    this.totalSteps,
    this.showBack = true,
    this.backgroundIntensity = 0.7,
  });

  final Widget child;
  final int? step;
  final int? totalSteps;
  final bool showBack;
  final double backgroundIntensity;

  @override
  Widget build(BuildContext context) {
    final canGoBack = showBack && Navigator.of(context).canPop();
    return Scaffold(
      backgroundColor: Colors.transparent,
      body: GradientBackground(
        intensity: backgroundIntensity,
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.sm, vertical: AppSpace.xs),
                child: Row(
                  children: [
                    SizedBox(
                      width: 48,
                      height: 48,
                      child: canGoBack
                          ? IconButton(
                              tooltip: 'Back',
                              icon: const Icon(Icons.arrow_back_ios_new_rounded, size: 18),
                              color: AppColors.inkSoft,
                              onPressed: () => Navigator.of(context).maybePop(),
                            )
                          : null,
                    ),
                    Expanded(
                      child: Center(
                        child: step != null && totalSteps != null
                            ? MeloProgressDots(step: step!, total: totalSteps!)
                            : const SizedBox.shrink(),
                      ),
                    ),
                    const SizedBox(width: 48),
                  ],
                ),
              ),
              Expanded(child: child),
            ],
          ),
        ),
      ),
    );
  }
}

/// Screen heading used at the top of each preference step.
class StepHeader extends StatelessWidget {
  const StepHeader({super.key, required this.title, required this.subtitle});
  final String title;
  final String subtitle;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.md, AppSpace.xl, AppSpace.lg),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Semantics(header: true, child: Text(title, style: AppTextStyles.h1)),
          const SizedBox(height: AppSpace.xs),
          Text(subtitle, style: AppTextStyles.body),
        ],
      ),
    );
  }
}

/// A tappable, animated selection card — the workhorse of every
/// intention/depth/preference screen.
class ChoiceCard extends StatelessWidget {
  const ChoiceCard({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
    this.emoji,
    this.subtitle,
  });

  final String label;
  final String? emoji;
  final String? subtitle;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: subtitle == null ? label : '$label. $subtitle',
      child: ExcludeSemantics(
        child: AnimatedContainer(
          duration: AppDurations.fast,
          curve: Curves.easeOut,
          decoration: BoxDecoration(
            borderRadius: BorderRadius.circular(AppRadius.md),
            gradient: selected ? const LinearGradient(colors: AppColors.brandGradient) : null,
            color: selected ? null : Colors.white.withOpacity(0.65),
            border: Border.all(color: selected ? Colors.transparent : AppColors.glassBorder),
            boxShadow: [
              BoxShadow(
                color: selected ? AppColors.violet.withOpacity(0.3) : AppColors.glassShadow,
                blurRadius: selected ? 18 : 10,
                offset: const Offset(0, 6),
              ),
            ],
          ),
          child: Material(
            color: Colors.transparent,
            borderRadius: BorderRadius.circular(AppRadius.md),
            child: InkWell(
              borderRadius: BorderRadius.circular(AppRadius.md),
              onTap: onTap,
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.md),
                child: Row(
                  children: [
                    if (emoji != null) ...[
                      Text(emoji!, style: const TextStyle(fontSize: 20)),
                      const SizedBox(width: AppSpace.sm),
                    ],
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(label, style: AppTextStyles.choice(selected: selected)),
                          if (subtitle != null)
                            Padding(
                              padding: const EdgeInsets.only(top: 2),
                              child: Text(subtitle!,
                                  style: AppTextStyles.choiceSubtitle(selected: selected)),
                            ),
                        ],
                      ),
                    ),
                    if (selected)
                      const Icon(Icons.check_circle_rounded, color: Colors.white, size: 20),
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

/// Pill-shaped chip for multi-select (topics, "what helped").
class ChoiceChipPill extends StatelessWidget {
  const ChoiceChipPill({
    super.key,
    required this.label,
    required this.selected,
    required this.onTap,
  });

  final String label;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      button: true,
      selected: selected,
      label: label,
      child: ExcludeSemantics(
        child: GestureDetector(
          onTap: onTap,
          child: AnimatedContainer(
            duration: AppDurations.fast,
            constraints: const BoxConstraints(minHeight: 44),
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 10),
            alignment: Alignment.center,
            decoration: BoxDecoration(
              borderRadius: BorderRadius.circular(AppRadius.pill),
              gradient: selected ? const LinearGradient(colors: AppColors.brandGradient) : null,
              color: selected ? null : Colors.white.withOpacity(0.65),
              border: Border.all(color: selected ? Colors.transparent : AppColors.glassBorder),
            ),
            child: Text(label, style: AppTextStyles.choice(selected: selected, size: 14)),
          ),
        ),
      ),
    );
  }
}
