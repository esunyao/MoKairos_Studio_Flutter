import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos/core/canvas/canvas_hit_test.dart';
import 'package:mokairos/core/canvas/canvas_viewport_math.dart';
import 'package:mokairos/core/canvas/protocol_canvas_painter.dart';
import 'package:mokairos/core/canvas/protocol_canvas_viewport.dart';
import 'package:mokairos/core/state/editor_ui_provider.dart';
import 'package:mokairos/core/state/simulator_provider.dart';
import 'package:mokairos/features/editor/editor_stage_overlay.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

const layers = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9};
const line = LineGraphic(
  id: 'l',
  figureName: 'l',
  displayName: '线',
  groupId: 'a',
  startX: 20,
  startY: 980,
  endX: 100,
  endY: 980,
);
const rect = RectGraphic(
  id: 'r',
  figureName: 'r',
  displayName: '框',
  groupId: 'a',
  startX: 100,
  startY: 780,
  endX: 300,
  endY: 980,
);
const circle = CircleGraphic(
  id: 'c',
  figureName: 'c',
  displayName: '圆',
  groupId: 'a',
  centerX: 200,
  centerY: 880,
  radius: 50,
);
const ellipse = EllipseGraphic(
  id: 'e',
  figureName: 'e',
  displayName: '椭圆',
  groupId: 'a',
  centerX: 200,
  centerY: 880,
  rx: 100,
  ry: 50,
);
const arc = ArcGraphic(
  id: 'a',
  figureName: 'a',
  displayName: '弧',
  groupId: 'a',
  centerX: 200,
  centerY: 880,
  rx: 100,
  ry: 50,
  startAngle: 0,
  endAngle: 90,
);
const number = FloatGraphic(
  id: 'f',
  figureName: 'f',
  displayName: '浮点',
  groupId: 'a',
  x: 20,
  y: 1060,
  fontSize: 20,
  value: 1.0,
);
const integer = IntGraphic(
  id: 'i',
  figureName: 'i',
  displayName: '整数',
  groupId: 'a',
  x: 20,
  y: 1030,
  fontSize: 20,
  value: 1,
);
const label = TextGraphic(
  id: 't',
  figureName: 't',
  displayName: '文字',
  groupId: 'a',
  x: 20,
  y: 1000,
  fontSize: 20,
  text: 'A',
);
const shapes = [line, rect, circle, ellipse, arc, number, integer, label];

MkuiFrame frame(List<MkuiGraphic> graphics) => MkuiFrame(
  id: 'frame',
  name: '测试',
  graphics: graphics,
  groups: const [
    MkuiGroup(id: 'a', name: '可见'),
    MkuiGroup(id: 'hide', name: '隐藏', visible: false),
    MkuiGroup(id: 'lock', name: '锁定', locked: true),
  ],
);

ProtocolCanvasPainter painter(
  List<MkuiGraphic> graphics, {
  Set<int> visible = layers,
  TeamSide team = TeamSide.red,
  Map<String, TelemetryOverride> sim = const {},
  Map<String, MkuiGraphic> transient = const {},
}) => ProtocolCanvasPainter(
  frame: frame(graphics),
  previewTeam: team,
  visibleLayers: visible,
  showGrid: false,
  showBackground: false,
  backgroundOpacity: 1,
  scale: 1,
  offset: Offset.zero,
  simOverrides: sim,
  transientOverrides: transient,
);

List<Invocation> commands(ProtocolCanvasPainter p) {
  final canvas = TestRecordingCanvas();
  p.paint(canvas, const Size(600, 400));
  return canvas.invocations.map((call) => call.invocation).toList();
}

