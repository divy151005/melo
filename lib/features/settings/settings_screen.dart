import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/state/session_state.dart';
import '../../core/theme/app_colors.dart';
import '../../core/theme/app_text_styles.dart';
import '../../core/theme/app_theme.dart';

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

    return ListView(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.lg, AppSpace.xl, AppSpace.xl),
      children: [
        Semantics(header: true, child: Text('Settings', style: AppTextStyles.h1)),
        const SizedBox(height: AppSpace.lg),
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
            label: 'Account',
            onTap: () => _info(
              context,
              'Account',
              'Your anonymous identity: ${session.myIdentity ?? 'not created yet'}.\n\nMELO never shows a real name, photo, phone number or exact location to other people.',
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
            'MELO prototype 0.1.0 · mock data only',
            style: AppTextStyles.caption,
          ),
        ),
      ],
    );
  }
}

class _Group extends StatelessWidget {
  const _Group({required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    return Container(
      decoration: BoxDecoration(
        color: Colors.white.withOpacity(0.7),
        borderRadius: BorderRadius.circular(AppRadius.md),
        border: Border.all(color: AppColors.glassBorder),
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
