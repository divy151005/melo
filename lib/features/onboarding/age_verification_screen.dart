import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/glass_card.dart';
import '../../core/widgets/melo_button.dart';
import '../../core/widgets/melo_scaffold.dart';
import '../anonymous_identity/identity_creation_screen.dart';

/// PROTOTYPE-ONLY age gate. A self-declaration checkbox is NOT adequate
/// age assurance. A production build needs a real age-assurance approach
/// and server-side enforcement, chosen with legal review (see project
/// instructions §3 and §20).
class AgeVerificationScreen extends StatefulWidget {
  const AgeVerificationScreen({super.key});

  @override
  State<AgeVerificationScreen> createState() => _AgeVerificationScreenState();
}

class _AgeVerificationScreenState extends State<AgeVerificationScreen> {
  bool _checked = false;

  @override
  Widget build(BuildContext context) {
    return MeloFlowScaffold(
      child: SingleChildScrollView(
        padding: const EdgeInsets.symmetric(horizontal: AppSpace.xl),
        child: ConstrainedBox(
          constraints: BoxConstraints(minHeight: MediaQuery.of(context).size.height * 0.65),
          child: Column(
            mainAxisAlignment: MainAxisAlignment.center,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              const Icon(Icons.verified_user_rounded, size: 44, color: AppColors.violet),
              const SizedBox(height: AppSpace.lg),
              Semantics(
                header: true,
                child: Text('MELO is for adults', style: AppTextStyles.h1, textAlign: TextAlign.center),
              ),
              const SizedBox(height: AppSpace.sm),
              Text(
                'You must be 18 or older to use MELO. Conversations here are between real people, and this keeps the space appropriate for everyone in it.',
                textAlign: TextAlign.center,
                style: AppTextStyles.bodyLarge,
              ),
              const SizedBox(height: AppSpace.xl),
              Semantics(
                checked: _checked,
                inMutuallyExclusiveGroup: false,
                label: 'I confirm that I am 18 years of age or older.',
                child: ExcludeSemantics(
                  child: GlassCard(
                    onTap: () => setState(() => _checked = !_checked),
                    child: Row(
                      children: [
                        AnimatedContainer(
                          duration: AppDurations.fast,
                          width: 26,
                          height: 26,
                          decoration: BoxDecoration(
                            shape: BoxShape.circle,
                            color: _checked ? AppColors.violet : Colors.transparent,
                            border: Border.all(
                              color: _checked ? AppColors.violet : AppColors.inkFaint,
                              width: 1.5,
                            ),
                          ),
                          child: _checked
                              ? const Icon(Icons.check_rounded, size: 16, color: Colors.white)
                              : null,
                        ),
                        const SizedBox(width: AppSpace.md),
                        Expanded(
                          child: Text(
                            'I confirm that I am 18 years of age or older.',
                            style: AppTextStyles.bodyOnGlass,
                          ),
                        ),
                      ],
                    ),
                  ),
                ),
              ),
              const SizedBox(height: AppSpace.xl),
              MeloPrimaryButton(
                label: 'Continue',
                onPressed: _checked
                    ? () {
                        context.read<SessionState>().confirmAge();
                        Navigator.of(context).push(
                          MaterialPageRoute(builder: (_) => const IdentityCreationScreen()),
                        );
                      }
                    : null,
              ),
              const SizedBox(height: AppSpace.lg),
            ],
          ),
        ),
      ),
    );
  }
}
