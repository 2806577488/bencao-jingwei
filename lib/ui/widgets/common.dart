import 'package:material_ui/material_ui.dart';

import '../../data/catalog.dart';
import '../../data/models.dart';
import '../theme.dart';

EdgeInsets pagePadding(BuildContext context) {
  final w = MediaQuery.sizeOf(context).width;
  if (w >= 1280) return const EdgeInsets.fromLTRB(44, 34, 44, 56);
  if (w >= 760) return const EdgeInsets.fromLTRB(28, 28, 28, 48);
  return const EdgeInsets.fromLTRB(16, 18, 16, 40);
}

class PaperCard extends StatefulWidget {
  const PaperCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(20),
    this.color = AppColors.paperLight,
    this.radius = 18,
    this.borderColor = AppColors.lineSoft,
    this.onTap,
    this.shadow = false,
  });

  final Widget child;
  final EdgeInsetsGeometry padding;
  final Color color;
  final double radius;
  final Color borderColor;
  final VoidCallback? onTap;
  final bool shadow;

  @override
  State<PaperCard> createState() => _PaperCardState();
}

class _PaperCardState extends State<PaperCard> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final radius = BorderRadius.circular(widget.radius);
    final active = _hovered && widget.onTap != null;
    final box = AnimatedContainer(
      duration: const Duration(milliseconds: 160),
      curve: Curves.easeOut,
      decoration: BoxDecoration(
        color: widget.color,
        borderRadius: radius,
        border: Border.all(color: active ? AppColors.inkSoft.withValues(alpha: 0.45) : widget.borderColor),
        boxShadow: [
          if (widget.shadow || active)
            BoxShadow(
              color: AppColors.inkDeep.withValues(alpha: active ? 0.09 : 0.05),
              blurRadius: active ? 24 : 18,
              offset: const Offset(0, 8),
            ),
        ],
      ),
      child: Material(
        color: Colors.transparent,
        borderRadius: radius,
        clipBehavior: Clip.antiAlias,
        child: widget.onTap == null
            ? Padding(padding: widget.padding, child: widget.child)
            : InkWell(
                onTap: widget.onTap,
                onHover: (v) => setState(() => _hovered = v),
                child: Padding(padding: widget.padding, child: widget.child),
              ),
      ),
    );
    if (widget.onTap == null) return box;
    return MouseRegion(
      cursor: SystemMouseCursors.click,
      onEnter: (_) => setState(() => _hovered = true),
      onExit: (_) => setState(() => _hovered = false),
      child: box,
    );
  }
}

class TagBadge extends StatelessWidget {
  const TagBadge({
    super.key,
    required this.label,
    this.background = AppColors.inkMist,
    this.foreground = AppColors.ink,
    this.icon,
    this.fontSize = 12,
    this.padding = const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
  });

  final String label;
  final Color background;
  final Color foreground;
  final IconData? icon;
  final double fontSize;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(color: background, borderRadius: BorderRadius.circular(7)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (icon != null) ...[
            Icon(icon, size: fontSize + 2, color: foreground),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              label,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: sansStyle(size: fontSize, weight: FontWeight.w500, color: foreground, height: 1.35),
            ),
          ),
        ],
      ),
    );
  }
}

/// Small, consistent marker that says this is a separately selectable
/// processed product or regional/species variant (not the base herb).
class VariantBadge extends StatelessWidget {
  const VariantBadge({super.key, required this.herb, this.fontSize = 10.5});

  final HerbData herb;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    if (!herb.isVariant) return const SizedBox.shrink();
    final processed = herb.isProcessedVariant;
    return Tooltip(
      message: [
        herb.variantKindLabel,
        if (herb.parentName != null) '同组：${herb.parentName}',
        if (herb.variantNote != null && herb.variantNote!.isNotEmpty) herb.variantNote!,
      ].join(' · '),
      child: TagBadge(
        label: herb.variantKindLabel,
        icon: processed ? Icons.layers_outlined : Icons.public_outlined,
        background: processed ? AppColors.jadeSoft : AppColors.amberSoft,
        foreground: processed ? AppColors.jade : AppColors.amber,
        fontSize: fontSize,
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      ),
    );
  }
}

class FilterPill extends StatefulWidget {
  const FilterPill({
    super.key,
    required this.label,
    this.selected = false,
    this.onTap,
    this.accent = AppColors.ink,
    this.leading,
    this.tooltip,
    this.dense = false,
    this.muted = false,
    this.trailing,
  });

