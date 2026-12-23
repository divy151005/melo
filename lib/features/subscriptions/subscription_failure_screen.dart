import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';

class SubscriptionFailureScreen extends StatelessWidget {
  const SubscriptionFailureScreen({
    super.key,
    required this.message,
    this.cancelled = false,
  });

  final String message;
  final bool cancelled;

  @override
  Widget build(BuildContext context) {
    final accent = cancelled ? AppColors.violet : AppColors.warning;
    final icon = cancelled ? Icons.close_rounded : Icons.error_outline_rounded;
    final title = cancelled ? 'Checkout closed' : 'Payment not completed';

    return MeloFlowScaffold(
      showBack: false,
      child: Center(
        child: SingleChildScrollView(
          padding: const EdgeInsets.all(AppSpace.xl),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            children: [
            Container(
              width: 72,
              height: 72,
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                color: accent.withOpacity(0.15),
              ),
              child: Icon(icon, color: accent, size: 36),
            ),
            const SizedBox(height: AppSpace.lg),
            Text(title, style: AppTextStyles.h1, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.sm),
            Text(message, style: AppTextStyles.bodyLarge, textAlign: TextAlign.center),
            const SizedBox(height: AppSpace.xl),
            MeloPrimaryButton(
              label: 'Return to plans',
              onPressed: () => Navigator.of(context).maybePop(),
            ),
            const SizedBox(height: AppSpace.sm),
              MeloSecondaryButton(
                label: 'Back to MELO',
                onPressed: () => Navigator.of(context).popUntil((route) => route.isFirst),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
