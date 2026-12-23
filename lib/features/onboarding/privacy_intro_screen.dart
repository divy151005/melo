import 'package:flutter/material.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import 'age_verification_screen.dart';

class _IntroPage {
  const _IntroPage(this.icon, this.title, this.body);
  final IconData icon;
  final String title;
  final String body;
}

const _pages = [
  _IntroPage(
    Icons.visibility_off_rounded,
    'Your identity stays private',
    'No real name, no photo, no followers. You show up as an anonymous identity.',
  ),
  _IntroPage(
    Icons.shield_moon_rounded,
    'Every conversation is guarded',
    "MELO GUARD checks messages for safety before they're delivered, so conversations stay respectful. Text only, on purpose: no photos, video or voice.",
  ),
  _IntroPage(
    Icons.self_improvement_rounded,
    "You're always in control",
    'Leave any time, no explanation needed. A conversation only continues if both people agree.',
  ),
];

class PrivacyIntroScreen extends StatefulWidget {
  const PrivacyIntroScreen({super.key});

  @override
  State<PrivacyIntroScreen> createState() => _PrivacyIntroScreenState();
}

class _PrivacyIntroScreenState extends State<PrivacyIntroScreen> {
  final _controller = PageController();
  int _page = 0;

  @override
  void dispose() {
    _controller.dispose();
    super.dispose();
  }

  void _next() {
    if (_page < _pages.length - 1) {
      _controller.nextPage(duration: AppDurations.medium, curve: Curves.easeOutCubic);
    } else {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const AgeVerificationScreen()));
    }
  }

  @override
  Widget build(BuildContext context) {
    return MeloFlowScaffold(
      step: _page,
      totalSteps: _pages.length,
      showBack: false,
      child: Column(
        children: [
          Expanded(
            child: PageView.builder(
              controller: _controller,
              itemCount: _pages.length,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) {
                final p = _pages[i];
                return SingleChildScrollView(
                  padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
                  child: ConstrainedBox(
                    constraints: BoxConstraints(
                      minHeight: MediaQuery.of(context).size.height * 0.5,
                    ),
                    child: Column(
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [
                        Container(
                          width: 96,
                          height: 96,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: Colors.white.withOpacity(0.7),
                            border: Border.all(color: AppColors.glassBorder),
                            boxShadow: [
                              BoxShadow(
                                color: AppColors.glassShadow,
                                blurRadius: 24,
                                offset: const Offset(0, 12),
                              ),
                            ],
                          ),
                          child: Icon(p.icon, size: 38, color: AppColors.violet),
                        ),
                        const SizedBox(height: AppSpace.xl),
                        Semantics(
                          header: true,
                          child: Text(p.title, textAlign: TextAlign.center, style: AppTextStyles.h1),
                        ),
                        const SizedBox(height: AppSpace.sm),
                        Text(p.body, textAlign: TextAlign.center, style: AppTextStyles.bodyLarge),
                      ],
                    ),
                  ),
                );
              },
            ),
          ),
          Padding(
            padding: const EdgeInsets.fromLTRB(AppSpace.xl, 0, AppSpace.xl, AppSpace.xl),
            child: MeloPrimaryButton(
              label: _page == _pages.length - 1 ? 'Get started' : 'Next',
              onPressed: _next,
            ),
          ),
        ],
      ),
    );
  }
}
