import 'package:flutter/physics.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// 按组件分工从主题入口验证导出，包级入口由集成测试覆盖。
// ignore: avoid_relative_lib_imports
import '../lib/src/theme/mk_theme.dart';

// 独立记录设计稿色值，同时验证 Material 角色与外壳语义色的映射。
const _darkSurfaces = [0xFF0D1117, 0xFF141923, 0xFF1B2230, 0xFF232C3D];
const _lightSurfaces = [0xFFF4F6F9, 0xFFFFFFFF, 0xFFF8FAFC, 0xFFEEF2F7];
const _raisedDark = [0xFF141923, 0xFF1B2230, 0xFF232C3D, 0xFF2C374C];

List<int> _surfaceColors(ColorScheme scheme) => [
  for (final level in SurfaceLevel.values) level.colorOf(scheme).toARGB32(),
];

List<Color> _tokens(MkColorTokens tokens) => [
  tokens.textMuted,
  tokens.statusOk,
  tokens.statusOkTint,
  tokens.statusWarn,
  tokens.statusWarnTint,
  tokens.statusError,
  tokens.statusErrorTint,
  tokens.codeBg,
  tokens.dotGrid,
  tokens.chromeSurface,
  tokens.alertScrim,
  tokens.teamRed,
  tokens.teamBlue,
];

