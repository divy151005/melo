import 'package:flutter/material.dart';
import '../../../core/animations/motion.dart';
import '../../../core/state/session_state.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';

class MessageBubble extends StatelessWidget {
  const MessageBubble({super.key, required this.message, required this.partnerName});
  final ConversationMessage message;
  final String partnerName;

  @override
  Widget build(BuildContext context) {
    if (message.sender == MessageSender.system) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: AppSpace.sm),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 6),
            decoration: BoxDecoration(
              color: AppColors.lavenderSoft,
              borderRadius: BorderRadius.circular(AppRadius.pill),
            ),
            child: Text(
              message.text,
              style: AppTextStyles.caption.copyWith(
                fontWeight: FontWeight.w700,
                color: AppColors.violet,
              ),
            ),
          ),
        ),
      );
    }

    final isMe = message.sender == MessageSender.me;
    final reduce = meloReduceMotion(context);

    return TweenAnimationBuilder<double>(
      tween: Tween(begin: reduce ? 1 : 0, end: 1),
      duration: reduce ? Duration.zero : AppDurations.fast,
      curve: Curves.easeOut,
      builder: (context, t, child) => Opacity(
        opacity: t,
        child: Transform.translate(offset: Offset(0, (1 - t) * 8), child: child),
      ),
      child: Align(
        alignment: isMe ? Alignment.centerRight : Alignment.centerLeft,
        child: ConstrainedBox(
          constraints: BoxConstraints(maxWidth: MediaQuery.of(context).size.width * 0.75),
          child: Semantics(
            label: '${isMe ? 'You' : partnerName} said: ${message.text}',
            child: ExcludeSemantics(
              child: Container(
                margin: const EdgeInsets.symmetric(vertical: 2),
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 12),
                decoration: BoxDecoration(
                  gradient: isMe ? const LinearGradient(colors: AppColors.brandGradient) : null,
                  color: isMe ? null : Colors.white.withOpacity(0.85),
                  borderRadius: BorderRadius.only(
                    topLeft: const Radius.circular(AppRadius.md),
                    topRight: const Radius.circular(AppRadius.md),
                    bottomLeft: Radius.circular(isMe ? AppRadius.md : 4),
                    bottomRight: Radius.circular(isMe ? 4 : AppRadius.md),
                  ),
                  border: isMe ? null : Border.all(color: AppColors.glassBorder),
                  boxShadow: [
                    BoxShadow(
                      color: AppColors.glassShadow,
                      blurRadius: 12,
                      offset: const Offset(0, 6),
                    ),
                  ],
                ),
                child: Text(
                  message.text,
                  style: AppTextStyles.bodyOnGlass.copyWith(
                    color: isMe ? Colors.white : AppColors.ink,
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}
