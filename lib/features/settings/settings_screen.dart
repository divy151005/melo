import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/models/subscription_models.dart';
import '../../core/state/session_state.dart';
import '../../core/state/subscription_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';
import '../subscriptions/melo_plus_landing_screen.dart';
import '../subscriptions/subscription_auth_sheet.dart';
import '../subscriptions/subscription_management_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  void _info(BuildContext context, String title, String body) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        title: Text(title, style: AppTextStyles.h3),
        content: Text(body, style: AppTextStyles.body),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('OK', style: AppTextStyles.buttonSecondary),
          ),
        ],
      ),
    );
  }

  void _confirmDelete(BuildContext context) {
    showDialog<void>(
      context: context,
      builder: (ctx) => AlertDialog(
        backgroundColor: Colors.white,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(AppRadius.md)),
        title: Text('Delete account?', style: AppTextStyles.h3),
        content: Text(
          'In the full app this starts a deletion request. This prototype has no account or server, so nothing is stored and nothing will be deleted.',
          style: AppTextStyles.body,
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: Text('Close', style: AppTextStyles.buttonSecondary),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final session = context.watch<SessionState>();
    final sub = context.watch<SubscriptionState>();
    final ent = sub.entitlement;

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.lg, AppSpace.xl, AppSpace.xl),
      children: [
        Semantics(header: true, child: Text('Settings', style: AppTextStyles.h1)),
        const SizedBox(height: AppSpace.lg),
        _MeloPlusCard(
          statusLabel: sub.settingsStatusLabel,
          status: ent.status,
          isSignedIn: sub.isSignedIn,
          loading: sub.loadingEntitlement,
          onTap: () {
            Navigator.of(context).push(
              MaterialPageRoute(
                builder: (_) => ent.isPremium || sub.isSignedIn
                    ? const SubscriptionManagementScreen()
                    : const MeloPlusLandingScreen(),
              ),
            );
          },
          onRefresh: sub.isSignedIn
              ? () => sub.refreshEntitlement(syncWithProvider: true)
              : null,
        ),
        const SizedBox(height: AppSpace.md),
        _Group(children: [
          SwitchListTile.adaptive(
            value: session.reduceMotion,
            onChanged: (_) => session.toggleReduceMotion(),
            activeColor: AppColors.violet,
            title: Text('Reduce motion', style: AppTextStyles.bodyOnGlass),
            subtitle: Text(
              'Turns off drifting backgrounds, pulsing glows and most animations.',
              style: AppTextStyles.caption,
            ),
          ),
          SwitchListTile.adaptive(
            value: session.notificationsEnabled,
            onChanged: (_) => session.toggleNotifications(),
            activeColor: AppColors.violet,
            title: Text('Notifications', style: AppTextStyles.bodyOnGlass),
            subtitle: Text('Gentle nudges only. Never to pull you back.', style: AppTextStyles.caption),
          ),
        ]),
        const SizedBox(height: AppSpace.md),
        _Group(children: [
          _Row(
            icon: Icons.person_outline_rounded,
            label: sub.isSignedIn ? 'Account (${sub.user!.email})' : 'Account',
            onTap: () async {
              if (!sub.isSignedIn) {
                await showSubscriptionAuthSheet(
                  context,
                  reason: 'Sign in or create a private MELO account to sync MELO Plus across devices.',
                );
                return;
              }
              _info(
                context,
                'Account',
                'Signed in as: ${sub.user!.email} (private — never shown in chats).\n\nYour anonymous chat identity: ${session.myIdentity ?? 'not created yet'}.',
              );
            },
          ),
          if (sub.isSignedIn)
            _Row(
              icon: Icons.logout_rounded,
              label: 'Sign out',
              onTap: () async {
                await sub.signOut();
                if (!context.mounted) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(content: Text('Signed out of your billing account.')),
                );
              },
            ),
          _Row(
            icon: Icons.auto_awesome_outlined,
            label: 'Explore MELO Plus',
            onTap: () => Navigator.of(context).push(
              MaterialPageRoute(builder: (_) => const MeloPlusLandingScreen()),
            ),
          ),
          _Row(
            icon: Icons.lock_outline_rounded,
            label: 'Privacy',
            onTap: () => _info(
              context,
              'Privacy',
              'MELO is built to collect as little as possible. Conversations are text-only, and your private reflection at the end is never sent anywhere.',
            ),
          ),
          _Row(
            icon: Icons.tune_rounded,
            label: 'Data controls',
            onTap: () => _info(
              context,
              'Data controls',
              'In the full app you will be able to request a copy of your data and ask for it to be deleted. Some safety records may be kept for a limited time where there is a legitimate safety or legal need.',
            ),
          ),
          _Row(
            icon: Icons.delete_outline_rounded,
            label: 'Delete account',
            color: AppColors.danger,
            onTap: () => _confirmDelete(context),
          ),
        ]),
        const SizedBox(height: AppSpace.xl),
        Center(
          child: Text(
            'MELO 0.1.0',
            style: AppTextStyles.caption,
          ),
        ),
      ],
    );
  }
}

