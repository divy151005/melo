import 'dart:math' as math;
import 'dart:ui' show FontFeature;
import 'package:flutter/material.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';

/// Circular countdown ring + mm:ss readout. The ring is measured against
/// the current "window" (15 min, or whatever the latest extension granted)
/// so it refills visibly after a mutual extension.
class CountdownTimer extends StatelessWidget {
  const CountdownTimer({super.key, required this.secondsRemaining, this.size = 44});

  final int secondsRemaining;
  final double size;

  @override
  Widget build(BuildContext context) {
    final window = SessionState.sessionSecondsInitial;
    final progress = (secondsRemaining / window).clamp(0.0, 1.0);
    final almostOver = secondsRemaining <= 120;
    final minutes = (secondsRemaining ~/ 60).toString().padLeft(2, '0');
    final seconds = (secondsRemaining % 60).toString().padLeft(2, '0');

    return Semantics(
      label: '${secondsRemaining ~/ 60} minutes ${secondsRemaining % 60} seconds remaining',
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            SizedBox(
              width: size,
              height: size,
              child: CustomPaint(
                painter: _RingPainter(
                  progress: progress,
                  color: almostOver ? AppColors.danger : AppColors.violet,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Text(
              '$minutes:$seconds',
              style: AppTextStyles.h3.copyWith(
                color: almostOver ? AppColors.danger : AppColors.ink,
                fontFeatures: const [FontFeature.tabularFigures()],
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter({required this.progress, required this.color});
  final double progress;
  final Color color;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final radius = size.width / 2 - 3;

    final track = Paint()
      ..color = AppColors.lavenderSoft
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawCircle(center, radius, track);

    final arc = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeWidth = 3.5
      ..strokeCap = StrokeCap.round;
    canvas.drawArc(
      Rect.fromCircle(center: center, radius: radius),
      -math.pi / 2,
      2 * math.pi * progress,
      false,
      arc,
    );
  }

  @override
  bool shouldRepaint(covariant _RingPainter oldDelegate) =>
      oldDelegate.progress != progress || oldDelegate.color != color;
}
