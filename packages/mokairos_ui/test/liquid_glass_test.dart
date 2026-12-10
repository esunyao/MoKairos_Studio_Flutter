import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Web tests are compiled under a virtual test/ root with no ../lib sibling.
// ignore: avoid_relative_lib_imports
import '../lib/src/glass/liquid_glass.dart'
    if (dart.library.js_interop) 'package:mokairos_ui/src/glass/liquid_glass.dart';
// ignore: avoid_relative_lib_imports
import '../lib/src/theme/mk_surface.dart'
    if (dart.library.js_interop) 'package:mokairos_ui/src/theme/mk_surface.dart';

const _red = Color(0xffff0000);
const _green = Color(0xff00ff00);
const _blue = Color(0xff0000ff);
const _plain = LiquidGlassStyle(tint: Colors.transparent, blur: 0);
const _inside = Rect.fromLTWH(50, 50, 100, 100);
const _background = Positioned.fill(child: ColoredBox(color: _red));

Widget _scene(
  List<Widget> layers, {
  MkGlassMode mode = MkGlassMode.ultra,
  bool contrast = false,
  Key? boundary,
}) => Directionality(
  textDirection: TextDirection.ltr,
  child: MediaQuery(
    data: MediaQueryData(highContrast: contrast),
    child: LiquidGlassScope(
      settings: MkGlassSettings(mode: mode),
      child: RepaintBoundary(
        key: boundary,
        child: LiquidGlassHost(child: Stack(children: layers)),
      ),
    ),
  ),
);

Widget _pane(Rect rect, [LiquidGlassStyle style = _plain]) =>
    Positioned.fromRect(
      rect: rect,
      child: MkGlassPanel(style: style, child: const SizedBox.expand()),
    );

LiquidGlassCapture get _capture => LiquidGlassHost.debugLastCapture!;

Future<Color> _pixel(WidgetTester tester, ui.Image image, Offset point) async {
  final bytes = (await tester.runAsync(image.toByteData))!;
  final i = (point.dy.floor() * image.width + point.dx.floor()) * 4;
  return Color.fromARGB(
    bytes.getUint8(i + 3),
    bytes.getUint8(i),
    bytes.getUint8(i + 1),
    bytes.getUint8(i + 2),
  );
}

