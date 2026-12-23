import 'package:flutter/material.dart';
import '../../../core/theme/app_colors.dart';
import '../../../core/theme/app_text_styles.dart';
import '../../../core/theme/app_theme.dart';

const reportCategories = [
  'Sexual content',
  'Harassment',
  'Hate',
  'Threat',
  'Spam',
  'Scam',
  'Inappropriate behavior',
  'Other',
];

/// The "⋯" menu inside a conversation: Report, Block, End Conversation,
/// Safety Help. Report categories swap in-place inside the same sheet so
/// we never touch a context that has already been popped.
class ReportBlockSheet extends StatefulWidget {
  const ReportBlockSheet({
    super.key,
    required this.onReport,
    required this.onBlock,
    required this.onEnd,
    required this.onSafetyHelp,
  });

  final ValueChanged<String> onReport;
  final VoidCallback onBlock;
  final VoidCallback onEnd;
  final VoidCallback onSafetyHelp;

  @override
  State<ReportBlockSheet> createState() => _ReportBlockSheetState();
}

class _ReportBlockSheetState extends State<ReportBlockSheet> {
  bool _choosingCategory = false;

  void _closeThen(VoidCallback action) {
    Navigator.of(context).pop();
    action();
  }

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.fromLTRB(AppSpace.xl, AppSpace.lg, AppSpace.xl, AppSpace.xl),
      decoration: const BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.vertical(top: Radius.circular(AppRadius.lg)),
      ),
      child: SafeArea(
        top: false,
        child: AnimatedSize(
          duration: AppDurations.fast,
          alignment: Alignment.topCenter,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Center(
                child: Container(
                  width: 40,
                  height: 4,
                  margin: const EdgeInsets.only(bottom: AppSpace.lg),
                  decoration: BoxDecoration(
                    color: AppColors.lavenderSoft,
                    borderRadius: BorderRadius.circular(4),
                  ),
                ),
              ),
              if (_choosingCategory) ..._categoryView() else ..._menuView(),
            ],
          ),
        ),
      ),
    );
  }

  List<Widget> _menuView() => [
        Semantics(header: true, child: Text('Safety', style: AppTextStyles.h3)),
        const SizedBox(height: AppSpace.sm),
        _ActionRow(
          icon: Icons.flag_rounded,
          label: 'Report',
          onTap: () => setState(() => _choosingCategory = true),
        ),
        _ActionRow(
          icon: Icons.block_rounded,
          label: 'Block',
          onTap: () => _closeThen(widget.onBlock),
        ),
        _ActionRow(
          icon: Icons.logout_rounded,
          label: 'End conversation',
          onTap: () => _closeThen(widget.onEnd),
        ),
        _ActionRow(
          icon: Icons.health_and_safety_rounded,
          label: 'Safety Help',
          onTap: () => _closeThen(widget.onSafetyHelp),
        ),
      ];

  List<Widget> _categoryView() => [
        Semantics(header: true, child: Text("What's going on?", style: AppTextStyles.h3)),
        const SizedBox(height: AppSpace.xs),
        Text('Pick the closest fit. Reports are reviewed.', style: AppTextStyles.caption),
        const SizedBox(height: AppSpace.md),
        Wrap(
          spacing: AppSpace.sm,
          runSpacing: AppSpace.sm,
          children: reportCategories.map((c) {
            return Semantics(
              button: true,
              label: 'Report: $c',
              child: ExcludeSemantics(
                child: GestureDetector(
                  onTap: () => _closeThen(() => widget.onReport(c)),
                  child: Container(
                    constraints: const BoxConstraints(minHeight: 44),
                    padding: const EdgeInsets.symmetric(horizontal: AppSpace.md, vertical: 10),
                    alignment: Alignment.center,
                    decoration: BoxDecoration(
                      color: AppColors.surfaceAlt,
                      borderRadius: BorderRadius.circular(AppRadius.pill),
                      border: Border.all(color: AppColors.glassBorder),
                    ),
                    child: Text(c, style: AppTextStyles.bodyOnGlass),
                  ),
                ),
              ),
            );
          }).toList(),
        ),
        const SizedBox(height: AppSpace.sm),
        TextButton(
          onPressed: () => setState(() => _choosingCategory = false),
          child: Text('Back', style: AppTextStyles.buttonSecondary),
        ),
      ];
}

class _ActionRow extends StatelessWidget {
  const _ActionRow({required this.icon, required this.label, required this.onTap});
  final IconData icon;
  final String label;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    return InkWell(
      borderRadius: BorderRadius.circular(AppRadius.sm),
      onTap: onTap,
      child: ConstrainedBox(
        constraints: const BoxConstraints(minHeight: 52),
        child: Row(
          children: [
            Icon(icon, size: 20, color: AppColors.inkSoft),
            const SizedBox(width: AppSpace.md),
            Text(label, style: AppTextStyles.bodyOnGlass),
          ],
        ),
      ),
    );
  }
}
