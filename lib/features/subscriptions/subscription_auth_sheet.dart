import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/subscription_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../../core/widgets/melo_button.dart';

/// Calm bottom sheet for signing in or creating a private billing account.
/// Returns `true` once the user is authenticated.
Future<bool> showSubscriptionAuthSheet(
  BuildContext context, {
  String reason = 'Sign in to connect your MELO Plus subscription across devices.',
}) async {
  final result = await showModalBottomSheet<bool>(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => _SubscriptionAuthSheet(reason: reason),
  );
  return result == true;
}

class _SubscriptionAuthSheet extends StatefulWidget {
  const _SubscriptionAuthSheet({required this.reason});
  final String reason;

  @override
  State<_SubscriptionAuthSheet> createState() => _SubscriptionAuthSheetState();
}

class _SubscriptionAuthSheetState extends State<_SubscriptionAuthSheet> {
  final _emailController = TextEditingController();
  final _passwordController = TextEditingController();
  bool _createMode = true;
  bool _obscure = true;
  String? _localError;

  @override
  void dispose() {
    _emailController.dispose();
    _passwordController.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    final email = _emailController.text.trim();
    final password = _passwordController.text;
    if (!email.contains('@') || !email.contains('.')) {
      setState(() => _localError = 'Please enter a valid email address.');
      return;
    }
    if (password.length < (_createMode ? 8 : 1)) {
      setState(() => _localError =
          _createMode ? 'Please choose a password with at least 8 characters.' : 'Enter your password.');
      return;
    }
    setState(() => _localError = null);

    final state = context.read<SubscriptionState>();
    final ok = _createMode
        ? await state.register(email: email, password: password)
        : await state.login(email: email, password: password);
    if (!mounted) return;
    if (ok) {
      Navigator.of(context).pop(true);
    } else {
      setState(() => _localError = state.errorMessage ?? 'Please check your details and try again.');
    }
  }

  @override
  Widget build(BuildContext context) {
    final busy = context.watch<SubscriptionState>().authBusy;
    final bottomInset = MediaQuery.of(context).viewInsets.bottom;

    return Container(
      margin: EdgeInsets.only(bottom: bottomInset),
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.lg, AppSpace.xl, AppSpace.xl),
      decoration: const BoxDecoration(
        color: AppColors.background,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Center(
              child: Container(
                width: 40,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.lavenderSoft,
                  borderRadius: BorderRadius.circular(AppRadius.pill),
                ),
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            Text(
              _createMode ? 'Create your MELO account' : 'Sign in to MELO',
              style: AppTextStyles.h2,
            ),
            const SizedBox(height: AppSpace.xs),
            Text(widget.reason, style: AppTextStyles.body),
            const SizedBox(height: AppSpace.sm),
            Container(
              padding: const EdgeInsets.all(AppSpace.sm),
              decoration: BoxDecoration(
                color: AppColors.surfaceAlt,
                borderRadius: BorderRadius.circular(AppRadius.sm),
              ),
              child: Row(
                children: [
                  const Icon(Icons.privacy_tip_outlined, size: 18, color: AppColors.violet),
                  const SizedBox(width: AppSpace.sm),
                  Expanded(
                    child: Text(
                      'Your email stays completely private and is never shown in chats.',
                      style: AppTextStyles.caption.copyWith(color: AppColors.inkSoft),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: AppSpace.lg),
            TextField(
              controller: _emailController,
              enabled: !busy,
              keyboardType: TextInputType.emailAddress,
              autocorrect: false,
              decoration: _inputDecoration('Email address', Icons.email_outlined),
            ),
            const SizedBox(height: AppSpace.md),
            TextField(
              controller: _passwordController,
              enabled: !busy,
              obscureText: _obscure,
              decoration: _inputDecoration('Password', Icons.lock_outline_rounded).copyWith(
                suffixIcon: IconButton(
                  tooltip: _obscure ? 'Show password' : 'Hide password',
                  icon: Icon(
                    _obscure ? Icons.visibility_outlined : Icons.visibility_off_outlined,
                    color: AppColors.inkFaint,
                  ),
                  onPressed: () => setState(() => _obscure = !_obscure),
                ),
              ),
            ),
            if (_localError != null) ...[
              const SizedBox(height: AppSpace.sm),
              Text(
                _localError!,
                style: AppTextStyles.caption.copyWith(color: AppColors.danger),
              ),
            ],
            const SizedBox(height: AppSpace.lg),
            MeloPrimaryButton(
              label: busy
                  ? 'Please wait…'
                  : (_createMode ? 'Create account & continue' : 'Sign in & continue'),
              onPressed: busy ? null : _submit,
            ),
            const SizedBox(height: AppSpace.sm),
            Center(
              child: MeloSecondaryButton(
                label: _createMode ? 'Already have an account? Sign in' : 'New here? Create account',
                onPressed: busy
                    ? null
                    : () => setState(() {
                          _createMode = !_createMode;
                          _localError = null;
                        }),
              ),
            ),
          ],
        ),
      ),
    );
  }

  InputDecoration _inputDecoration(String label, IconData icon) => InputDecoration(
        labelText: label,
        labelStyle: AppTextStyles.body,
        prefixIcon: Icon(icon, color: AppColors.inkFaint, size: 20),
        filled: true,
        fillColor: AppColors.surface,
        border: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: const BorderSide(color: AppColors.lavenderSoft),
        ),
        enabledBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: const BorderSide(color: AppColors.lavenderSoft),
        ),
        focusedBorder: OutlineInputBorder(
          borderRadius: BorderRadius.circular(AppRadius.sm),
          borderSide: const BorderSide(color: AppColors.violet, width: 1.4),
        ),
      );
}
