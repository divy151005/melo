import 'package:flutter/material.dart';
import '../theme/app_colors.dart';
import 'motion.dart';

/// A soft pulsing gradient orb. Used solo on the splash screen and in pairs
/// on the matching screen to represent two anonymous people. When Reduce
/// Motion is on, the pulse freezes but the static glow stays.
class GlowOrb extends StatefulWidget {
  const GlowOrb({
    super.key,
    this.size = 120,
    this.colors = AppColors.orbGradient,
    this.pulse = true,
  });

  final double size;
  final List<Color> colors;
  final bool pulse;

  @override
  State<GlowOrb> createState() => _GlowOrbState();
}

class _GlowOrbState extends State<GlowOrb> with SingleTickerProviderStateMixin {
  late final AnimationController _controller;
  late final Animation<double> _scale;
  late final Animation<double> _glow;

  @override
  void initState() {
    super.initState();
    _controller = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 2600),
    );
    _scale = Tween<double>(begin: 0.94, end: 1.06).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
    _glow = Tween<double>(begin: 0.35, end: 0.65).animate(
      CurvedAnimation(parent: _controller, curve: Curves.easeInOut),
    );
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final reduce = !widget.pulse || meloReduceMotion(context);
    if (reduce) {
      _controller.stop();
      _controller.value = 0.5;
    } else if (!_controller.isAnimating) {
      _controller.repeat(reverse: true);
    }
  }

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _controller,
      builder: (context, _) {
        return Container(
          width: widget.size,
          height: widget.size,
          decoration: BoxDecoration(
            shape: BoxShape.circle,
            gradient: RadialGradient(
              colors: [...widget.colors, widget.colors.last.withOpacity(0)],
              stops: List<double>.generate(
                widget.colors.length + 1,
                (i) => i / widget.colors.length * 0.95,
              ),
            ),
            boxShadow: [
              BoxShadow(
                color: widget.colors.first.withOpacity(_glow.value),
                blurRadius: widget.size * 0.6,
                spreadRadius: widget.size * 0.08,
              ),
            ],
          ),
          transform: Matrix4.identity()..scale(_scale.value),
          transformAlignment: Alignment.center,
        );
      },
    );
  }
}