  final String label;
  final bool selected;
  final VoidCallback? onTap;
  final Color accent;
  final IconData? leading;
  final String? tooltip;
  final bool dense;
  final bool muted;
  final Widget? trailing;

  @override
  State<FilterPill> createState() => _FilterPillState();
}

class _FilterPillState extends State<FilterPill> {
  bool _hovered = false;

  @override
  Widget build(BuildContext context) {
    final enabled = widget.onTap != null;
    final Color bg;
    final Color fg;
    final Color border;
    if (widget.selected) {
      bg = widget.accent;
      fg = AppColors.paperLight;
      border = widget.accent;
    } else if (!enabled || widget.muted) {
      bg = AppColors.paperLight.withValues(alpha: 0.55);
      fg = AppColors.textFaint;
      border = AppColors.lineSoft;
    } else if (_hovered) {
      bg = widget.accent.withValues(alpha: 0.08);
      fg = widget.accent;
      border = widget.accent.withValues(alpha: 0.35);
    } else {
      bg = AppColors.paperLight;
      fg = AppColors.textSoft;
      border = AppColors.line;
    }
    final pad = widget.dense
        ? const EdgeInsets.symmetric(horizontal: 10, vertical: 5)
        : const EdgeInsets.symmetric(horizontal: 12, vertical: 8);
    Widget pill = AnimatedContainer(
      duration: const Duration(milliseconds: 140),
      padding: pad,
      decoration: BoxDecoration(color: bg, borderRadius: BorderRadius.circular(9), border: Border.all(color: border)),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (widget.leading != null) ...[
            Icon(widget.leading, size: widget.dense ? 13 : 14, color: fg),
            const SizedBox(width: 4),
          ],
          Flexible(
            child: Text(
              widget.label,
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
              style: sansStyle(size: widget.dense ? 12 : 13, weight: FontWeight.w500, color: fg, height: 1.35),
            ),
          ),
          if (widget.trailing != null) ...[const SizedBox(width: 5), widget.trailing!],
        ],
      ),
    );
    if (enabled) {
      pill = Material(
        color: Colors.transparent,
        borderRadius: BorderRadius.circular(9),
        clipBehavior: Clip.antiAlias,
        child: InkWell(
          onTap: widget.onTap,
          onHover: (v) => setState(() => _hovered = v),
          child: pill,
        ),
      );
    }
    if (widget.tooltip != null) {
      pill = Tooltip(message: widget.tooltip!, child: pill);
    }
    if (enabled) {
      pill = MouseRegion(cursor: SystemMouseCursors.click, child: pill);
    }
    return pill;
  }
}

class SealMark extends StatelessWidget {
  const SealMark({super.key, this.size = 46, this.char = '本', this.color = AppColors.cinnabar});

  final double size;
  final String char;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: size,
      height: size,
      padding: EdgeInsets.all(size * 0.075),
      decoration: BoxDecoration(
        color: color,
        borderRadius: BorderRadius.circular(size * 0.22),
        boxShadow: [BoxShadow(color: color.withValues(alpha: 0.25), blurRadius: 12, offset: const Offset(0, 4))],
      ),
      child: Container(
        decoration: BoxDecoration(
          borderRadius: BorderRadius.circular(size * 0.15),
          border: Border.all(color: AppColors.paperLight.withValues(alpha: 0.75), width: size * 0.03),
        ),
        alignment: Alignment.center,
        child: Text(
          char,
          style: serifStyle(size: size * 0.52, color: AppColors.paperLight, weight: FontWeight.w700, height: 1.0),
        ),
      ),
    );
  }
}

class PageHeader extends StatelessWidget {
  const PageHeader({super.key, required this.kicker, required this.title, this.subtitle, this.action});

