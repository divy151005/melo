import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/subscription_models.dart';
import '../../core/payments/razorpay_checkout_service.dart';
import '../../core/state/subscription_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import 'subscription_failure_screen.dart';
import 'subscription_success_screen.dart';

class SubscriptionCheckoutScreen extends StatefulWidget {
  const SubscriptionCheckoutScreen({
    super.key,
    required this.plan,
    required this.catalog,
  });

  final SubscriptionPlan plan;
  final PlansCatalog catalog;

  @override
  State<SubscriptionCheckoutScreen> createState() => _SubscriptionCheckoutScreenState();
}

class _SubscriptionCheckoutScreenState extends State<SubscriptionCheckoutScreen> {
  final RazorpayCheckoutService _razorpay = RazorpayCheckoutService();
  bool _inProgress = false;
  String? _statusNote;

  @override
  void dispose() {
    _razorpay.dispose();
    super.dispose();
  }

  Future<void> _pay() async {
    if (_inProgress) return;
    setState(() {
      _inProgress = true;
      _statusNote = 'Preparing secure checkout…';
    });

    final state = context.read<SubscriptionState>();
    final created = await state.startSubscriptionCheckout(widget.plan.id);
    if (!mounted) return;

    if (created == null) {
      setState(() => _inProgress = false);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => SubscriptionFailureScreen(
            message: state.errorMessage ??
                'Checkout is temporarily unavailable. Your account has not been charged.',
          ),
        ),
      );
      return;
    }

    if (!_razorpay.isSupported) {
      setState(() => _inProgress = false);
      Navigator.of(context).pushReplacement(
        MaterialPageRoute(
          builder: (_) => const SubscriptionFailureScreen(
            message: 'In-app Razorpay checkout is supported on the Android and iOS apps.',
          ),
        ),
      );
      return;
    }

    setState(() => _statusNote = 'Opening Razorpay checkout…');

    _razorpay.open(
      options: created.checkoutPayload,
      fallbackSubscriptionId: created.providerSubscriptionId,
      onSuccess: (result) async {
        if (!mounted) return;
        setState(() => _statusNote = 'Confirming payment with MELO…');
        final ent = await state.verifyRazorpayPayment(
          providerSubscriptionId: result.subscriptionId,
          providerPaymentId: result.paymentId,
          signature: result.signature,
        );
        if (!mounted) return;
        setState(() => _inProgress = false);

        if (ent != null && ent.isPremium) {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => SubscriptionSuccessScreen(entitlement: ent),
            ),
          );
        } else {
          Navigator.of(context).pushReplacement(
            MaterialPageRoute(
              builder: (_) => SubscriptionFailureScreen(
                message: state.errorMessage ??
                    'Your payment is still pending confirmation. Check Settings in a moment before retrying.',
              ),
            ),
          );
        }
      },
      onFailure: (_, message, cancelled) {
        if (!mounted) return;
        setState(() => _inProgress = false);
        Navigator.of(context).pushReplacement(
          MaterialPageRoute(
            builder: (_) => SubscriptionFailureScreen(
              cancelled: cancelled,
              message: cancelled
                  ? 'You closed checkout before completing payment. Nothing was unlocked and you can try again anytime.'
                  : 'Payment could not be completed right now. No premium plan was activated.',
            ),
          ),
        );
      },
      onExternalWallet: (walletName) {
        if (!mounted) return;
        setState(() => _statusNote = 'Completing payment via $walletName…');
      },
    );
  }

  @override
  Widget build(BuildContext context) {
    final plan = widget.plan;

    return MeloFlowScaffold(
      child: Padding(
        padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.md, AppSpace.xl, AppSpace.xl),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text('Review your plan', style: AppTextStyles.h1),
            const SizedBox(height: AppSpace.xs),
            Text(
              'You will be asked to confirm payment securely through Razorpay (UPI AutoPay or card).',
              style: AppTextStyles.body,
            ),
            const SizedBox(height: AppSpace.lg),
            GlassCard(
              radius: AppRadius.md,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(plan.name, style: AppTextStyles.h3),
                      Text(plan.displayPrice, style: AppTextStyles.h2),
                    ],
                  ),
                  const SizedBox(height: AppSpace.xs),
                  Text(plan.billingPeriodLabel, style: AppTextStyles.caption),
                  const Padding(
                    padding: EdgeInsets.symmetric(vertical: AppSpace.md),
                    child: Divider(color: AppColors.lavenderSoft, height: 1),
                  ),
                  Text(plan.renewalTerms, style: AppTextStyles.body),
                  if (widget.catalog.isTestMode) ...[
                    const SizedBox(height: AppSpace.md),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: AppSpace.md,
                        vertical: AppSpace.xs,
                      ),
                      decoration: BoxDecoration(
                        color: AppColors.lavenderSoft,
                        borderRadius: BorderRadius.circular(AppRadius.sm),
                      ),
                      child: Text(
                        'Razorpay Test Mode · simulated payments only',
                        style: AppTextStyles.caption.copyWith(
                          color: AppColors.violet,
                          fontWeight: FontWeight.w600,
                        ),
                      ),
                    ),
                  ],
                ],
              ),
            ),
            const SizedBox(height: AppSpace.md),
            GlassCard(
              padding: const EdgeInsets.all(AppSpace.md),
              radius: AppRadius.md,
              fillOpacity: 0.65,
              child: Row(
                children: [
                  const Icon(Icons.lock_outline_rounded, color: AppColors.violet, size: 20),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Text(
                      'MELO never sees or stores your card number, CVV, or UPI PIN.',
                      style: AppTextStyles.caption.copyWith(color: AppColors.inkSoft),
                    ),
                  ),
                ],
              ),
            ),
            const Spacer(),
            if (_inProgress && _statusNote != null) ...[
              Center(
                child: Column(
                  children: [
                    const CircularProgressIndicator(color: AppColors.violet),
                    const SizedBox(height: AppSpace.sm),
                    Text(_statusNote!, style: AppTextStyles.caption),
                  ],
                ),
              ),
              const SizedBox(height: AppSpace.md),
            ],
            MeloPrimaryButton(
              label: _inProgress ? 'Processing…' : 'Pay ${plan.displayPrice} with Razorpay',
              icon: Icons.verified_user_outlined,
              onPressed: _inProgress ? null : _pay,
            ),
            const SizedBox(height: AppSpace.sm),
            Center(
              child: MeloSecondaryButton(
                label: 'Go back',
                onPressed: _inProgress ? null : () => Navigator.of(context).maybePop(),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
