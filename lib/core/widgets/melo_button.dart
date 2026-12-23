import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import '../theme/app_text_styles.dart';
import '../theme/app_theme.dart';

class MeloPrimaryButton extends StatefulWidget {
  const MeloPrimaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.expand = true,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final bool expand;

  @override
  State<MeloPrimaryButton> createState() => _MeloPrimaryButtonState();
}

class _MeloPrimaryButtonState extends State<MeloPrimaryButton> {
  double _scale = 1;

  void _setPressed(bool pressed) {
    if (widget.onPressed == null) return;
    setState(() => _scale = pressed ? 0.97 : 1);
  }

  @override
  Widget build(BuildContext context) {
    final disabled = widget.onPressed == null;

    return Semantics(
      button: true,
      enabled: !disabled,
      label: widget.label,
      child: ExcludeSemantics(
        child: GestureDetector(
          onTapDown: (_) => _setPressed(true),
          onTapUp: (_) => _setPressed(false),
          onTapCancel: () => _setPressed(false),
          onTap: widget.onPressed,
          child: AnimatedScale(
            scale: _scale,
            duration: AppDurations.fast,
            curve: Curves.easeOut,
            child: Container(
              width: widget.expand ? double.infinity : null,
              constraints: const BoxConstraints(minHeight: 56),
              padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl, vertical: 12),
              decoration: BoxDecoration(
                borderRadius: BorderRadius.circular(AppRadius.pill),
                gradient: disabled ? null : const LinearGradient(colors: AppColors.brandGradient),
                color: disabled ? AppColors.inkFaint.withOpacity(0.25) : null,
                boxShadow: disabled
                    ? null
                    : [
                        BoxShadow(
                          color: AppColors.violet.withOpacity(0.35),
                          blurRadius: 20,
                          offset: const Offset(0, 10),
                        ),
                      ],
              ),
              alignment: Alignment.center,
              child: Row(
                mainAxisSize: MainAxisSize.min,
                children: [
                  if (widget.icon != null) ...[
                    Icon(widget.icon, color: Colors.white, size: 18),
                    const SizedBox(width: AppSpace.sm),
                  ],
                  Flexible(
                    child: Text(widget.label, style: AppTextStyles.button, textAlign: TextAlign.center),
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class MeloSecondaryButton extends StatelessWidget {
  const MeloSecondaryButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
  });

  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;

  @override
  Widget build(BuildContext context) {
    return TextButton(
      onPressed: onPressed,
      style: TextButton.styleFrom(
        foregroundColor: AppColors.violet,
        minimumSize: const Size(48, 48),
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.lg, vertical: AppSpace.sm),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: 17, color: AppColors.violet),
            const SizedBox(width: AppSpace.xs),
          ],
          Text(label, style: AppTextStyles.buttonSecondary),
        ],
      ),
    );
  }
}