Future<Uint8List> pixels(ProtocolCanvasPainter p) async {
  final recorder = ui.PictureRecorder();
  p.paint(Canvas(recorder), const Size(240, 128));
  final picture = recorder.endRecording();
  final image = await picture.toImage(240, 128);
  final bytes = await image.toByteData(format: ui.ImageByteFormat.rawRgba);
  image.dispose();
  picture.dispose();
  return bytes!.buffer.asUint8List();
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  test('协议画笔、八类图元、RM 纵轴与整周弧', () {
    final calls = commands(
      painter([
        ...shapes,
        arc.copyWith(id: 'full', startAngle: 360, endAngle: 0),
      ]),
    );
    List<List<dynamic>> args(Symbol name) => calls
        .where((c) => c.memberName == name)
        .map((c) => c.positionalArguments)
        .toList();
    expect(args(#drawLine).single.take(2), [
      const Offset(20, 100),
      const Offset(100, 100),
    ]);
    expect(args(#drawRect).last.first, const Rect.fromLTRB(100, 100, 300, 300));
    expect(args(#drawCircle).single.first, const Offset(200, 200));
    expect(args(#drawOval), hasLength(2));
    final sweep = args(#drawArc).single;
    expect(sweep[1], closeTo(-math.pi / 2, 1e-9));
    expect(sweep[2], closeTo(math.pi / 2, 1e-9));
    expect(sweep[3], false);
    expect(args(#drawParagraph).map((a) => a[1]), [
      const Offset(20, 20),
      const Offset(20, 50),
      const Offset(20, 80),
    ]);
    for (final name in [
      #drawLine,
      #drawRect,
      #drawCircle,
      #drawOval,
      #drawArc,
    ]) {
      final paint = args(name).last.last as Paint;
      expect(paint.style, PaintingStyle.stroke);
      expect(paint.strokeCap, StrokeCap.butt);
      expect(paint.strokeJoin, StrokeJoin.miter);
      expect(paint.strokeWidth, 1);
    }
  });

  test('9 色与红蓝主色、可见层、隐藏分组与瞬态覆盖', () {
    for (final team in TeamSide.values) {
      final graphics = [
        for (var i = 8; i >= 0; i--)
          line.copyWith(id: '$i', color: i, layer: i),
      ];
      final colors = commands(painter(graphics, team: team))
          .where((c) => c.memberName == #drawLine)
          .map((c) => (c.positionalArguments.last as Paint).color.toARGB32());
      expect(colors, [
        team == TeamSide.red ? 0xffff3b30 : 0xff00a8ff,
        0xffffd60a,
        0xff00e676,
        0xffff8c00,
        0xffc040ff,
        0xffff69b4,
        0xff00e5ff,
        0xff000000,
        0xffffffff,
      ]);
    }
    final calls = commands(
      painter(
        [
          line,
          line.copyWith(id: 'group', groupId: 'hide'),
          line.copyWith(id: 'hidden', visible: false),
          line.copyWith(id: 'layer', layer: 8),
          line.copyWith(id: 'sim'),
        ],
        visible: {0},
        transient: {'l': line.copyWith(startX: 40)},
        sim: {
          'l': const TelemetryOverride(endX: 70, endY: 900, color: 5),
          'sim': const TelemetryOverride(visible: false),
        },
      ),
    );
    final args = calls
        .singleWhere((c) => c.memberName == #drawLine)
        .positionalArguments;
    expect(args.take(2), [const Offset(40, 100), const Offset(70, 180)]);
    expect((args.last as Paint).color.toARGB32(), 0xffff69b4);
    expect(line.startX, 20);
    final arcArgs = commands(
      painter(
        [arc],
        sim: {'a': const TelemetryOverride(startAngle: 90, endAngle: 180)},
      ),
    ).singleWhere((c) => c.memberName == #drawArc).positionalArguments;
    expect(arcArgs[1], 0);
    expect(arcArgs[2], closeTo(math.pi / 2, 1e-9));
  });

  test('遥测文本、三位小数和整数舍入与直接绘制相同', () async {
    final actual = await pixels(
      painter(
        [number, integer, label],
        sim: const {
          'f': TelemetryOverride(value: 12.3457),
          'i': TelemetryOverride(value: 9.6),
          't': TelemetryOverride(text: 'TEST'),
        },
      ),
    );
    final expected = await pixels(
      painter([
        label.copyWith(y: 1060, text: '12.346'),
        label.copyWith(y: 1030, text: '10'),
        label.copyWith(text: 'TEST'),
      ]),
    );
    expect(actual, orderedEquals(expected));
    expect(
      actual,
      isNot(orderedEquals(await pixels(painter([number, integer, label])))),
    );
  });

  test('纯协议绘制方法隔离守卫', () {
    final source = File('lib/core/canvas/protocol_canvas_painter.dart')
        .readAsStringSync();
    final method = source
        .split('void _paintGraphic(')[1]
        .split('@override')
        .first;
    expect(
      method,
      isNot(
        matches(
          RegExp(
            r'Shader|Gradient|MaskFilter|BoxShadow|drawRRect|drawRSuperellipse|Color\(0x(?!ff000000)',
          ),
        ),
      ),
    );
  });

  test('逆序命中、锁定/隐藏过滤与八类图元轮廓', () {
    MkuiGraphic? hit(
      List<MkuiGraphic> graphics,
      Offset point, {
      double scale = 1,
      Set<int> visible = layers,
    }) => hitTestGraphicAtCanvasPoint(
      frame: frame(graphics),
      canvasPoint: point,
      visibleLayers: visible,
      scale: scale,
    );
    const center = Offset(200, 200);
    final top = rect.copyWith(id: 'top', layer: 9);
    expect(hit([top, rect], center)?.id, 'top');
    expect(hit([rect, rect.copyWith(id: 'last')], center)?.id, 'last');
    expect(hit([top, rect], center, visible: {0})?.id, rect.id);
    for (final blocked in [
      top.copyWith(visible: false),
      top.copyWith(locked: true),
      top.copyWith(groupId: 'hide'),
      top.copyWith(groupId: 'lock'),
    ]) {
      expect(hit([rect, blocked], center)?.id, rect.id);
    }
    final points = [
      const Offset(60, 109),
      center,
      const Offset(250, 200),
      const Offset(200, 150),
      const Offset(300, 200),
      const Offset(25, 25),
      const Offset(25, 55),
      const Offset(25, 85),
    ];
    for (var i = 0; i < shapes.length; i++) {
      expect(hit([shapes[i]], points[i]), shapes[i]);
    }
    expect(hit([line], points.first, scale: 2), isNull);
    for (final ring in [ellipse, arc, circle]) {
      expect(hit([ring], center), isNull);
    }
    expect(hit([arc], const Offset(100, 200)), isNull);
    expect(
      hit([
        arc.copyWith(startAngle: 300, endAngle: 30),
      ], const Offset(200, 150)),
      isNotNull,
    );
  });

  test('图元只能在画板内命中，四条边界包含端点，裁出画板的圆周不可选', () {
    final crossing = circle.copyWith(centerX: 30, centerY: 540, radius: 60);
    final board = rect.copyWith(startX: 0, startY: 0, endX: 1920, endY: 1080);
    MkuiGraphic? hit(MkuiGraphic g, Offset p, double scale) =>
        hitTestGraphicAtCanvasPoint(
          frame: frame([g]),
          canvasPoint: p,
          visibleLayers: layers,
          scale: scale,
        );
    for (final scale in [0.15, 1.0, 6.0]) {
      expect(hit(crossing, const Offset(-30, 540), scale), isNull);
      expect(hit(crossing, const Offset(90, 540), scale), crossing);
      for (final (edge, outside) in [
        (const Offset(0, 540), const Offset(-0.01, 540)),
        (const Offset(1920, 540), const Offset(1920.01, 540)),
        (const Offset(960, 0), const Offset(960, -0.01)),
        (const Offset(960, 1080), const Offset(960, 1080.01)),
      ]) {
        expect(hit(board, edge, scale), board);
        expect(hit(board, outside, scale), isNull);
      }
    }
  });

  test('圆弧十个手柄在不同缩放下独立命中，偏移柄有可见引线', () {
    for (final g in [
      arc,
      arc.copyWith(endAngle: 0),
      arc.copyWith(startAngle: 28, endAngle: 29),
      arc.copyWith(rx: 1, ry: 1),
    ]) {
      for (final scale in [0.15, 1.0, 6.0]) {
        final handles = selectionHandles(g, scale: scale);
        expect(handles, hasLength(10));
        final canvas = TestRecordingCanvas();
        paintEditorOverlay(canvas, scale, selected: [g], showHandles: true);
        final leaders = canvas.invocations
            .map((c) => c.invocation)
            .where((c) => c.memberName == #drawLine)
            .map((c) => c.positionalArguments.take(2).toList());
        for (final (i, h) in handles.indexed) {
          final hit = hitTestSelectionHandle(
            graphic: g,
            canvasPoint: h.point,
            scale: scale,
          )!;
          expect((hit.kind, hit.resize), (h.kind, h.resize));
          for (final other in handles.skip(i + 1)) {
            expect(
              (other.point - h.point).distance * scale,
              greaterThanOrEqualTo(16 - 1e-6),
            );
          }
          if (h.point != h.anchor) {
            expect(leaders, contains(orderedEquals([h.anchor, h.point])));
          }
        }
        expect(handles.first.point, handles.first.anchor);
        if (g == arc && scale >= 1) {
          expect(handles[1].point, handles[1].anchor);
          final top = handles.singleWhere(
            (h) => h.resize == GraphicResizeHandle.top,
          );
          expect((top.point - top.anchor).distance * scale, closeTo(16, 1e-6));
        }
      }
    }
  });

  test('偏心抓取整周弧终点和外移缩放柄，几何连续且边界钳位在补偿后执行', () {
    final g = arc.copyWith(endAngle: 0);
    for (final scale in [0.5, 2.0]) {
      final handles = selectionHandles(g, scale: scale);
      final end = handles.singleWhere((h) => h.kind == CanvasHandleKind.arcEnd);
      final down = end.point + Offset(2 / scale, 1 / scale);
      final hit = hitTestSelectionHandle(
        graphic: g,
        canvasPoint: down,
        scale: scale,
      )!;
      ArcGraphic drag(ArcGraphic original, CanvasSelectionHandle h, Offset p) =>
          dragEditorHandle(original, h, canvasPointToRm(p.dx, p.dy), p)
              as ArcGraphic;
      expect(hit.kind, CanvasHandleKind.arcEnd);
      expect(drag(g, hit, down).endAngle, 0);
      final destination = rmAngleToCanvasOffset(45, g.rx, g.ry);
      final real =
          graphicCanvasBounds(g).center +
          Offset(destination.dx, destination.dy);
      final result = drag(g, hit, down + real - end.anchor);
      expect((result.startAngle, result.endAngle), (0, 45));
      final edge = g.copyWith(centerY: 1030);
      final top = selectionHandles(
        edge,
        scale: scale,
      ).singleWhere((h) => h.resize == GraphicResizeHandle.top);
      expect(top.anchor.dy, 0);
      expect(top.point.dy, lessThan(0));
      final grabbed = hitTestSelectionHandle(
        graphic: edge,
        canvasPoint: top.point,
        scale: scale,
      )!;
      final moved = drag(edge, grabbed, top.point + const Offset(0, 10));
      expect(graphicCanvasBounds(moved).top, 10);
      expect((moved.startAngle, moved.endAngle), (0, 0));
    }
  });

  test('八向锚点、线段端点与椭圆弧角柄按屏幕尺度命中', () {
    final handles = selectionHandles(rect);
    expect(handles.map((h) => h.resize), GraphicResizeHandle.values);
    for (final h in handles) {
      expect(
        hitTestSelectionHandle(
          graphic: rect,
          canvasPoint: h.point + const Offset(4, 0),
          scale: 2,
        )?.resize,
        h.resize,
      );
      expect(
        hitTestSelectionHandle(
          graphic: rect,
          canvasPoint: h.point + const Offset(5, 0),
          scale: 2,
        ),
        isNull,
      );
    }
    for (final g in [line, arc]) {
      for (final h in selectionHandles(
        g,
      ).where((h) => h.kind != CanvasHandleKind.resize)) {
        expect(
          hitTestSelectionHandle(
            graphic: g,
            canvasPoint: h.point,
            scale: 1,
          )?.kind,
          h.kind,
        );
      }
    }
    expect(selectionHandles(arc)[0].point, const Offset(200, 150));
    expect(selectionHandles(arc)[1].point, const Offset(300, 200));
    expect(selectionHandles(rect.copyWith(locked: true)), isEmpty);
  });

  test('适应、100% 居中、指针锚定缩放与两端钳位', () {
    const size = Size(1072, 652);
    expect(computeFitViewport(size), (
      scale: 0.5,
      offset: const Offset(56, 56),
    ));
    expect(computeFitViewport(const Size(8000, 8000)).scale, 1.5);
    expect(computeReset100Viewport(size), (
      scale: 1.0,
      offset: const Offset(-424, -214),
    ));
    const anchor = Offset(150, 125), offset = Offset(-35, 22);
    for (final (old, delta, expected) in [
      (1.0, -1.0, 1.08),
      (1.0, 1.0, 1 / 1.08),
      (5.9, -1.0, 6.0),
      (0.16, 1.0, 0.15),
    ]) {
      final v = computeWheelZoom(
        oldScale: old,
        oldOffset: offset,
        pointerLocal: anchor,
        deltaY: delta,
      );
      expect(v.scale, expected);
      expect(
        ((anchor - v.offset) / v.scale - (anchor - offset) / old).distance,
        lessThan(1e-9),
      );
    }
  });

  test('点阵随视口平移，底图透明度、图元及叠层的绘制次序', () async {
    final recorder = ui.PictureRecorder();
    Canvas(recorder).drawColor(const Color(0xffffffff), BlendMode.src);
    final picture = recorder.endRecording();
    final image = await picture.toImage(2, 2);
    addTearDown(image.dispose);
    picture.dispose();
    for (final enabled in [true, false]) {
      final calls = commands(
        ProtocolCanvasPainter(
          frame: frame([line]),
          previewTeam: TeamSide.red,
          visibleLayers: layers,
          showGrid: enabled,
          showBackground: enabled,
          backgroundOpacity: 0.4,
          backgroundImage: image,
          scale: 0.5,
          offset: const Offset(100, 50),
          paintOverlay: (canvas, scale) {
            expect(scale, 0.5);
            canvas.drawLine(Offset.zero, const Offset(10, 10), Paint());
          },
        ),
      );
      final names = calls.map((c) => c.memberName).toList();
      expect(names.where((n) => n == #drawLine), hasLength(2));
      expect(names.contains(#drawCircle), enabled);
      expect(names.contains(#drawImageRect), enabled);
      if (enabled) {
        expect(names.indexOf(#drawCircle), lessThan(names.indexOf(#translate)));
        expect(
          names.indexOf(#drawImageRect),
          greaterThan(names.lastIndexOf(#drawRect)),
        );
        expect(
          names.indexOf(#drawImageRect),
          lessThan(names.indexOf(#drawLine)),
        );
        final args = calls
            .singleWhere((c) => c.memberName == #drawImageRect)
            .positionalArguments;
        expect(args[2], const Rect.fromLTWH(0, 0, 1920, 1080));
        expect((args[3] as Paint).color.a, closeTo(0.4, 0.005));
      }
    }
  });

  viewportTests();
}

void viewportTests() {
  late ProviderContainer container;
  late ProtocolCanvasViewportController controller;
  late List<String> events;
  EditorUiState state() => container.read(editorUiProvider);
  Future<void> mount(WidgetTester t, {bool editable = true}) async {
    container = ProviderContainer();
    addTearDown(container.dispose);
    events = [];
    controller = ProtocolCanvasViewportController();
    await t.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: MkTheme.dark(),
          builder: (_, child) => LiquidGlassHost(child: child!),
          home: ProtocolCanvasViewport(
            controller: controller,
            frame: frame(shapes),
            editable: editable,
            onEditDown: (_, _) => events.add('down'),
            onEditMove: (_, _) => events.add('move'),
            onEditUp: (_, _) => events.add('up'),
            onEditCancel: () => events.add('cancel'),
            paintOverlay: (_, _) => events.add('overlay'),
          ),
        ),
      ),
    );
    await t.pump();
  }

  testWidgets('官方和自定义参考底图可切换并恢复缓存的官方图', (t) async {
    await mount(t);
    final context = t.element(find.byType(ProtocolCanvasViewport));
    final notifier = container.read(editorUiProvider.notifier);
    ProtocolCanvasPainter currentPainter() => t
        .widgetList<CustomPaint>(find.byType(CustomPaint))
        .map((w) => w.painter)
        .whereType<ProtocolCanvasPainter>()
        .single;
    Future<void> load(ImageProvider image) async {
      await t.runAsync(() => precacheImage(image, context));
      await t.pump();
    }

    await load(const AssetImage('assets/images/rm-client-background.png'));
    final original = currentPainter().backgroundImage!;
    expect(original.width, 1920);
    expect(original.height, 1080);
    final bytes = await t.runAsync(() async {
      final recorder = ui.PictureRecorder();
      Canvas(recorder).drawColor(const Color(0xff123456), BlendMode.src);
      final picture = recorder.endRecording();
      final image = await picture.toImage(4, 3);
      final png = await image.toByteData(format: ui.ImageByteFormat.png);
      image.dispose();
      picture.dispose();
      return png!.buffer.asUint8List();
    });
    notifier.setCustomBackgroundBytes(bytes!);
    await load(MemoryImage(state().customBackgroundBytes!));
    expect(currentPainter().backgroundImage!.width, 4);
    expect(currentPainter().backgroundImage!.height, 3);
    notifier.setCustomBackgroundBytes(null);
    await t.pump();
    expect(currentPainter().backgroundImage!.width, 1920);
    await t.pumpWidget(const SizedBox.shrink());
    expect(t.takeException(), isNull);
  });

  testWidgets('实际材质宿主中的控制胶囊、首次适应、坐标与隔离重绘', (t) async {
    await mount(t);
    expect(
      MaterialLocalizations.of(t.element(find.byType(MkGlassPanel))),
      isNotNull,
    );
    final fit = state().scale;
    final percent = find.text('${(fit * 100).round()}%');
    await t.tap(percent);
    await t.pump();
    expect(state().scale, 1);
    await t.tap(find.text('适应视口'));
    await t.pump();
    expect(state().scale, fit);
    await t.tap(find.byIcon(MkIcons.grid));
    await t.tap(find.byIcon(MkIcons.image));
    await t.pump();
    expect(state().showGrid, false);
    expect(state().showBackground, false);
    final before = events.where((e) => e == 'overlay').length;
    final pointer = TestPointer(7, PointerDeviceKind.mouse);
    const pos = Offset(400, 300);
    await t.sendEventToBinding(pointer.hover(pos));
    await t.pump();
    await t.pump();
    expect(
      state().cursorRm,
      controller.canvasToRm(controller.screenToCanvas(pos)),
    );
    expect(events.where((e) => e == 'overlay').length, before);
    await t.sendEventToBinding(pointer.hover(const Offset(-20, -20)));
    await t.pump();
    expect(state().cursorRm, isNull);
    expect(t.takeException(), isNull);
  });

  testWidgets('左右键与中键交叠：中键接管、松左键续拖、中键双击适应', (t) async {
    await mount(t);
    controller.zoom100();
    const start = Offset(200, 240);
    final p = TestPointer(11, PointerDeviceKind.mouse);
    final send = t.sendEventToBinding;
    await send(p.down(start));
    await send(
      p.move(start, buttons: kPrimaryMouseButton | kMiddleMouseButton),
    );
    await send(
      p.move(start + const Offset(20, 10), buttons: kMiddleMouseButton),
    );
    final x = state().offsetX;
    await send(p.move(start + const Offset(32, 14)));
    expect(state().offsetX, x + 12);
    await send(p.up());
    expect(events.where((e) => e != 'overlay'), ['down', 'cancel']);
    await send(
      p.down(
        start,
        buttons: kMiddleMouseButton,
        timeStamp: const Duration(seconds: 2),
      ),
    );
    await send(p.up());
    await send(
      p.down(
        start + const Offset(3, 0),
        buttons: kMiddleMouseButton,
        timeStamp: const Duration(milliseconds: 2200),
      ),
    );
    await send(p.up());
    expect(state().scale, computeFitViewport(const Size(800, 600)).scale);
    expect(t.takeException(), isNull);
  });

  testWidgets('Alt、Space、抓手与窗口失焦/取消恢复编辑', (t) async {
    await mount(t);
    final p = TestPointer(12, PointerDeviceKind.mouse);
    const start = Offset(220, 230);
    final send = t.sendEventToBinding;
    for (final key in [LogicalKeyboardKey.altLeft, LogicalKeyboardKey.space]) {
      await t.sendKeyDownEvent(key);
      final x = state().offsetX;
      await send(p.down(start));
      await send(p.move(start + const Offset(15, 0)));
      expect(state().offsetX, x + 15);
      await send(p.cancel());
      await t.sendKeyUpEvent(key);
    }
    container.read(editorUiProvider.notifier).setActiveTool(CanvasTool.pan);
    final y = state().offsetY;
    await send(p.down(start));
    await send(p.move(start + const Offset(0, 25)));
    expect(state().offsetY, y + 25);
    await send(p.up());
    container.read(editorUiProvider.notifier).setActiveTool(CanvasTool.select);
    await send(p.down(start));
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.inactive);
    t.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await send(p.up());
    await send(p.down(start));
    await send(p.up());
    expect(events.where((e) => e != 'overlay'), [
      'down',
      'cancel',
      'down',
      'up',
    ]);
    expect(t.takeException(), isNull);
  });

  testWidgets('模拟器左键平移并锚定滚轮缩放，永不分派编辑回调及叠层', (t) async {
    await mount(t, editable: false);
    final p = TestPointer(13, PointerDeviceKind.mouse);
    const start = Offset(240, 240);
    final x = state().offsetX;
    await t.sendEventToBinding(p.down(start));
    await t.sendEventToBinding(p.move(start + const Offset(30, 0)));
    await t.sendEventToBinding(p.up());
    expect(state().offsetX, x + 30);
    final anchor = controller.screenToCanvas(start);
    await t.sendEventToBinding(
      const PointerScrollEvent(position: start, scrollDelta: Offset(0, -40)),
    );
    expect(
      (controller.screenToCanvas(start) - anchor).distance,
      lessThan(1e-9),
    );
    await t.pump();
    expect(events, isEmpty);
    expect(t.takeException(), isNull);
  });
}
