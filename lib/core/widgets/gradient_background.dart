import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../animations/motion.dart';
import '../theme/app_colors.dart';

/// A slow, drifting white-first backdrop with soft lavender/blue/pink glow
/// blobs. Every MELO screen sits on this. [intensity] lets hero screens
/// (splash, matching) show a stronger glow while utility screens stay
/// close to plain white. Freezes when Reduce Motion is on.
class GradientBackground extends StatefulWidget {
  const GradientBackground({
    super.key,
    required this.child,
    this.intensity = 1.0,
    this.animate = true,
  });

  final Widget child;
  final double intensity;
  final bool animate;

  @override
  State<GradientBackground> createState() => _GradientBackgroundState();
}

class _GradientBackgroundState extends State<GradientBackground>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 18));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = !widget.animate || meloReduceMotion(context);
    if (reduce) {
      _controller.stop();
      _controller.value = 0;
    } else if (!_controller.isAnimating) {
      _controller.repeat();
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return Stack(
      fit: StackFit.expand,
      children: [
        const ColoredBox(color: AppColors.background),
        RepaintBoundary(
          child: AnimatedBuilder(
            animation: _controller,
            builder: (context, _) => CustomPaint(
              painter: _BlobPainter(
                t: _controller.value * 2 * math.pi,
                intensity: widget.intensity,
              ),
              size: Size.infinite,
            ),
          ),
        ),
        widget.child,
      ],
    );
  }
}

class _BlobPainter extends CustomPainter {
  _BlobPainter({required this.t, required this.intensity});
  final double t;
  final double intensity;

  @override
  void paint(Canvas canvas, Size size) {
    void blob(Offset center, double radius, Color color) {
      final paint = Paint()
        ..shader = RadialGradient(
          colors: [color.withOpacity(0.55 * intensity), color.withOpacity(0.0)],
        ).createShader(Rect.fromCircle(center: center, radius: radius));
      canvas.drawCircle(center, radius, paint);
    }

    final w = size.width;
    final h = size.height;

    blob(Offset(w * 0.18 + math.sin(t) * 14, h * 0.16 + math.cos(t) * 10), w * 0.55,
        AppColors.lavenderSoft);
    blob(Offset(w * 0.9 + math.cos(t * 0.8) * 12, h * 0.28 + math.sin(t * 0.8) * 12), w * 0.5,
        AppColors.skyBlueSoft);
    blob(Offset(w * 0.3 + math.sin(t * 0.6) * 10, h * 0.92 + math.cos(t * 0.6) * 10), w * 0.6,
        AppColors.blushSoft);
  }

  @override
  bool shouldRepaint(covariant _BlobPainter oldDelegate) =>
      oldDelegate.t != t || oldDelegate.intensity != intensity;
}