class _MeloPlusCard extends StatelessWidget {
  const _MeloPlusCard({
    required this.statusLabel,
    required this.status,
    required this.isSignedIn,
    required this.loading,
    required this.onTap,
    this.onRefresh,
  });

  final String statusLabel;
  final SubscriptionStatus status;
  final bool isSignedIn;
  final bool loading;
  final VoidCallback onTap;
  final VoidCallback? onRefresh;

  @override
  Widget build(BuildContext context) {
    final isActive = status == SubscriptionStatus.active;
    final badgeColor = isActive
        ? AppColors.success
        : (status == SubscriptionStatus.pending || status == SubscriptionStatus.pastDue)
            ? AppColors.warning
            : AppColors.violet;

    return Container(
      decoration: BoxDecoration(
        gradient: isActive
            ? const LinearGradient(colors: AppColors.brandGradient)
            : LinearGradient(
                colors: [
                  Colors.white.withOpacity(0.85),
                  AppColors.lavenderSoft.withOpacity(0.55),
                ],
              ),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(
          color: isActive ? Colors.transparent : AppColors.glassBorder,
        ),
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(AppRadius.md),
        child: InkWell(
          borderRadius: BorderRadius.circular(AppRadius.md),
          onTap: onTap,
          child: Padding(
            padding: const EdgeInsets.all(AppSpace.md),
            child: Row(
              children: [
                Icon(
                  Icons.auto_awesome_rounded,
                  color: isActive ? Colors.white : AppColors.violet,
                  size: 26,
                ),
                const SizedBox(width: AppSpace.md),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'MELO Plus',
                        style: AppTextStyles.h3.copyWith(
                          color: isActive ? Colors.white : AppColors.ink,
                        ),
                      ),
                      const SizedBox(height: 2),
                      Text(
                        statusLabel,
                        style: AppTextStyles.caption.copyWith(
                          color: isActive ? Colors.white.withOpacity(0.92) : badgeColor,
                          fontWeight: FontWeight.w700,
                        ),
                      ),
                    ],
                  ),
                ),
                if (loading)
                  SizedBox(
                    width: 18,
                    height: 18,
                    child: CircularProgressIndicator(
                      strokeWidth: 2,
                      color: isActive ? Colors.white : AppColors.violet,
                    ),
                  )
                else if (onRefresh != null)
                  IconButton(
                    tooltip: 'Refresh subscription status',
                    icon: Icon(
                      Icons.refresh_rounded,
                      color: isActive ? Colors.white : AppColors.inkSoft,
                      size: 20,
                    ),
                    onPressed: onRefresh,
                  ),
                Icon(
                  Icons.chevron_right_rounded,
                  color: isActive ? Colors.white : AppColors.inkFaint,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Material(
      color: Colors.white.withOpacity(0.7),
      clipBehavior: Clip.antiAlias,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(AppRadius.md),
        side: BorderSide(color: AppColors.glassBorder),
      ),
      child: Column(children: children),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.icon, required this.label, required this.onTap, this.color});
  final IconData icon;
  final String label;
  final VoidCallback onTap;
  final Color? color;

  @override
  Widget build(BuildContext context) {
    final c = color ?? AppColors.ink;
    return ListTile(
      leading: Icon(icon, color: color ?? AppColors.inkSoft),
      title: Text(label, style: AppTextStyles.bodyOnGlass.copyWith(color: c)),
      trailing: const Icon(Icons.chevron_right_rounded, color: AppColors.inkFaint),
      onTap: onTap,
    );
  }
}