  final String kicker;
  final String title;
  final String? subtitle;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    final isNarrow = MediaQuery.sizeOf(context).width < 680;
    final textBlock = Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(
          kicker,
          style: sansStyle(size: 11.5, weight: FontWeight.w700, color: AppColors.cinnabar, height: 1.4).copyWith(letterSpacing: 1.6),
        ),
        const SizedBox(height: 8),
        Text(title, style: serifStyle(size: isNarrow ? 27 : 32, height: 1.28)),
        if (subtitle != null) ...[
          const SizedBox(height: 10),
          ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 820),
            child: Text(subtitle!, style: sansStyle(size: 14, color: AppColors.textSoft, height: 1.7)),
          ),
        ],
      ],
    );
    if (action == null) return textBlock;
    if (isNarrow) {
      return Column(crossAxisAlignment: CrossAxisAlignment.start, children: [textBlock, const SizedBox(height: 16), action!]);
    }
    return Row(crossAxisAlignment: CrossAxisAlignment.end, children: [
      Expanded(child: textBlock),
      const SizedBox(width: 24),
      action!,
    ]);
  }
}

class SectionTitle extends StatelessWidget {
  const SectionTitle({super.key, required this.title, this.subtitle, this.trailing, this.accent = AppColors.cinnabar});

  final String title;
  final String? subtitle;
  final Widget? trailing;
  final Color accent;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Container(width: 4, height: 18, decoration: BoxDecoration(color: accent, borderRadius: BorderRadius.circular(2))),
        const SizedBox(width: 10),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(title, style: serifStyle(size: 18.5, height: 1.35)),
              if (subtitle != null) ...[
                const SizedBox(height: 2),
                Text(subtitle!, style: sansStyle(size: 12.5, color: AppColors.textMuted, height: 1.5)),
              ],
            ],
          ),
        ),
        if (trailing != null) ...[const SizedBox(width: 12), trailing!],
      ],
    );
  }
}

Color levelColor(int? lv) {
  return switch (lv) {
    3 => AppColors.cinnabar,
    2 => AppColors.amber,
    1 => AppColors.jade,
    _ => AppColors.textFaint,
  };
}

Color levelBackground(int? lv) {
  return switch (lv) {
    3 => AppColors.cinnabarSoft,
    2 => AppColors.amberSoft,
    1 => AppColors.jadeSoft,
    _ => AppColors.paperDark,
  };
}

class LevelDots extends StatelessWidget {
  const LevelDots({super.key, required this.lv, this.showLabel = true, this.size = 7, this.gap = 3});

  final int? lv;
  final bool showLabel;
  final double size;
  final double gap;

  @override
  Widget build(BuildContext context) {
    final value = (lv ?? 0).clamp(0, 3);
    final color = levelColor(lv);
    if (value == 0) {
      return showLabel ? Text('未分级', style: sansStyle(size: 11.5, weight: FontWeight.w500, color: AppColors.textFaint, height: 1.2)) : const SizedBox.shrink();
    }
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        for (var i = 0; i < 3; i++) ...[
          if (i > 0) SizedBox(width: gap),
          Container(
            width: size,
            height: size,
            decoration: BoxDecoration(
              color: i < value ? color : Colors.transparent,
              shape: BoxShape.circle,
              border: Border.all(color: i < value ? color : AppColors.line, width: 1.1),
            ),
          ),
        ],
        if (showLabel) ...[
          const SizedBox(width: 5),
          Text(levelLabel(lv), style: sansStyle(size: 11.5, weight: FontWeight.w500, color: color, height: 1.2)),
        ],
      ],
    );
  }
}

class InfoNote extends StatelessWidget {
  const InfoNote({super.key, required this.text, this.icon = Icons.info_outline_rounded, this.color = AppColors.inkMist, this.iconColor = AppColors.ink, this.padding = const EdgeInsets.all(14)});

  final String text;
  final IconData icon;
  final Color color;
  final Color iconColor;
  final EdgeInsets padding;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: padding,
      decoration: BoxDecoration(color: color, borderRadius: BorderRadius.circular(14)),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Padding(
            padding: const EdgeInsets.only(top: 2),
            child: Icon(icon, size: 17, color: iconColor),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: sansStyle(size: 12.5, color: AppColors.textSoft, height: 1.6))),
        ],
      ),
    );
  }
}

class EmptyPane extends StatelessWidget {
  const EmptyPane({super.key, required this.title, required this.message, this.icon = Icons.spa_outlined, this.action});

  final String title;
  final String message;
  final IconData icon;
  final Widget? action;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 40),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Container(
              width: 60,
              height: 60,
              decoration: const BoxDecoration(color: AppColors.paperDark, shape: BoxShape.circle),
              child: Icon(icon, size: 28, color: AppColors.textMuted),
            ),
            const SizedBox(height: 16),
            Text(title, style: serifStyle(size: 19, height: 1.4)),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 420),
              child: Text(message, textAlign: TextAlign.center, style: sansStyle(size: 13.5, color: AppColors.textMuted, height: 1.7)),
            ),
            if (action != null) ...[const SizedBox(height: 18), action!],
          ],
        ),
      ),
    );
  }
}