void main() {
  setUp(MkGlassDiagnostics.debugResetShader);

  testWidgets(
    'off releases the atlas and restores the floating solid surface',
    (tester) async {
      final layers = [_background, _pane(_inside)];
      await tester.pumpWidget(_scene(layers));
      expect(_capture.panes, hasLength(1));
      await tester.pumpWidget(_scene(layers, mode: MkGlassMode.off));
      expect(LiquidGlassHost.debugLastCapture, isNull);
      expect(find.byType(LiquidGlass), findsNothing);
      final surface = tester.widget<SurfaceScope>(find.byType(SurfaceScope));
      final fill = tester.widget<DecoratedBox>(find.byType(DecoratedBox));
      final scheme = Theme.of(tester.element(find.byType(MkGlassPanel)))
          .colorScheme;
      expect(surface.level, SurfaceLevel.floatingOf(scheme));
      expect(
        (fill.decoration as ShapeDecoration).color,
        surface.level.colorOf(scheme),
      );
    },
  );

  testWidgets(
    'high contrast overrides ultra and switching back resumes capture',
    (tester) async {
      final layers = [_background, _pane(_inside)];
      await tester.pumpWidget(_scene(layers, contrast: true));
      expect(
        LiquidGlassScope.effectiveModeOf(
          tester.element(find.byType(MkGlassPanel)),
        ),
        MkGlassMode.off,
      );
      expect(LiquidGlassHost.debugLastCapture, isNull);
      await tester.pumpWidget(_scene(layers));
      expect(_capture.snapshots, 1);
    },
  );

  testWidgets(
    'standard and ultra capture pixels with different haze sampling',
    (tester) async {
      const style = LiquidGlassStyle(
        tint: Colors.transparent,
        blur: 0,
        haze: .7,
        hazeBlur: 12,
        dispersion: 4,
      );
      final layers = [_background, _pane(_inside, style)];
      for (final mode in [MkGlassMode.standard, MkGlassMode.ultra]) {
        await tester.pumpWidget(_scene(layers, mode: mode));
        final pane = _capture.panes.single;
        expect(pane.scale, mode == MkGlassMode.ultra ? 1 : lessThan(1));
        final texel =
            pane.place.topLeft +
            (_inside.center - pane.slot.topLeft) * pane.scale;
        expect(await _pixel(tester, pane.atlas, texel), _red);
      }
      expect(style.forStandard.dispersion, 0);
      expect(style.forStandard.haze, 0);
      final scaled = style.scaled(
        const MkGlassSettings(blurScale: 1.5, refractionScale: .5),
      );
      expect(scaled.hazeBlur, 18);
      expect(scaled.refraction, 30);
      expect(
        const LiquidGlassStyle(tint: _blue)
            .scaled(const MkGlassSettings(tintOpacityScale: .5))
            .tint
            .a,
        .5,
      );
    },
  );

  testWidgets(
    'a static frame reuses the same atlas without taking a snapshot',
    (tester) async {
      await tester.pumpWidget(_scene([_background, _pane(_inside)]));
      expect(_capture.snapshots, 1);
      await tester.pumpAndSettle();
      final atlas = _capture.panes.single.atlas;
      tester.binding.scheduleFrame();
      await tester.pump();
      expect(_capture.snapshots, 0);
      expect(_capture.panes.single.atlas, same(atlas));
    },
  );

  testWidgets(
    'overlapping panes capture the lower glass and siblings share a level',
    (tester) async {
      await tester.pumpWidget(
        _scene([
          _background,
          _pane(_inside, const LiquidGlassStyle(tint: _blue, blur: 0)),
          _pane(const Rect.fromLTWH(90, 90, 100, 100)),
          _pane(const Rect.fromLTWH(450, 300, 60, 60)),
        ]),
      );
      final [lower, upper, separate] = _capture.panes;
      expect([lower.level, upper.level, separate.level], [0, 1, 0]);
      expect(separate.atlas, same(lower.atlas));
      final sample =
          upper.place.topLeft +
          (const Offset(110, 110) - upper.slot.topLeft) * upper.scale;
      expect(await _pixel(tester, upper.atlas, sample), _blue);
    },
  );

  testWidgets('Skia redraws changed captures without copying old image bands', (
    tester,
  ) async {
    // On Skia leave the actual backend default in force.
    if (ui.ImageFilter.isShaderFilterSupported) {
      LiquidGlassHost.debugCarryBandsOverride = false;
    }
    addTearDown(() => LiquidGlassHost.debugCarryBandsOverride = null);
    Widget scene(Color color) => _scene([
      Positioned.fromRect(
        rect: _inside,
        child: RepaintBoundary(child: ColoredBox(color: color)),
      ),
      const Positioned(
        left: 0,
        top: 340,
        width: 300,
        height: 150,
        child: RepaintBoundary(child: ColoredBox(color: _red)),
      ),
      _pane(_inside),
      _pane(
        const Rect.fromLTWH(100, 370, 80, 60),
        const LiquidGlassStyle(tint: Colors.transparent, blur: 10),
      ),
    ]);
    await tester.pumpWidget(scene(_red));
    final previous = _capture.panes.first.atlas;
    await tester.pumpWidget(scene(_green));
    expect(_capture.snapshots, 1);
    expect(_capture.keptBands, 0);
    expect(_capture.panes.first.atlas, isNot(same(previous)));
  });

  testWidgets(
    'both load failures notify subscribers and frost draws the actual background',
    (tester) async {
      final attempts = <String>[];
      MkGlassDiagnostics.debugResetShader(
        loader: (asset) async {
          attempts.add(asset);
          throw StateError('unavailable');
        },
      );
      final states = <(bool, bool)>[];
      void observe() => states.add((
        MkGlassDiagnostics.shaderFailed,
        LiquidGlassHost.debugLastCapture != null,
      ));
      MkGlassDiagnostics.changes.addListener(observe);
      addTearDown(() => MkGlassDiagnostics.changes.removeListener(observe));
      final boundary = GlobalKey();
      final layers = [
        _background,
        _pane(
          _inside,
          const LiquidGlassStyle(
            tint: Colors.transparent,
            blur: 4,
            saturation: 1,
          ),
        ),
      ];
      await tester.pumpWidget(_scene(layers, boundary: boundary));
      await tester.pump();
      expect(attempts, [
        'packages/mokairos_ui/shaders/liquid_glass.frag',
        'shaders/liquid_glass.frag',
      ]);
      expect(MkGlassDiagnostics.shaderFailed, isTrue);
      expect(MkGlassDiagnostics.shaderLoaded, isFalse);
      final surface =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = (await tester.runAsync(surface.toImage))!;
      try {
        expect(await _pixel(tester, image, _inside.center), _red);
      } finally {
        image.dispose();
      }
      await tester.pumpWidget(
        _scene(layers, mode: MkGlassMode.off, boundary: boundary),
      );
      expect(states, containsAllInOrder([(true, true), (true, false)]));
      expect(tester.takeException(), isNull);
    },
  );

  testWidgets('the bundled fragment program loads and draws via Paint.shader', (
    tester,
  ) async {
    // Native asset IO must run outside the fake frame clock.
    final program = (await tester.runAsync(
      () => ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag'),
    ))!;
    final attempts = <String>[];
    MkGlassDiagnostics.debugResetShader(
      loader: (asset) async {
        attempts.add(asset);
        if (asset.startsWith('packages/')) {
          throw StateError('package-local test');
        }
        return program;
      },
    );
    final boundary = GlobalKey();
    await tester.pumpWidget(
      _scene([
        _background,
        _pane(_inside, const LiquidGlassStyle(tint: _blue)),
      ], boundary: boundary),
    );
    await tester.pump();
    expect(attempts, hasLength(2));
    expect(MkGlassDiagnostics.shaderLoaded, isTrue);
    expect(MkGlassDiagnostics.shaderFailed, isFalse);
    final surface =
        boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final image = (await tester.runAsync(surface.toImage))!;
    try {
      expect(await _pixel(tester, image, _inside.center), _blue);
    } finally {
      image.dispose();
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('transparent lens preserves a two-dimensional backdrop pattern', (
    tester,
  ) async {
    final program = (await tester.runAsync(
      () => ui.FragmentProgram.fromAsset('shaders/liquid_glass.frag'),
    ))!;
    MkGlassDiagnostics.debugResetShader(loader: (_) async => program);
    final boundary = GlobalKey();
    const lens = Rect.fromLTWH(410, 150, 96, 96);
    const colors = [
      Color(0xff883030),
      Color(0xff308830),
      Color(0xff303088),
      Color(0xff888830),
    ];
    final layers = [
      _background,
      for (var i = 0; i < colors.length; i++)
        Positioned.fromRect(
          rect: Rect.fromLTWH(
            lens.left + i % 2 * 48,
            lens.top + i ~/ 2 * 48,
            48,
            48,
          ),
          child: ColoredBox(color: colors[i]),
        ),
      _pane(_inside),
      _pane(lens, LiquidGlassStyle.lens(const ColorScheme.dark())),
    ];
    for (final mode in [MkGlassMode.standard, MkGlassMode.ultra]) {
      await tester.pumpWidget(_scene(layers, mode: mode, boundary: boundary));
      await tester.pump();
      expect(MkGlassDiagnostics.shaderLoaded, isTrue);
      final surface =
          boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
      final image = (await tester.runAsync(surface.toImage))!;
      try {
        // 暗色 lens 会把底色提亮 1.33 倍，同时保留面板内部四个象限的位置。
        for (var i = 0; i < colors.length; i++) {
          final point =
              lens.topLeft + Offset(24.0 + i % 2 * 48, 24.0 + i ~/ 2 * 48);
          final actual = await _pixel(tester, image, point);
          final expected = colors[i];
          for (final (got, source) in [
            (actual.r, expected.r),
            (actual.g, expected.g),
            (actual.b, expected.b),
          ]) {
            expect(
              got,
              closeTo(source * 1.33, .04),
              reason: '$mode at $point: $actual',
            );
          }
        }
      } finally {
        image.dispose();
      }
    }
  });
}
