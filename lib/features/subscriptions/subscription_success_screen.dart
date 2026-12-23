import 'package:flutter/material.dart';
import '../../core/models/subscription_models.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import 'subscription_management_screen.dart';

class SubscriptionSuccessScreen extends StatelessWidget {
  const SubscriptionSuccessScreen({super.key, required this.entitlement});

  final SubscriptionEntitlement entitlement;

  String _formatDate(DateTime? dt) {
    if (dt == null) return 'Available in Manage Subscription';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  @override
  Widget build(BuildContext context) {
    return MeloFlowScaffold(
      showBack: false,
      backgroundIntensity: 1.0,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.xl, AppSpace.xl, AppSpace.xl),
        children: [
          Center(
            child: Container(
              width: 76,
              height: 76,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: AppColors.success.withOpacity(0.18),
              ),
              child: const Icon(Icons.check_rounded, color: AppColors.success, size: 40),
            ),
          ),
          const SizedBox(height: AppSpace.lg),
          Text(
            'Welcome to MELO Plus.',
            style: AppTextStyles.display,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.sm),
          Text(
            'Thank you for supporting MELO. Your membership is now verified and active.',
            style: AppTextStyles.bodyLarge,
            textAlign: TextAlign.center,
          ),
          const SizedBox(height: AppSpace.xl),
          GlassCard(
            radius: AppRadius.md,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                _DetailRow(label: 'Plan', value: entitlement.planName ?? 'MELO Plus'),
                const SizedBox(height: AppSpace.sm),
                _DetailRow(label: 'Status', value: entitlement.displayStatus),
                if (entitlement.nextBillingDate != null) ...[
                  const SizedBox(height: AppSpace.sm),
                  _DetailRow(
                    label: 'Next billing date',
                    value: _formatDate(entitlement.nextBillingDate),
                  ),
                ],
              ],
            ),
          ),
          const SizedBox(height: AppSpace.md),
          GlassCard(
            radius: AppRadius.md,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('Unlocked for you', style: AppTextStyles.h3),
                const SizedBox(height: AppSpace.sm),
                ...entitlement.unlockedFeatures.map(
                  (f) => Padding(
                    padding: const EdgeInsets.symmetric(vertical: 3),
                    child: Row(
                      children: [
                        const Icon(Icons.auto_awesome_rounded, color: AppColors.violet, size: 17),
                        const SizedBox(width: AppSpace.sm),
                        Expanded(child: Text(f, style: AppTextStyles.bodyOnGlass)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: AppSpace.xl),
          MeloPrimaryButton(
            label: 'Back to MELO',
            onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
          ),
          const SizedBox(height: AppSpace.sm),
          Center(
            child: MeloSecondaryButton(
              label: 'Manage subscription',
              onPressed: () => Navigator.of(context).pushReplacement(
                MaterialPageRoute(builder: (_) => const SubscriptionManagementScreen()),
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _DetailRow extends StatelessWidget {
  const _DetailRow({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisAlignment: MainAxisAlignment.spaceBetween,
      children: [
        Text(label, style: AppTextStyles.body),
        Flexible(
          child: Text(
            value,
            style: AppTextStyles.bodyOnGlass.copyWith(fontWeight: FontWeight.w700),
            textAlign: TextAlign.end,
          ),
        ),
      ],
    );
  }
}
