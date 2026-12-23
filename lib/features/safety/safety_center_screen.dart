import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/melo_button.dart';
import 'safety_help_sheet.dart';

class _Section {
  const _Section(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;
}

// NOTE: this copy describes the INTENDED product behaviour. Before launch it
// must match what the shipped system really does, and be reviewed by counsel
// (project instructions §20: LEGAL REVIEW REQUIRED BEFORE PUBLIC LAUNCH).
const _sections = [
  _Section(
    Icons.volunteer_activism_rounded,
    'Community Guidelines',
    'Listen the way you would want to be listened to. No sexual content, harassment, hate, threats, scams, or sharing personal details like phone numbers or addresses. Nobody is ever pressured to continue, and everyone can leave at any time.',
  ),
  _Section(
    Icons.shield_moon_rounded,
    'How MELO moderation works',
    'MELO GUARD checks messages before they are delivered, using rules and AI classifiers, with human review for harder cases. A message that can\'t be sent is never delivered. If one can be said more kindly, you can approve a respectful rewrite first.',
  ),
  _Section(
    Icons.block_rounded,
    'Blocking',
    'Blocking ends the conversation right away. You can do it from the ⋯ menu at any moment, without explaining why.',
  ),
  _Section(
    Icons.flag_rounded,
    'Reporting',
    'Use ⋯ → Report and pick the closest category. Reports can lead to a warning, a temporary restriction, or removal, and people can appeal.',
  ),
  _Section(
    Icons.lock_rounded,
    'Privacy information',
    'You appear only as an anonymous identity: no real name, photo, phone number or exact location. MELO is text-only on purpose. No photos, video, voice or files, which keeps conversations safer and more private.',
  ),
  _Section(
    Icons.verified_user_rounded,
    'Account safety',
    'MELO will never ask for your password or a one-time code. Be careful with links from anyone, and never share personal details you wouldn\'t want a stranger to have.',
  ),
  _Section(
    Icons.tune_rounded,
    'Data controls',
    'In Settings you can manage privacy options and request deletion of your account. Some safety records may be kept for a limited time where there is a legitimate safety or legal need.',
  ),
];

class SafetyCenterScreen extends StatelessWidget {
  const SafetyCenterScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.lg, AppSpace.xl, AppSpace.xl),
      children: [
        Semantics(header: true, child: Text('Safety Center', style: AppTextStyles.h1)),
        const SizedBox(height: AppSpace.sm),
        GlassCard(
          padding: const EdgeInsets.all(AppSpace.md),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Icon(Icons.info_outline_rounded, color: AppColors.violet, size: 20),
              const SizedBox(width: AppSpace.sm),
              Expanded(
                child: Text(
                  'MELO is a peer conversation platform, not professional therapy or emergency medical care.',
                  style: AppTextStyles.bodyOnGlass.copyWith(fontWeight: FontWeight.w600),
                ),
              ),
            ],
          ),
        ),
        const SizedBox(height: AppSpace.md),
        for (final s in _sections) ...[
          _SectionTile(section: s),
          const SizedBox(height: AppSpace.sm),
        ],
        _SectionTile(
          section: const _Section(
            Icons.emergency_rounded,
            'Emergency & safety guidance',
            "If you're in immediate danger, contact your local emergency services. If you're having thoughts of harming yourself, please reach out to someone you trust or a qualified professional.",
          ),
          footer: MeloSecondaryButton(
            label: 'View support lines',
            icon: Icons.health_and_safety_rounded,
            onPressed: () => showSafetyHelpSheet(context),
          ),
        ),
        const SizedBox(height: AppSpace.md),
      ],
    );
  }
}

class _SectionTile extends StatelessWidget {
  const _SectionTile({required this.section, this.footer});
  final _Section section;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.7),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: AppColors.glassBorder),
      ),
      child: Theme(
        data: Theme.of(context).copyWith(dividerColor: Colors.transparent),
        child: ExpansionTile(
          shape: const Border(),
          collapsedShape: const Border(),
          tilePadding: const EdgeInsets.symmetric(horizontal: AppSpace.md),
          childrenPadding: const EdgeInsets.fromLTRB(AppSpace.md, 0, AppSpace.md, AppSpace.md),
          expandedCrossAxisAlignment: CrossAxisAlignment.start,
          leading: Icon(section.icon, color: AppColors.violet, size: 22),
          iconColor: AppColors.violet,
          collapsedIconColor: AppColors.inkFaint,
          title: Text(section.title, style: AppTextStyles.h3.copyWith(fontSize: 15.5)),
          children: [
            Text(section.body, style: AppTextStyles.body),
            if (footer != null) ...[const SizedBox(height: AppSpace.xs), footer!],
          ],
        ),
      ),
    );
  }
}
