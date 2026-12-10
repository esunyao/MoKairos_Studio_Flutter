import 'package:material_ui/material_ui.dart';

/// 工作台外壳的语义色。协议画布使用独立的协议色表。
@immutable
class MkColorTokens extends ThemeExtension<MkColorTokens> {
  const MkColorTokens({
    required this.textMuted,
    required this.statusOk,
    required this.statusOkTint,
    required this.statusWarn,
    required this.statusWarnTint,
    required this.statusError,
    required this.statusErrorTint,
    required this.codeBg,
    required this.dotGrid,
    required this.chromeSurface,
    required this.alertScrim,
    this.teamRed = const Color(0xFFEF4444),
    this.teamBlue = const Color(0xFF0284C7),
  });

  static const dark = MkColorTokens(
    textMuted: Color(0xFF64748B),
    statusOk: Color(0xFF22C55E),
    statusOkTint: Color(0x2622C55E),
    statusWarn: Color(0xFFF59E0B),
    statusWarnTint: Color(0x26F59E0B),
    statusError: Color(0xFFEF4444),
    statusErrorTint: Color(0x26EF4444),
    codeBg: Color(0xFF0F141C),
    dotGrid: Color(0x2994A3B8),
    chromeSurface: Color(0xFF10151E),
    alertScrim: Color(0x85000000),
  );

  static const light = MkColorTokens(
    textMuted: Color(0xFF94A3B8),
    statusOk: Color(0xFF16A34A),
    statusOkTint: Color(0x1F16A34A),
    statusWarn: Color(0xFFD97706),
    statusWarnTint: Color(0x1FD97706),
    statusError: Color(0xFFDC2626),
    statusErrorTint: Color(0x1FDC2626),
    codeBg: Color(0xFFF1F5F9),
    dotGrid: Color(0x240F172A),
    chromeSurface: Color(0xFFEAEFF5),
    alertScrim: Color(0x6BE2E8F0),
  );

  final Color textMuted;
  final Color statusOk;
  final Color statusOkTint;
  final Color statusWarn;
  final Color statusWarnTint;
  final Color statusError;
  final Color statusErrorTint;
  final Color codeBg;
  final Color dotGrid;
  final Color chromeSurface;
  final Color alertScrim;
  final Color teamRed;
  final Color teamBlue;

  @override
  MkColorTokens copyWith({
    Color? textMuted,
    Color? statusOk,
    Color? statusOkTint,
    Color? statusWarn,
    Color? statusWarnTint,
    Color? statusError,
    Color? statusErrorTint,
    Color? codeBg,
    Color? dotGrid,
    Color? chromeSurface,
    Color? alertScrim,
    Color? teamRed,
    Color? teamBlue,
  }) => MkColorTokens(
    textMuted: textMuted ?? this.textMuted,
    statusOk: statusOk ?? this.statusOk,
    statusOkTint: statusOkTint ?? this.statusOkTint,
    statusWarn: statusWarn ?? this.statusWarn,
    statusWarnTint: statusWarnTint ?? this.statusWarnTint,
    statusError: statusError ?? this.statusError,
    statusErrorTint: statusErrorTint ?? this.statusErrorTint,
    codeBg: codeBg ?? this.codeBg,
    dotGrid: dotGrid ?? this.dotGrid,
    chromeSurface: chromeSurface ?? this.chromeSurface,
    alertScrim: alertScrim ?? this.alertScrim,
    teamRed: teamRed ?? this.teamRed,
    teamBlue: teamBlue ?? this.teamBlue,
  );

  @override
  MkColorTokens lerp(MkColorTokens? other, double t) {
    if (other == null || identical(this, other)) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    return MkColorTokens(
      textMuted: mix(textMuted, other.textMuted),
      statusOk: mix(statusOk, other.statusOk),
      statusOkTint: mix(statusOkTint, other.statusOkTint),
      statusWarn: mix(statusWarn, other.statusWarn),
      statusWarnTint: mix(statusWarnTint, other.statusWarnTint),
      statusError: mix(statusError, other.statusError),
      statusErrorTint: mix(statusErrorTint, other.statusErrorTint),
      codeBg: mix(codeBg, other.codeBg),
      dotGrid: mix(dotGrid, other.dotGrid),
      chromeSurface: mix(chromeSurface, other.chromeSurface),
      alertScrim: mix(alertScrim, other.alertScrim),
      teamRed: mix(teamRed, other.teamRed),
      teamBlue: mix(teamBlue, other.teamBlue),
    );
  }
}

/// 桌面工作台的逻辑像素尺寸。
abstract final class MkLayoutMetrics {
  static const double topBarHeight = 44;
  static const double toolRailWidth = 44;
  static const double sidebarWidth = 240;
  static const double inspectorWidth = 276;
}

abstract final class MkTypography {
  /// 对齐数值列、坐标与代码的等宽样式，保留宿主文字缩放。
  static TextStyle mono({
    double fontSize = 12,
    FontWeight? fontWeight,
    Color? color,
    bool tabular = true,
  }) => TextStyle(
    fontFamily: 'JetBrainsMono',
    fontSize: fontSize,
    fontWeight: fontWeight,
    color: color,
    fontFeatures: tabular ? const [FontFeature.tabularFigures()] : null,
  );
}
