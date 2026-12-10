import 'package:material_ui/material_ui.dart';

import 'mk_shape.dart';
import 'mk_surface.dart';
import 'mk_tokens.dart';

export 'mk_motion.dart';
export 'mk_shape.dart';
export 'mk_surface.dart';
export 'mk_tokens.dart';

/// 工作台的两套 Material 主题。固定外壳色值，其余角色由品牌色生成。
abstract final class MkTheme {
  static ThemeData dark() => _dark;
  static ThemeData light() => _light;

  static final _dark = _build(
    ColorScheme.fromSeed(
      brightness: Brightness.dark,
      seedColor: const Color(0xFF00D4FF),
      primary: const Color(0xFF00D4FF),
      onPrimary: const Color(0xFF06131A),
      surface: const Color(0xFF0D1117),
      surfaceContainerLow: MkColorTokens.dark.chromeSurface,
      surfaceContainer: const Color(0xFF141923),
      surfaceContainerHigh: const Color(0xFF1B2230),
      surfaceContainerHighest: const Color(0xFF232C3D),
      onSurface: const Color(0xFFF1F5F9),
      onSurfaceVariant: const Color(0xFF94A3B8),
      error: MkColorTokens.dark.statusError,
    ),
    MkColorTokens.dark,
  );

  static final _light = _build(
    ColorScheme.fromSeed(
      brightness: Brightness.light,
      seedColor: const Color(0xFF2563EB),
      primary: const Color(0xFF2563EB),
      onPrimary: const Color(0xFFFFFFFF),
      surface: const Color(0xFFFFFFFF),
      surfaceContainer: const Color(0xFFF4F6F9),
      surfaceBright: const Color(0xFFFFFFFF),
      surfaceContainerLow: const Color(0xFFF8FAFC),
      surfaceContainerHighest: const Color(0xFFEEF2F7),
      onSurface: const Color(0xFF0F172A),
      onSurfaceVariant: const Color(0xFF475569),
      error: MkColorTokens.light.statusError,
    ),
    MkColorTokens.light,
  );

  static ThemeData _build(ColorScheme scheme, MkColorTokens tokens) {
    final page = SurfaceLevel.page.colorOf(scheme);
    final divider = scheme.onSurface.withValues(alpha: 0.14);
    final elevated = scheme.brightness == Brightness.light
        ? scheme
        : scheme.copyWith(
            surface: scheme.surfaceContainer,
            surfaceContainer: scheme.surfaceContainerHigh,
            surfaceContainerHigh: scheme.surfaceContainerHighest,
            surfaceContainerHighest: const Color(0xFF2C374C),
          );
    return ThemeData(
      colorScheme: scheme,
      scaffoldBackgroundColor: page,
      canvasColor: page,
      cardTheme: CardThemeData(
        color: SurfaceLevel.card.colorOf(scheme),
        shape: MkShape.md,
        elevation: 0,
      ),
      inputDecorationTheme: const InputDecorationThemeData(
        border: MkShape.input,
      ),
      dividerColor: divider,
      dividerTheme: DividerThemeData(color: divider),
      extensions: [tokens, ElevatedColorScheme(elevated)],
    );
  }
}
