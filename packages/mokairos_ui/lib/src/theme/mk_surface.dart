import 'package:material_ui/material_ui.dart';

import 'mk_shape.dart';
import 'mk_tokens.dart';

/// 工作台实体表面的层级。最深层继续嵌套时保持 inset。
enum SurfaceLevel {
  page,
  card,
  block,
  inset;

  static SurfaceLevel floatingOf(ColorScheme scheme) =>
      scheme.brightness == Brightness.dark ? block : card;

  SurfaceLevel get next => switch (this) {
    page => card,
    card => block,
    block || inset => inset,
  };

  Color colorOf(ColorScheme scheme) {
    final dark = scheme.brightness == Brightness.dark;
    return switch (this) {
      page => dark ? scheme.surface : scheme.surfaceContainer,
      card => dark ? scheme.surfaceContainer : scheme.surfaceBright,
      block => dark ? scheme.surfaceContainerHigh : scheme.surfaceContainerLow,
      inset => scheme.surfaceContainerHighest,
    };
  }
}

class SurfaceScope extends InheritedWidget {
  const SurfaceScope({super.key, required this.level, required super.child});

  final SurfaceLevel level;

  static SurfaceLevel of(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<SurfaceScope>()?.level ??
      SurfaceLevel.page;

  @override
  bool updateShouldNotify(SurfaceScope oldWidget) => level != oldWidget.level;
}

extension MkBuildContextExt on BuildContext {
  ColorScheme get colorScheme => Theme.of(this).colorScheme;

  MkColorTokens get mkTokens {
    final theme = Theme.of(this);
    return theme.extension<MkColorTokens>() ??
        (theme.brightness == Brightness.dark
            ? MkColorTokens.dark
            : MkColorTokens.light);
  }

  SurfaceLevel get surfaceLevel => SurfaceScope.of(this);
  SurfaceLevel get raisedSurfaceLevel => surfaceLevel.next;
  bool get disableAnimations =>
      MediaQuery.maybeDisableAnimationsOf(this) ?? false;
  Duration motionDuration(Duration duration) =>
      disableAnimations ? Duration.zero : duration;
}

/// 主题创建时固定浮层色板，同一浮层内的嵌套主题不会再次抬升。
@immutable
class ElevatedColorScheme extends ThemeExtension<ElevatedColorScheme> {
  const ElevatedColorScheme(this.colorScheme);
  final ColorScheme colorScheme;

  @override
  ElevatedColorScheme copyWith({ColorScheme? colorScheme}) =>
      ElevatedColorScheme(colorScheme ?? this.colorScheme);

  @override
  ElevatedColorScheme lerp(ElevatedColorScheme? other, double t) =>
      other == null
      ? this
      : ElevatedColorScheme(
          ColorScheme.lerp(colorScheme, other.colorScheme, t),
        );
}

class ElevatedSurfaceTheme extends StatelessWidget {
  const ElevatedSurfaceTheme({super.key, required this.child});
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final elevated = theme.extension<ElevatedColorScheme>()?.colorScheme;
    if (theme.brightness == Brightness.light ||
        elevated == null ||
        elevated == theme.colorScheme) {
      return child;
    }
    final page = SurfaceLevel.page.colorOf(elevated);
    return Theme(
      data: theme.copyWith(
        colorScheme: elevated,
        scaffoldBackgroundColor: page,
        canvasColor: page,
        cardTheme: theme.cardTheme.copyWith(
          color: SurfaceLevel.card.colorOf(elevated),
        ),
      ),
      child: child,
    );
  }
}

/// 卡片背景和传给后代的层级取自同一值，深层控件可自动选色。
class MkSurfaceCard extends StatelessWidget {
  const MkSurfaceCard({
    super.key,
    required this.child,
    this.shape = MkShape.md,
    this.padding = EdgeInsets.zero,
  });

  final Widget child;
  final OutlinedBorder shape;
  final EdgeInsetsGeometry padding;

  @override
  Widget build(BuildContext context) {
    final level = context.raisedSurfaceLevel;
    return Material(
      color: level.colorOf(context.colorScheme),
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: SurfaceScope(
        level: level,
        child: Padding(padding: padding, child: child),
      ),
    );
  }
}

/// 向外偏移时在实底或玻璃边缘外预留 1 dp，再绘制 2 dp 焦点环。
BorderSide mkFocusRingSide(ColorScheme scheme, {bool standsOff = false}) =>
    BorderSide(
      color: scheme.primary,
      width: 2,
      strokeAlign: standsOff ? 2 : BorderSide.strokeAlignInside,
    );

class MkFocusRing extends StatefulWidget {
  const MkFocusRing({
    super.key,
    required this.child,
    this.shape = MkShape.md,
    this.standsOff = false,
  });
  final Widget child;
  final OutlinedBorder shape;
  final bool standsOff;

  @override
  State<MkFocusRing> createState() => _MkFocusRingState();
}

class _MkFocusRingState extends State<MkFocusRing> {
  bool _focused = false;

  @override
  Widget build(BuildContext context) => Focus(
    canRequestFocus: false,
    skipTraversal: true,
    includeSemantics: false,
    onFocusChange: (focused) => setState(() => _focused = focused),
    child: DecoratedBox(
      position: DecorationPosition.foreground,
      decoration: ShapeDecoration(
        shape: widget.shape.copyWith(
          side: _focused
              ? mkFocusRingSide(
                  context.colorScheme,
                  standsOff: widget.standsOff,
                )
              : BorderSide.none,
        ),
      ),
      child: widget.child,
    ),
  );
}
