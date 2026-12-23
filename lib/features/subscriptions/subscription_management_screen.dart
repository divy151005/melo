import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:url_launcher/url_launcher.dart';
import '../../core/models/subscription_models.dart';
import '../../core/state/subscription_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import 'melo_plus_landing_screen.dart';
import 'subscription_auth_sheet.dart';

class SubscriptionManagementScreen extends StatefulWidget {
  const SubscriptionManagementScreen({super.key});

  @override
  State<SubscriptionManagementScreen> createState() => _SubscriptionManagementScreenState();
}

class _SubscriptionManagementScreenState extends State<SubscriptionManagementScreen> {
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      final state = context.read<SubscriptionState>();
      if (state.isSignedIn) {
        await state.refreshEntitlement(syncWithProvider: true);
        await state.loadTransactions();
      }
    });
  }

  String _formatDate(DateTime? dt) {
    if (dt == null) return '—';
    const months = [
      'Jan', 'Feb', 'Mar', 'Apr', 'May', 'Jun',
      'Jul', 'Aug', 'Sep', 'Oct', 'Nov', 'Dec',
    ];
    return '${dt.day} ${months[dt.month - 1]} ${dt.year}';
  }

  Future<void> _openManagement(String rawUrl) async {
    final uri = Uri.tryParse(rawUrl);
    if (uri == null || (uri.scheme != 'https' && uri.scheme != 'http')) return;
    await launchUrl(uri, mode: LaunchMode.externalApplication);
  }

  Future<void> _confirmCancel(SubscriptionEntitlement ent) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        title: Text('Cancel automatic renewal?', style: AppTextStyles.h3),
        content: Text(
          'Your MELO Plus benefits will stay active until ${_formatDate(ent.expiryDate)}. You will not be billed again after that.',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: Text('Keep plan', style: AppTextStyles.buttonSecondary),
          ),
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(true),
            child: Text(
              'Cancel renewal',
              style: AppTextStyles.buttonSecondary.copyWith(color: AppColors.danger),
            ),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final state = context.read<SubscriptionState>();
    final ok = await state.cancelSubscription(cancelAtCycleEnd: true);
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(
      SnackBar(
        content: Text(
          ok
              ? 'Automatic renewal cancelled. Your paid access remains active until expiry.'
              : (state.errorMessage ?? 'Could not cancel right now.'),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<SubscriptionState>();
    final ent = state.entitlement;

    return MeloFlowScaffold(
      child: RefreshIndicator(
        color: AppColors.violet,
        onRefresh: () async {
          if (state.isSignedIn) {
            await state.refreshEntitlement(syncWithProvider: true);
            await state.loadTransactions();
          }
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.md, AppSpace.xl, AppSpace.xl),
          children: [
            Text('Subscription', style: AppTextStyles.h1),
            const SizedBox(height: AppSpace.xs),
            Text(
              'Manage your MELO Plus membership and review your payment history.',
              style: AppTextStyles.body,
            ),
            const SizedBox(height: AppSpace.lg),
            if (!state.isSignedIn)
              GlassCard(
                radius: AppRadius.md,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    Text('Sign in to view your membership', style: AppTextStyles.h3),
                    const SizedBox(height: AppSpace.xs),
                    Text(
                      'Subscriptions stay tied to your private MELO account so you can restore them on any device.',
                      style: AppTextStyles.body,
                    ),
                    const SizedBox(height: AppSpace.md),
                    MeloPrimaryButton(
                      label: 'Sign in or create account',
                      onPressed: () async {
                        final ok = await showSubscriptionAuthSheet(context);
                        if (ok && mounted) {
                          await state.refreshEntitlement(syncWithProvider: true);
                          await state.loadTransactions();
                        }
                      },
                    ),
                  ],
                ),
              )
            else ...[
              GlassCard(
                radius: AppRadius.md,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        Text(ent.planName ?? ent.tier, style: AppTextStyles.h2),
                        _StatusBadge(status: ent.status, label: ent.displayStatus),
                      ],
                    ),
                    const SizedBox(height: AppSpace.md),
                    _Row(label: 'Account', value: state.user?.email ?? '—'),
                    if (ent.provider != null)
                      _Row(label: 'Managed via', value: _providerLabel(ent.provider!)),
                    if (ent.nextBillingDate != null)
                      _Row(label: 'Next billing', value: _formatDate(ent.nextBillingDate)),
                    if (ent.expiryDate != null)
                      _Row(
                        label: ent.status == SubscriptionStatus.cancelled
                            ? 'Access until'
                            : 'Period ends',
                        value: _formatDate(ent.expiryDate),
                      ),
                    if (ent.gracePeriodUntil != null)
                      _Row(
                        label: 'Grace period until',
                        value: _formatDate(ent.gracePeriodUntil),
                      ),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.md),
              if (!ent.isPremium)
                MeloPrimaryButton(
                  label: 'Explore MELO Plus',
                  onPressed: () => Navigator.of(context).push(
                    MaterialPageRoute(builder: (_) => const MeloPlusLandingScreen()),
                  ),
                ),
              if (ent.canCancel) ...[
                const SizedBox(height: AppSpace.sm),
                Center(
                  child: MeloSecondaryButton(
                    label: 'Cancel automatic renewal',
                    onPressed: state.loadingEntitlement ? null : () => _confirmCancel(ent),
                  ),
                ),
              ],
              if (ent.managementUrl != null) ...[
                const SizedBox(height: AppSpace.xs),
                Center(
                  child: MeloSecondaryButton(
                    label: 'Open billing portal',
                    icon: Icons.open_in_new_rounded,
                    onPressed: () => _openManagement(ent.managementUrl!),
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.lg),
              Text('Payment history', style: AppTextStyles.h3),
              const SizedBox(height: AppSpace.sm),
              if (state.transactions.isEmpty)
                GlassCard(
                  padding: const EdgeInsets.all(AppSpace.md),
                  radius: AppRadius.md,
                  child: Text(
                    'No payments recorded yet.',
                    style: AppTextStyles.body,
                    textAlign: TextAlign.center,
                  ),
                )
              else
                ...state.transactions.map(
                  (tx) => Padding(
                    padding: const EdgeInsets.only(bottom: AppSpace.sm),
                    child: GlassCard(
                      padding: const EdgeInsets.all(AppSpace.md),
                      radius: AppRadius.sm,
                      child: Row(
                        children: [
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(tx.displayAmount, style: AppTextStyles.bodyOnGlass),
                                Text(
                                  '${_formatDate(tx.paymentDate)} · ${tx.status}',
                                  style: AppTextStyles.caption,
                                ),
                              ],
                            ),
                          ),
                          Text(
                            _providerLabel(tx.provider),
                            style: AppTextStyles.caption,
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ],
        ),
      ),
    );
  }

  String _providerLabel(String provider) {
    switch (provider) {
      case 'google_play':
        return 'Google Play';
      case 'apple_app_store':
        return 'App Store';
      default:
        return 'Razorpay';
    }
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: [
          Text(label, style: AppTextStyles.body),
          Flexible(
            child: Text(
              value,
              style: AppTextStyles.bodyOnGlass.copyWith(fontWeight: FontWeight.w600),
              textAlign: TextAlign.end,
            ),
          ),
        ],
      ),
    );
  }
}

class _StatusBadge extends StatelessWidget {
  const _StatusBadge({required this.status, required this.label});
  final SubscriptionStatus status;
  final String label;

  @override
  Widget build(BuildContext context) {
    Color color;
    switch (status) {
      case SubscriptionStatus.active:
        color = AppColors.success;
        break;
      case SubscriptionStatus.pending:
      case SubscriptionStatus.pastDue:
        color = AppColors.warning;
        break;
      case SubscriptionStatus.cancelled:
      case SubscriptionStatus.expired:
      case SubscriptionStatus.refunded:
        color = AppColors.danger;
        break;
      case SubscriptionStatus.free:
        color = AppColors.inkFaint;
        break;
    }

    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
      decoration: BoxDecoration(
        color: color.withOpacity(0.14),
        borderRadius: BorderRadius.circular(AppRadius.pill),
      ),
      child: Text(
        label,
        style: AppTextStyles.caption.copyWith(
          color: color,
          fontWeight: FontWeight.w700,
          fontSize: 11.5,
        ),
      ),
    );
  }
}
