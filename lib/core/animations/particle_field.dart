import 'dart:math' as math;
import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'motion.dart';

class _Particle {
  _Particle(this.dx, this.dy, this.size, this.speed, this.phase, this.color);
  final double dx, dy, size, speed, phase;
  final Color color;
}

/// A handful of soft drifting dots — ambient movement for calm screens
/// (home, matching). Kept sparse on purpose so it reads as texture, not
/// decoration. Renders static when Reduce Motion is on.
class ParticleField extends StatefulWidget {
  const ParticleField({super.key, this.count = 10});

  final int count;

  @override
  State<ParticleField> createState() => _ParticleFieldState();
}

class _ParticleFieldState extends State<ParticleField> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final List<_Particle> _particles;

  @override
  void initState() {
    super.initState();
    final rand = math.Random(7);
    final palette = [AppColors.lavender, AppColors.periwinkle, AppColors.blush];
    _particles = List.generate(widget.count, (i) {
      return _Particle(
        rand.nextDouble(),
        rand.nextDouble(),
        rand.nextDouble() * 3 + 2,
        rand.nextDouble() * 0.6 + 0.3,
        rand.nextDouble() * 2 * math.pi,
        palette[i % palette.length],
      );
    });
    _controller = AnimationController(vsync: this, duration: const Duration(seconds: 20));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (meloReduceMotion(context)) {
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
    return IgnorePointer(
      child: AnimatedBuilder(
        animation: _controller,
        builder: (context, _) {
          final t = _controller.value * 2 * math.pi;
          return CustomPaint(
            size: Size.infinite,
            painter: _ParticlePainter(_particles, t),
          );
        },
      ),
    );
  }
}

class _ParticlePainter extends CustomPainter {
  _ParticlePainter(this.particles, this.t);
  final List<_Particle> particles;
  final double t;

  @override
  void paint(Canvas canvas, Size size) {
    for (final p in particles) {
      final drift = math.sin(t * p.speed + p.phase) * 10;
      final offset = Offset(p.dx * size.width, p.dy * size.height + drift);
      final paint = Paint()..color = p.color.withOpacity(0.45);
      canvas.drawCircle(offset, p.size, paint);
    }
  }

  @override
  bool shouldRepaint(covariant _ParticlePainter oldDelegate) => oldDelegate.t != t;
}
