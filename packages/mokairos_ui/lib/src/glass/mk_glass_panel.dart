part of 'liquid_glass.dart';

/// 工程外壳的浮层容器。子控件从同一浮层层级继续抬升。
class MkGlassPanel extends StatelessWidget {
  const MkGlassPanel({
    super.key,
    required this.child,
    this.style,
    this.radius = 16,
    this.rim,
  }) : assert(radius >= 0);

  final Widget child;
  final LiquidGlassStyle? style;
  final double radius;
  final LiquidGlassRim? rim;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final mode = LiquidGlassScope.effectiveModeOf(context);
    final shadows = glassMenuShadows(scheme);
    final content = ClipRSuperellipse(
      borderRadius: BorderRadius.circular(radius),
      child: child,
    );
    return SurfaceScope(
      level: SurfaceLevel.floatingOf(scheme),
      child: mode == MkGlassMode.off
          ? _SolidPanel(radius: radius, shadows: shadows, child: content)
          : LiquidGlass(
              style: style ?? LiquidGlassStyle.regular(scheme),
              radius: radius,
              rim: mode == MkGlassMode.ultra ? rim : null,
              shadows: shadows,
              child: content,
            ),
    );
  }
}

class _SolidPanel extends StatelessWidget {
  const _SolidPanel({
    required this.radius,
    required this.shadows,
    this.clipper,
    this.child,
  });

  final double radius;
  final List<BoxShadow> shadows;
  final CustomClipper<Path>? clipper;
  final Widget? child;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final color = SurfaceLevel.floatingOf(scheme).colorOf(scheme);
    if (clipper != null) {
      return ClipPath(
        clipper: clipper,
        child: ColoredBox(color: color, child: child),
      );
    }
    return DecoratedBox(
      decoration: ShapeDecoration(
        color: color,
        shadows: shadows,
        shape: RoundedSuperellipseBorder(
          borderRadius: BorderRadius.circular(radius),
        ),
      ),
      child: child,
    );
  }
}
