import 'package:material_ui/material_ui.dart';

import '../glass/liquid_glass.dart';
import '../theme/mk_shape.dart';
import '../theme/mk_surface.dart';
import 'mk_control_indicators.dart';

enum MkButtonVariant { primary, secondary, ghost, danger }

enum MkButtonSize { sm, md }

class MkButton extends StatelessWidget {
  const MkButton({
    super.key,
    required this.label,
    required this.onPressed,
    this.icon,
    this.variant = MkButtonVariant.primary,
    this.size = MkButtonSize.md,
    this.glass = false,
    this.loading = false,
  });
  final String label;
  final VoidCallback? onPressed;
  final IconData? icon;
  final MkButtonVariant variant;
  final MkButtonSize size;
  final bool glass, loading;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final (background, foreground) = switch (variant) {
      MkButtonVariant.primary => (colors.primary, colors.onPrimary),
      MkButtonVariant.secondary => (
        SurfaceLevel.block.colorOf(colors),
        colors.onSurface,
      ),
      MkButtonVariant.ghost => (Colors.transparent, colors.onSurface),
      MkButtonVariant.danger => (colors.error, colors.onError),
    };
    final shape = glass ? MkShape.full : MkShape.sm;
    final button = TextButton(
      onPressed: loading ? null : onPressed,
      style: TextButton.styleFrom(
        shape: shape,
        backgroundColor: glass ? Colors.transparent : background,
        foregroundColor: glass
            ? (variant == MkButtonVariant.danger
                  ? colors.error
                  : colors.onSurface)
            : foreground,
        disabledBackgroundColor: glass
            ? Colors.transparent
            : colors.onSurface.withValues(alpha: .08),
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        padding: EdgeInsets.symmetric(
          horizontal: size == MkButtonSize.sm ? 8 : 12,
        ),
        minimumSize: Size(0, size == MkButtonSize.sm ? 28 : 36),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (loading || icon != null) ...[
            if (loading)
              const SizedBox.square(
                dimension: 14,
                child: CircularProgressIndicator(strokeWidth: 2),
              )
            else
              Icon(icon, size: 16),
            const SizedBox(width: 6),
          ],
          Flexible(child: Text(label, overflow: TextOverflow.ellipsis)),
        ],
      ),
    );
    return MkFocusRing(
      shape: shape,
      standsOff: true,
      child: glass ? _pill(context, button) : button,
    );
  }
}

class MkIconButton extends StatelessWidget {
  const MkIconButton({
    super.key,
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.shortcut,
    this.selected = false,
    this.glass = false,
  });
  final IconData icon;
  final String tooltip;
  final String? shortcut;
  final VoidCallback? onPressed;
  final bool selected, glass;

  @override
  Widget build(BuildContext context) {
    final colors = Theme.of(context).colorScheme;
    final button = IconButton(
      icon: Icon(icon),
      iconSize: 18,
      isSelected: selected,
      onPressed: onPressed,
      style: IconButton.styleFrom(
        tapTargetSize: MaterialTapTargetSize.shrinkWrap,
        minimumSize: const Size.square(32),
        padding: const EdgeInsets.all(6),
        foregroundColor: selected ? colors.primary : colors.onSurfaceVariant,
        backgroundColor: selected
            ? colors.primary.withValues(alpha: .14)
            : Colors.transparent,
      ),
    );
    return MkTooltip(
      message: tooltip,
      shortcut: shortcut,
      child: MkFocusRing(
        shape: const StadiumBorder(),
        child: glass ? _pill(context, button) : button,
      ),
    );
  }
}

Widget _pill(BuildContext context, Widget child) => MkGlassPanel(
  radius: MkCorner.full,
  style: LiquidGlassStyle.pill(Theme.of(context).colorScheme),
  child: child,
);
