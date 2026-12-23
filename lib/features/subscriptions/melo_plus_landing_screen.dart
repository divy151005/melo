import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/models/subscription_models.dart';
import '../../core/state/subscription_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/melo_brand.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import 'subscription_auth_sheet.dart';
import 'subscription_checkout_screen.dart';
import 'subscription_management_screen.dart';

class MeloPlusLandingScreen extends StatefulWidget {
  const MeloPlusLandingScreen({super.key});

  @override
  State<MeloPlusLandingScreen> createState() => _MeloPlusLandingScreenState();
}

class _MeloPlusLandingScreenState extends State<MeloPlusLandingScreen> {
  String? _selectedPlanId;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      context.read<SubscriptionState>().loadPlans();
    });
  }

  Future<void> _openUrl(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _continue(SubscriptionPlan plan, PlansCatalog catalog) async {
    final state = context.read<SubscriptionState>();
    if (state.isPremium && state.entitlement.status == SubscriptionStatus.active) {
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SubscriptionManagementScreen()),
      );
      return;
    }

    if (!state.isSignedIn) {
      final signedIn = await showSubscriptionAuthSheet(
        context,
        reason: 'Create or sign into a private MELO account so your membership stays with you.',
      );
      if (!signedIn || !mounted) return;
    }

    Navigator.of(context).push(
      MaterialPageRoute(
        builder: (_) => SubscriptionCheckoutScreen(
          plan: plan,
          catalog: catalog,
        ),
      ),
    );
  }

  Future<void> _restore() async {
    final state = context.read<SubscriptionState>();
    if (!state.isSignedIn) {
      final signedIn = await showSubscriptionAuthSheet(
        context,
        reason: 'Sign in with the account you subscribed with to restore MELO Plus.',
      );
      if (!signedIn || !mounted) return;
    }
    final ent = await state.restorePurchases();
    if (!mounted) return;
    final messenger = ScaffoldMessenger.of(context);
    if (ent != null && ent.isPremium) {
      messenger.showSnackBar(
        const SnackBar(content: Text('MELO Plus is active on your account.')),
      );
      Navigator.of(context).push(
        MaterialPageRoute(builder: (_) => const SubscriptionManagementScreen()),
      );
    } else {
      messenger.showSnackBar(
        SnackBar(
          content: Text(
            state.errorMessage ?? 'No active MELO Plus subscription was found on this account.',
          ),
        ),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SubscriptionState>();
    final catalog = state.catalog;
    final plans = catalog?.plans ?? const <SubscriptionPlan>[];

    SubscriptionPlan? selected;
    if (plans.isNotEmpty) {
      selected = plans.firstWhere(
        (p) => p.id == _selectedPlanId,
        orElse: () => plans.firstWhere((p) => p.isAnnual, orElse: () => plans.first),
      );
    }

    return MeloFlowScaffold(
      backgroundIntensity: 0.9,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.sm, AppSpace.xl, AppSpace.xl),
        children: [
          const Center(child: MeloMark(size: 76)),
          const SizedBox(height: AppSpace.md),
          Semantics(
            header: true,
            child: Text(
              'A little more of what makes MELO special.',
              style: AppTextStyles.h1,
              textAlign: TextAlign.center,
            ),
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            'Optional extras for a calmer, more personal space — while every core conversation and safety tool stays free.',
            style: AppTextStyles.body,
            textAlign: TextAlign.center,
          ),
          if (catalog?.isTestMode == true) ...[
            const SizedBox(height: AppSpace.md),
            Center(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
                decoration: BoxDecoration(
                  color: AppColors.lavenderSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
                child: Text(
                  'Test mode · no real charges',
                  style: AppTextStyles.caption.copyWith(
                    color: AppColors.violet,
                    fontWeight: FontWeight.w600,
                  ),
                ),
              ),
            ),
          ],
          const SizedBox(height: AppSpace.lg),
          if (state.loadingPlans && catalog == null)
            const Padding(
              padding: EdgeInsets.symmetric(vertical: AppSpace.xl),
              child: Center(child: CircularProgressIndicator(color: AppColors.violet)),
            )
          else if (catalog == null)
            GlassCard(
              child: Column(
                children: [
                  Text(
                    state.errorMessage ?? 'Could not load plans right now.',
                    style: AppTextStyles.body,
                    textAlign: TextAlign.center,
                  ),
                  const SizedBox(height: AppSpace.md),
                  MeloSecondaryButton(
                    label: 'Try again',
                    icon: Icons.refresh_rounded,
                    onPressed: () => context.read<SubscriptionState>().loadPlans(),
                  ),
                ],
              ),
            )
          else ...[
            ...plans.map(
              (plan) => Padding(
                padding: const EdgeInsets.only(bottom: AppSpace.md),
                child: _PlanCard(
                  plan: plan,
                  selected: selected?.id == plan.id,
                  onTap: () => setState(() => _selectedPlanId = plan.id),
                ),
              ),
            ),
            if (selected != null) ...[
              const SizedBox(height: AppSpace.sm),
              MeloPrimaryButton(
                label: state.isPremium && state.entitlement.status == SubscriptionStatus.active
                    ? 'Manage MELO Plus'
                    : 'Continue with ${selected.displayPrice}',
                icon: Icons.arrow_forward_rounded,
                onPressed: () => _continue(selected!, catalog),
              ),
              const SizedBox(height: AppSpace.xs),
              Text(
                selected.renewalTerms,
                style: AppTextStyles.caption,
                textAlign: TextAlign.center,
              ),
            ],
            const SizedBox(height: AppSpace.lg),
            _ComparisonCard(
              basicFeatures: catalog.basicFeatures,
              plusFeatures: catalog.plusFeatures,
            ),
            const SizedBox(height: AppSpace.md),
            GlassCard(
              padding: const EdgeInsets.all(AppSpace.md),
              radius: AppRadius.md,
              fillOpacity: 0.72,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Icon(Icons.health_and_safety_outlined, color: AppColors.violet, size: 22),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Text(
                      catalog.safetyAlwaysFreeNote,
                      style: AppTextStyles.caption.copyWith(color: AppColors.inkSoft),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            Center(
              child: MeloSecondaryButton(
                label: 'Restore purchases',
                icon: Icons.restore_rounded,
                onPressed: _restore,
              ),
            ),
            const SizedBox(height: AppSpace.xs),
            Wrap(
              alignment: WrapAlignment.center,
              spacing: AppSpace.md,
              children: [
                TextButton(
                  onPressed: () => _openUrl(catalog.termsUrl),
                  child: Text('Terms of Service', style: AppTextStyles.caption),
                ),
                TextButton(
                  onPressed: () => _openUrl(catalog.privacyUrl),
                  child: Text('Privacy Policy', style: AppTextStyles.caption),
                ),
              ],
            ),
          ],
        ],
      ),
    );
  }
}

class _PlanCard extends StatelessWidget {
  const _PlanCard({
    required this.plan,
    required this.selected,
    required this.onTap,
  });

  final SubscriptionPlan plan;
  final bool selected;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return GestureDetector(
      onTap: onTap,
      child: AnimatedContainer(
        duration: AppDurations.fast,
        curve: Curves.easeOut,
        padding: const EdgeInsets.all(AppSpace.lg),
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(AppRadius.md),
          gradient: selected ? const LinearGradient(colors: AppColors.brandGradient) : null,
          color: selected ? null : Colors.white.withOpacity(0.75),
          border: Border.all(
            color: selected ? Colors.transparent : AppColors.glassBorder,
          ),
          boxShadow: [
            BoxShadow(
              color: selected ? AppColors.violet.withOpacity(0.28) : AppColors.glassShadow,
              blurRadius: selected ? 20 : 12,
              offset: const Offset(0, 8),
            ),
          ],
        ),
        child: Row(
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    children: [
                      Text(
                        plan.isAnnual ? 'Annual' : 'Monthly',
                        style: AppTextStyles.h3.copyWith(
                          color: selected ? Colors.white : AppColors.ink,
                        ),
                      ),
                      if (plan.isAnnual) ...[
                        const SizedBox(width: AppSpace.sm),
                        Container(
                          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 2),
                          decoration: BoxDecoration(
                            color: selected
                                ? Colors.white.withOpacity(0.22)
                                : AppColors.lavenderSoft,
                            borderRadius: BorderRadius.circular(AppRadius.pill),
                          ),
                          child: Text(
                            'Best value',
                            style: AppTextStyles.caption.copyWith(
                              fontSize: 11,
                              fontWeight: FontWeight.w700,
                              color: selected ? Colors.white : AppColors.violet,
                            ),
                          ),
                        ),
                      ],
                    ],
                  ),
                  const SizedBox(height: 4),
                  Text(
                    plan.description,
                    style: AppTextStyles.caption.copyWith(
                      color: selected ? Colors.white.withOpacity(0.9) : AppColors.inkFaint,
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(width: AppSpace.md),
            Column(
              crossAxisAlignment: CrossAxisAlignment.end,
              children: [
                Text(
                  plan.displayPrice,
                  style: AppTextStyles.h2.copyWith(
                    color: selected ? Colors.white : AppColors.ink,
                  ),
                ),
                Text(
                  plan.billingPeriodLabel,
                  style: AppTextStyles.caption.copyWith(
                    color: selected ? Colors.white.withOpacity(0.9) : AppColors.inkFaint,
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}

class _ComparisonCard extends StatelessWidget {
  const _ComparisonCard({
    required this.basicFeatures,
    required this.plusFeatures,
  });

  final List<String> basicFeatures;
  final List<String> plusFeatures;

  @override
  Widget build(BuildContext context) {
    return GlassCard(
      padding: const EdgeInsets.all(AppSpace.lg),
      radius: AppRadius.md,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text('MELO Basic · Always free', style: AppTextStyles.h3),
          const SizedBox(height: AppSpace.sm),
          ...basicFeatures.map((f) => _FeatureRow(text: f, accent: false)),
          const Padding(
            padding: EdgeInsets.symmetric(vertical: AppSpace.md),
            child: Divider(color: AppColors.lavenderSoft, height: 1),
          ),
          Text('Included with MELO Plus', style: AppTextStyles.h3.copyWith(color: AppColors.violet)),
          const SizedBox(height: AppSpace.sm),
          ...plusFeatures.map((f) => _FeatureRow(text: f, accent: true)),
        ],
      ),
    );
  }
}

class _FeatureRow extends StatelessWidget {
  const _FeatureRow({required this.text, required this.accent});
  final String text;
  final bool accent;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            accent ? Icons.auto_awesome_rounded : Icons.check_rounded,
            size: 18,
            color: accent ? AppColors.violet : AppColors.success,
          ),
          const SizedBox(width: AppSpace.sm),
          Expanded(child: Text(text, style: AppTextStyles.bodyOnGlass)),
        ],
      ),
    );
  }
}
