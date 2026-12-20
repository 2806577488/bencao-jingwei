import 'package:material_ui/material_ui.dart';

import '../../data/models.dart';
import '../theme.dart';

Color formulaRoleColor(String role) {
  return switch (role) {
    'jun' => AppColors.cinnabarDark,
    'chen' => AppColors.jade,
    'zuo' => AppColors.blue,
    'shi' => AppColors.amber,
    _ => AppColors.textMuted,
  };
}

Color formulaRoleBackground(String role) {
  return switch (role) {
    'jun' => AppColors.cinnabarSoft,
    'chen' => AppColors.jadeSoft,
    'zuo' => AppColors.blueSoft,
    'shi' => AppColors.amberSoft,
    _ => AppColors.paperDark,
  };
}

class FormulaRoleBadge extends StatelessWidget {
  const FormulaRoleBadge({super.key, required this.role, this.size = 24});

  final String role;
  final double size;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: role == 'add' ? size * 1.65 : size,
      height: size,
      alignment: Alignment.center,
      decoration: BoxDecoration(
        color: formulaRoleBackground(role),
        borderRadius: BorderRadius.circular(size * 0.3),
        border: Border.all(color: formulaRoleColor(role).withValues(alpha: 0.24)),
      ),
      child: Text(
        kFormulaRoles[role] ?? role,
        style: serifStyle(size: size * 0.54, color: formulaRoleColor(role), weight: FontWeight.w700, height: 1.0),
      ),
    );
  }
}

/// A titled reading block used by 读方.
class FormulaReadBlock extends StatelessWidget {
  const FormulaReadBlock({super.key, required this.title, required this.text, this.icon, this.accent = AppColors.ink, this.emphasize = false});

  final String title;
  final String text;
  final IconData? icon;
  final Color accent;
  final bool emphasize;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.only(bottom: 18),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Container(width: 3.5, height: 17, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2))),
              const SizedBox(width: 8),
              if (icon != null) ...[Icon(icon, size: 16, color: accent), const SizedBox(width: 6)],
              Text(title, style: serifStyle(size: 18, height: 1.35)),
            ],
          ),
          const SizedBox(height: 7),
          Container(
            width: double.infinity,
            padding: const EdgeInsets.fromLTRB(12, 10, 12, 10),
            decoration: BoxDecoration(
              color: emphasize ? accent.withValues(alpha: 0.055) : AppColors.paper.withValues(alpha: 0.65),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.lineSoft),
            ),
            child: Text(text, style: sansStyle(size: 13.5, color: AppColors.textSoft, height: 1.8)),
          ),
        ],
      ),
    );
  }
}
