import 'dart:ui';
import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/animations/motion.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/gradient_background.dart';
import '../../core/widgets/melo_brand.dart';
import '../../core/widgets/melo_button.dart';
import '../home/home_shell.dart';

enum _Phase { writing, fading, done }

/// "One last question, just for you." The answer is private: it is held in
/// memory only long enough to animate away, then cleared. It is never sent
/// to the backend or to the other person. (A production build must keep
/// that promise end to end — no logging, analytics or cloud sync of this
/// text.)
class PrivateReflectionScreen extends StatefulWidget {
  const PrivateReflectionScreen({super.key});

  @override
  State<PrivateReflectionScreen> createState() => _PrivateReflectionScreenState();
}

class _PrivateReflectionScreenState extends State<PrivateReflectionScreen>
    with SingleTickerProviderStateMixin {
  final _text = TextEditingController();
  late final AnimationController _fade;
  late SessionState _session;
  _Phase _phase = _Phase.writing;
  String _held = '';
  bool _ready = false;

  @override
  void initState() {
    super.initState();
    _fade = AnimationController(vsync: this, duration: const Duration(milliseconds: 2600));
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_ready) return;
    _ready = true;
    _session = context.read<SessionState>();
  }

  @override
  void dispose() {
    // Never leave the text behind, even if the screen is torn down mid-fade.
    _session.privateReflection = null;
    _text.dispose();
    _fade.dispose();
    super.dispose();
  }

  void _letGo() {
    FocusScope.of(context).unfocus();
    final text = _text.text.trim();
    if (text.isEmpty) {
      setState(() => _phase = _Phase.done);
      return;
    }

    _held = text;
    _session.holdReflection(text);
    _fade.duration = Duration(milliseconds: meloReduceMotionNow(context) ? 500 : 2600);
    setState(() => _phase = _Phase.fading);

    _fade.forward(from: 0).whenComplete(() {
      if (!mounted) return;
      _session.clearReflection();
      _text.clear();
      _held = '';
      setState(() => _phase = _Phase.done);
    });
  }

  void _returnHome() {
    Navigator.of(context).pushAndRemoveUntil(
      MaterialPageRoute(builder: (_) => const HomeShell()),
      (route) => false,
    );
  }

  @override
  Widget build(BuildContext context) {
    return PopScope(
      canPop: false,
      child: Scaffold(
        body: GradientBackground(
          intensity: 0.7,
          child: SafeArea(
            child: Center(
              child: SingleChildScrollView(
                padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
                child: AnimatedSwitcher(
                  duration: AppDurations.slow,
                  child: switch (_phase) {
                    _Phase.writing => _buildWriting(),
                    _Phase.fading => _buildFading(),
                    _Phase.done => _buildDone(),
                  },
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }

  Widget _buildWriting() {
    return Column(
      key: const ValueKey('writing'),
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          header: true,
          child: Text(
            'One last question, just for you.',
            style: AppTextStyles.h1,
            textAlign: TextAlign.center,
          ),
        ),
        const SizedBox(height: AppSpace.md),
        Text(
          "What's one thing you want to leave behind tonight?",
          style: AppTextStyles.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpace.xl),
        GlassCard(
          padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: AppSpace.xs),
          child: TextField(
            controller: _text,
            minLines: 3,
            maxLines: 5,
            maxLength: 280,
            textCapitalization: TextCapitalization.sentences,
            style: AppTextStyles.bodyOnGlass,
            decoration: InputDecoration(
              hintText: 'Write it here…',
              hintStyle: AppTextStyles.body.copyWith(color: AppColors.inkFaint),
              border: InputBorder.none,
              counterStyle: AppTextStyles.caption,
            ),
          ),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          "This is just for you. It isn't sent to anyone.",
          style: AppTextStyles.caption,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpace.xl),
        MeloPrimaryButton(label: 'Let it go', onPressed: _letGo),
        TextButton(
          style: TextButton.styleFrom(minimumSize: const Size(48, 48)),
          onPressed: () => setState(() => _phase = _Phase.done),
          child: Text('Skip', style: AppTextStyles.caption),
        ),
      ],
    );
  }

  /// The written thought lifts, blurs and dissolves.
  Widget _buildFading() {
    return SizedBox(
      key: const ValueKey('fading'),
      height: 320,
      child: Center(
        child: AnimatedBuilder(
          animation: _fade,
          builder: (context, _) {
            final t = Curves.easeInOut.transform(_fade.value);
            return Opacity(
              opacity: (1 - t).clamp(0.0, 1.0),
              child: Transform.translate(
                offset: Offset(0, -70 * t),
                child: Transform.scale(
                  scale: 1 + 0.06 * t,
                  child: ImageFiltered(
                    imageFilter: ImageFilter.blur(sigmaX: 0.01 + 7 * t, sigmaY: 0.01 + 7 * t),
                    child: Semantics(
                      liveRegion: true,
                      label: 'Letting it go',
                      child: ExcludeSemantics(
                        child: GlassCard(
                          child: Text(
                            _held,
                            style: AppTextStyles.bodyLarge.copyWith(color: AppColors.ink),
                            textAlign: TextAlign.center,
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }

  Widget _buildDone() {
    return Column(
      key: const ValueKey('done'),
      mainAxisSize: MainAxisSize.min,
      children: [
        const MeloMark(size: 140),
        const SizedBox(height: AppSpace.md),
        Semantics(
          header: true,
          child: Text('Leave a little lighter.', style: AppTextStyles.h1, textAlign: TextAlign.center),
        ),
        const SizedBox(height: AppSpace.sm),
        Text(
          'You can come back whenever you need to.',
          style: AppTextStyles.bodyLarge,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: AppSpace.xxl),
        MeloPrimaryButton(label: 'Return to MELO', onPressed: _returnHome),
      ],
    );
  }
}
