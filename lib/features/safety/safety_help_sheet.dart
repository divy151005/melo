import 'package:flutter/material.dart';
import '../../core/constants/crisis_resources.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/melo_button.dart';

/// Opens the Safety Help sheet. Used from the conversation menu, the
/// Safety Center, the check-in screen, and when MELO GUARD sees a
/// safety-risk signal.
///
/// Tone rules (project instructions §13): don't pretend to be a therapist,
/// don't offer false reassurance, point to a trusted person or qualified
/// professional, and be clear MELO is not emergency or clinical care.
Future<void> showSafetyHelpSheet(BuildContext context) {
  return showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => const _SafetyHelpSheet(),
  );
}

class _SafetyHelpSheet extends StatelessWidget {
  const _SafetyHelpSheet();

  @override
  Widget build(BuildContext context) {
    return ConstrainedBox(
      constraints: BoxConstraints(maxHeight: MediaQuery.of(context).size.height * 0.85),
      child: Container(
        decoration: const BoxDecoration(
          color: Colors.white,
          borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
        ),
        child: SafeArea(
          top: false,
          child: SingleChildScrollView(
            padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.lg, AppSpace.xl, AppSpace.xl),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Center(
                  child: Container(
                    width: 40,
                    height: 4,
                    margin: const EdgeInsets.only(bottom: AppSpace.lg),
                    decoration: BoxDecoration(
                      color: AppColors.lavenderSoft,
                      borderRadius: BorderRadius.circular(4),
                    ),
                  ),
                ),
                Row(
                  children: [
                    const Icon(Icons.health_and_safety_rounded, color: AppColors.violet),
                    const SizedBox(width: AppSpace.sm),
                    Expanded(
                      child: Semantics(
                        header: true,
                        child: Text('Support, if you need it', style: AppTextStyles.h2),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: AppSpace.md),
                Text(
                  "If you're in immediate danger, contact your local emergency services now. "
                  "If you're thinking about harming yourself, please reach out to someone you trust "
                  'or a qualified professional. You deserve real support.',
                  style: AppTextStyles.bodyLarge,
                ),
                const SizedBox(height: AppSpace.lg),
                Text('Showing support for ${CrisisResources.regionLabel}',
                    style: AppTextStyles.caption),
                const SizedBox(height: AppSpace.sm),
                ...CrisisResources.india.map((r) => _ResourceTile(resource: r)),
                const SizedBox(height: AppSpace.md),
                Container(
                  padding: const EdgeInsets.all(AppSpace.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                  ),
                  child: Text(
                    'MELO is a peer conversation platform. It is not professional therapy, '
                    'medical treatment, or an emergency service.',
                    style: AppTextStyles.caption.copyWith(color: AppColors.inkSoft),
                  ),
                ),
                const SizedBox(height: AppSpace.lg),
                MeloPrimaryButton(label: 'Close', onPressed: () => Navigator.of(context).pop()),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _ResourceTile extends StatelessWidget {
  const _ResourceTile({required this.resource});
  final CrisisResource resource;

  @override
  Widget build(BuildContext context) {
    return Semantics(
      label: '${resource.name}, ${resource.number}. ${resource.description}',
      child: ExcludeSemantics(
        child: Container(
          margin: const EdgeInsets.only(bottom: AppSpace.sm),
          padding: const EdgeInsets.all(AppSpace.md),
          decoration: BoxDecoration(
            color: Colors.white,
            borderRadius: BorderRadius.circular(AppRadius.md),
            border: Border.all(color: AppColors.lavenderSoft),
          ),
          child: Row(
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(resource.name, style: AppTextStyles.h3),
                    const SizedBox(height: 2),
                    Text(resource.description, style: AppTextStyles.caption),
                  ],
                ),
              ),
              const SizedBox(width: AppSpace.md),
              Text(
                resource.number,
                style: AppTextStyles.h2.copyWith(color: AppColors.violet),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