void main() {
  for (final dark in [true, false]) {
    final name = dark ? 'Dark Studio' : 'Light Precision';
    final theme = dark ? MkTheme.dark() : MkTheme.light();
    final base = dark ? _darkSurfaces : _lightSurfaces;

    test('$name 精确色板与 Material 角色', () {
      final scheme = theme.colorScheme;
      final tokens = theme.extension<MkColorTokens>()!;
      expect(scheme.brightness, dark ? Brightness.dark : Brightness.light);
      expect(_surfaceColors(scheme), base);
      expect(
        [
          scheme.primary,
          scheme.onPrimary,
          scheme.onSurface,
          scheme.onSurfaceVariant,
        ].map((c) => c.toARGB32()),
        dark
            ? [0xFF00D4FF, 0xFF06131A, 0xFFF1F5F9, 0xFF94A3B8]
            : [0xFF2563EB, 0xFFFFFFFF, 0xFF0F172A, 0xFF475569],
      );
      expect(
        _tokens(tokens).map((c) => c.toARGB32()),
        dark
            ? [
                0xFF64748B,
                0xFF22C55E,
                0x2622C55E,
                0xFFF59E0B,
                0x26F59E0B,
                0xFFEF4444,
                0x26EF4444,
                0xFF0F141C,
                0x2994A3B8,
                0xFF10151E,
                0x85000000,
                0xFFEF4444,
                0xFF0284C7,
              ]
            : [
                0xFF94A3B8,
                0xFF16A34A,
                0x1F16A34A,
                0xFFD97706,
                0x1FD97706,
                0xFFDC2626,
                0x1FDC2626,
                0xFFF1F5F9,
                0x240F172A,
                0xFFEAEFF5,
                0x6BE2E8F0,
                0xFFEF4444,
                0xFF0284C7,
              ],
      );
      expect(scheme.error, tokens.statusError);
      if (dark) expect(scheme.surfaceContainerLow, tokens.chromeSurface);
      expect(theme.scaffoldBackgroundColor.toARGB32(), base.first);
      expect(
        theme.dividerTheme.color,
        scheme.onSurface.withValues(alpha: 0.14),
      );
      expect(
        SurfaceLevel.floatingOf(scheme),
        dark ? SurfaceLevel.block : SurfaceLevel.card,
      );
    });

    testWidgets('$name 卡片逐级抬升并在 inset 封顶', (tester) async {
      final levels = <SurfaceLevel>[];
      Widget stack(int depth) => Builder(
        builder: (context) {
          levels.add(context.surfaceLevel);
          return depth == 4
              ? const SizedBox()
              : MkSurfaceCard(child: stack(depth + 1));
        },
      );
      await tester.pumpWidget(Theme(data: theme, child: stack(0)));
      expect(levels, [...SurfaceLevel.values, SurfaceLevel.inset]);
      final cards = tester.widgetList<Material>(find.byType(Material));
      expect(cards.map((card) => card.color!.toARGB32()), [
        ...base.skip(1),
        base.last,
      ]);
      for (final card in cards) {
        expect(card.shape, MkShape.md);
        expect(
          (card.shape! as RoundedSuperellipseBorder).side,
          BorderSide.none,
        );
      }
    });

    testWidgets('$name 局部浮层色板与重复嵌套', (tester) async {
      final schemes = <ColorScheme>[];
      Widget sample([Widget child = const SizedBox()]) => Builder(
        builder: (context) {
          schemes.add(context.colorScheme);
          expect(context.mkTokens, same(theme.extension<MkColorTokens>()));
          expect(
            Theme.of(context).scaffoldBackgroundColor,
            SurfaceLevel.page.colorOf(context.colorScheme),
          );
          return child;
        },
      );
      await tester.pumpWidget(
        Theme(
          data: theme,
          child: Column(
            children: [
              sample(),
              ElevatedSurfaceTheme(
                child: sample(ElevatedSurfaceTheme(child: sample())),
              ),
              sample(),
            ],
          ),
        ),
      );
      final elevated = dark ? _raisedDark : _lightSurfaces;
      expect(schemes.map(_surfaceColors), [base, elevated, elevated, base]);
    });
  }

  test('语义色支持局部覆盖以及主题动画插值', () {
    const a = MkColorTokens.dark;
    const b = MkColorTokens.light;
    final copy = a.copyWith(teamRed: b.statusOk);
    expect(copy.teamRed, b.statusOk);
    expect(copy.textMuted, a.textMuted);
    final midway = ThemeData.lerp(MkTheme.dark(), MkTheme.light(), 0.5);
    final colors = _tokens(a);
    final light = _tokens(b);
    expect(_tokens(midway.extension<MkColorTokens>()!), [
      for (var i = 0; i < colors.length; i++)
        Color.lerp(colors[i], light[i], 0.5),
    ]);
  });

  test('几何、布局与数字字体', () {
    expect(
      [
        MkShape.none,
        MkShape.xs,
        MkShape.sm,
        MkShape.md,
        MkShape.lg,
        MkShape.xl,
        MkShape.alert,
        MkShape.full,
      ].map((shape) => shape.borderRadius.resolve(TextDirection.ltr).topLeft.x),
      [0, 4, 8, 12, 16, 20, 28, 1000],
    );
    expect(MkShape.input.shape, MkShape.md);
    expect(
      [
        MkLayoutMetrics.topBarHeight,
        MkLayoutMetrics.toolRailWidth,
        MkLayoutMetrics.sidebarWidth,
        MkLayoutMetrics.inspectorWidth,
      ],
      [44, 44, 240, 276],
    );
    expect(MkTypography.mono().fontFamily, 'JetBrainsMono');
    expect(MkTypography.mono().fontFeatures, [
      const FontFeature.tabularFigures(),
    ]);
    expect(MkTypography.mono(tabular: false).fontFeatures, isNull);
  });

  testWidgets('键盘焦点环随 Tab 移入和移出，外描边不改变布局', (tester) async {
    await tester.pumpWidget(
      MaterialApp(
        theme: MkTheme.dark(),
        home: const Row(
          children: [
            MkFocusRing(
              standsOff: true,
              child: Focus(child: SizedBox.square(dimension: 32)),
            ),
            Focus(child: SizedBox.square(dimension: 32)),
          ],
        ),
      ),
    );
    final ring = find.descendant(
      of: find.byType(MkFocusRing),
      matching: find.byType(DecoratedBox),
    );
    BorderSide side() =>
        ((tester.widget<DecoratedBox>(ring).decoration as ShapeDecoration).shape
                as OutlinedBorder)
            .side;
    expect(side(), BorderSide.none);
    final rect = tester.getRect(ring);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(side().width, 2);
    expect(side().color, MkTheme.dark().colorScheme.primary);
    expect(side().strokeInset, -1);
    expect(tester.getRect(ring), rect);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(side(), BorderSide.none);
  });

  testWidgets('减少动效设置随 MediaQuery 更新', (tester) async {
    const duration = Duration(milliseconds: 200);
    for (final reduced in [false, true]) {
      await tester.pumpWidget(
        MediaQuery(
          data: MediaQueryData(disableAnimations: reduced),
          child: Builder(
            builder: (context) {
              expect(context.disableAnimations, reduced);
              expect(
                context.motionDuration(duration),
                reduced ? Duration.zero : duration,
              );
              return const SizedBox();
            },
          ),
        ),
      );
    }
  });

  test('弹簧保留回弹，有限时长内的残差线性收敛', () {
    const spring = SpringDescription(mass: 1, stiffness: 180, damping: 10);
    const seconds = 0.3;
    final curve = SpringCurve(spring, seconds: seconds);
    final simulation = SpringSimulation(spring, 0, 1, 0);
    expect(curve.transform(0), 0);
    expect(curve.transform(1), 1);
    for (final t in [0.25, 0.5, 0.75, 0.999999]) {
      expect(
        curve.transform(t),
        closeTo(
          simulation.x(seconds * t) + (1 - simulation.x(seconds)) * t,
          1e-10,
        ),
      );
    }
    expect(curve.transform(0.8), greaterThan(1));
  });
}
