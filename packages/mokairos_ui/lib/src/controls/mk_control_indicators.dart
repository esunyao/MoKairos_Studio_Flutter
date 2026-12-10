import 'package:material_ui/material_ui.dart';

import '../theme/mk_shape.dart';
import '../theme/mk_surface.dart';
import '../theme/mk_tokens.dart';

class MkSwitch extends StatelessWidget {
  const MkSwitch({super.key, required this.value, required this.onChanged});
  final bool value;
  final ValueChanged<bool>? onChanged;

  @override
  Widget build(BuildContext context) => Switch(
    value: value,
    onChanged: onChanged,
    materialTapTargetSize: MaterialTapTargetSize.shrinkWrap,
  );
}

class MkSlider extends StatelessWidget {
  const MkSlider({
    super.key,
    required this.value,
    required this.onChanged,
    this.min = 0,
    this.max = 1,
    this.divisions,
    this.label,
  });
  final double value, min, max;
  final int? divisions;
  final String? label;
  final ValueChanged<double>? onChanged;

  @override
  Widget build(BuildContext context) => Slider(
    value: value,
    onChanged: onChanged,
    min: min,
    max: max,
    divisions: divisions,
    label: label,
  );
}

/// 保留系统悬停、语义与视口避让，只替换提示浮层外观。
class MkTooltip extends StatelessWidget {
  const MkTooltip({
    super.key,
    required this.message,
    required this.child,
    this.shortcut,
  });
  final String message;
  final String? shortcut;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    return Tooltip(
      message: shortcut == null ? message : '$message  $shortcut',
      waitDuration: const Duration(milliseconds: 450),
      decoration: ShapeDecoration(
        color: SurfaceLevel.floatingOf(colors).colorOf(colors),
        shape: MkShape.sm,
        shadows: [
          BoxShadow(color: colors.shadow.withValues(alpha: .22), blurRadius: 6),
        ],
      ),
      textStyle: theme.textTheme.labelMedium?.copyWith(color: colors.onSurface),
      child: child,
    );
  }
}

enum MkBadgeTone { neutral, primary, ok, warn, error }

class MkBadge extends StatelessWidget {
  const MkBadge({
    super.key,
    required this.label,
    this.tone = MkBadgeTone.neutral,
  });
  final String label;
  final MkBadgeTone tone;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final colors = theme.colorScheme;
    final tokens =
        theme.extension<MkColorTokens>() ??
        (theme.brightness == Brightness.dark
            ? MkColorTokens.dark
            : MkColorTokens.light);
    final (ink, fill) = switch (tone) {
      MkBadgeTone.neutral => (
        colors.onSurfaceVariant,
        colors.surfaceContainerHighest,
      ),
      MkBadgeTone.primary => (
        colors.primary,
        colors.primary.withValues(alpha: .12),
      ),
      MkBadgeTone.ok => (tokens.statusOk, tokens.statusOkTint),
      MkBadgeTone.warn => (tokens.statusWarn, tokens.statusWarnTint),
      MkBadgeTone.error => (tokens.statusError, tokens.statusErrorTint),
    };
    return DecoratedBox(
      decoration: ShapeDecoration(color: fill, shape: MkShape.xs),
      child: Padding(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
        child: Text(
          label,
          style: theme.textTheme.labelSmall?.copyWith(color: ink),
        ),
      ),
    );
  }
}
