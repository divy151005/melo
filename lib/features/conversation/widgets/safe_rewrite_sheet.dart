import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';
import '../../../core/widgets/melo_button.dart';

/// MELO GUARD "Safe Rewrite" flow, in two explicit steps:
///   1. "This message can't be sent." → the person chooses to rewrite.
///   2. The rewrite is SHOWN to them and only sent if they approve.
///
/// In production the rewrite comes from the FastAPI service and the
/// rewritten text is run back through MELO GUARD server-side before
/// delivery — a rewrite never bypasses moderation. Here it is a canned
/// string so the UX can be demonstrated.
class SafeRewriteSheet extends StatefulWidget {
  const SafeRewriteSheet({super.key, required this.onApprove, this.suggestedRewrite});

  final ValueChanged<String> onApprove;
  final String? suggestedRewrite;

  @override
  State<SafeRewriteSheet> createState() => _SafeRewriteSheetState();
}

class _SafeRewriteSheetState extends State<SafeRewriteSheet> {
  static const _mockRewrite =
      "I'd like to keep this respectful. Could we talk about something else?";

  String? _rewrite;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.lg, AppSpace.xl, AppSpace.xl),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: SafeArea(
        top: false,
        child: AnimatedSize(
          duration: AppDurations.fast,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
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
                  const Icon(Icons.shield_moon_rounded, color: AppColors.danger, size: 20),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Semantics(
                      header: true,
                      child: Text("This message can't be sent.", style: AppTextStyles.h3),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                _rewrite == null
                    ? 'MELO GUARD flagged it. Nothing was sent. You can try a respectful rewrite — you\'ll see it first.'
                    : 'Here\'s a respectful version. It only sends if you approve it.',
                style: AppTextStyles.body,
              ),
              if (_rewrite != null) ...[
                const SizedBox(height: AppSpace.lg),
                Container(
                  width: double.infinity,
                  padding: const EdgeInsets.all(AppSpace.md),
                  decoration: BoxDecoration(
                    color: AppColors.surfaceAlt,
                    borderRadius: BorderRadius.circular(AppRadius.md),
                    border: Border.all(color: AppColors.glassBorder),
                  ),
                  child: Row(
                    children: [
                      const Icon(Icons.auto_fix_high_rounded, size: 16, color: AppColors.violet),
                      const SizedBox(width: AppSpace.sm),
                      Expanded(child: Text(_rewrite!, style: AppTextStyles.bodyOnGlass)),
                    ],
                  ),
                ),
              ],
              const SizedBox(height: AppSpace.xl),
              if (_rewrite == null)
                MeloPrimaryButton(
                  label: '✨ Rewrite respectfully',
                  onPressed: () => setState(
                    () => _rewrite = widget.suggestedRewrite ?? _mockRewrite,
                  ),
                )
              else
                MeloPrimaryButton(
                  label: 'Send this version',
                  onPressed: () {
                    final text = _rewrite!;
                    Navigator.of(context).pop();
                    widget.onApprove(text);
                  },
                ),
              const SizedBox(height: AppSpace.xs),
              Center(
                child: MeloSecondaryButton(
                  label: "Don't send",
                  onPressed: () => Navigator.of(context).pop(),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