class LoadingPane extends StatelessWidget {
  const LoadingPane({super.key, this.message = '正在查阅本地知识库…'});
  final String message;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(48),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const SizedBox(width: 24, height: 24, child: CircularProgressIndicator(strokeWidth: 2.4, color: AppColors.inkSoft)),
            const SizedBox(height: 14),
            Text(message, style: sansStyle(size: 13, color: AppColors.textMuted)),
          ],
        ),
      ),
    );
  }
}

class ErrorPane extends StatelessWidget {
  const ErrorPane({super.key, required this.message, this.onRetry, this.title = '出了一点问题'});
  final String message;
  final VoidCallback? onRetry;
  final String title;

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(32),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const Icon(Icons.error_outline_rounded, color: AppColors.danger, size: 34),
            const SizedBox(height: 12),
            Text(title, style: serifStyle(size: 20)),
            const SizedBox(height: 8),
            ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 520),
              child: Text(message, textAlign: TextAlign.center, style: sansStyle(size: 13.5, color: AppColors.textMuted, height: 1.6)),
            ),
            if (onRetry != null) ...[
              const SizedBox(height: 18),
              OutlinedButton.icon(onPressed: onRetry, icon: const Icon(Icons.refresh_rounded, size: 18), label: const Text('重试')),
            ],
          ],
        ),
      ),
    );
  }
}

void showSnack(BuildContext context, String message, {bool error = false}) {
  final messenger = ScaffoldMessenger.maybeOf(context);
  if (messenger == null) return;
  messenger
    ..hideCurrentSnackBar()
    ..showSnackBar(SnackBar(
      backgroundColor: error ? AppColors.cinnabarDark : AppColors.inkDeep,
      content: Row(
        children: [
          Icon(error ? Icons.error_outline_rounded : Icons.check_circle_outline_rounded, color: AppColors.paperLight, size: 18),
          const SizedBox(width: 10),
          Expanded(child: Text(message)),
        ],
      ),
      duration: const Duration(seconds: 3),
    ));
}

Future<bool> showConfirmDialog(
  BuildContext context, {
  required String title,
  required String message,
  String confirmLabel = '确认',
  bool danger = false,
}) async {
  final result = await showDialog<bool>(
    context: context,
    builder: (ctx) => AlertDialog(
      title: Text(title),
      content: Text(message),
      actions: [
        TextButton(onPressed: () => Navigator.of(ctx).pop(false), child: const Text('取消')),
        FilledButton(
          style: FilledButton.styleFrom(
            backgroundColor: danger ? AppColors.danger : AppColors.ink,
            foregroundColor: AppColors.paperLight,
            padding: const EdgeInsets.symmetric(horizontal: 20, vertical: 13),
          ),
          onPressed: () => Navigator.of(ctx).pop(true),
          child: Text(confirmLabel),
        ),
      ],
    ),
  );
  return result ?? false;
}

class SoftDivider extends StatelessWidget {
  const SoftDivider({super.key, this.height = 1, this.color = AppColors.lineSoft});
  final double height;
  final Color color;

  @override
  Widget build(BuildContext context) => Container(height: height, color: color);
}

/// Dropdown styled like the rest of the paper/ink controls.
Widget appDropdown<T>({
  required T? value,
  required List<DropdownMenuItem<T>> items,
  required ValueChanged<T?> onChanged,
  String? hint,
  bool enabled = true,
  bool isExpanded = true,
}) {
  return DropdownButtonHideUnderline(
    child: DropdownButtonFormField<T>(
      initialValue: value,
      items: items,
      onChanged: enabled ? onChanged : null,
      hint: hint == null ? null : Text(hint, style: sansStyle(size: 13.5, color: AppColors.textFaint)),
      isExpanded: isExpanded,
      dropdownColor: AppColors.paperLight,
      borderRadius: BorderRadius.circular(14),
      icon: const Icon(Icons.keyboard_arrow_down_rounded, color: AppColors.textMuted),
      style: sansStyle(size: 13.5),
    ),
  );
}
