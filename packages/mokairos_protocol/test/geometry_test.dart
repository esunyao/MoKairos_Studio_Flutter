// M2 分工要求直接验证本模块，公共导出由维护者集成。
// ignore_for_file: avoid_relative_lib_imports

import 'dart:math' as math;

import 'package:test/test.dart';

import '../lib/src/protocol/geometry.dart';
import '../lib/src/protocol/models.dart';
import '../lib/src/protocol/naming.dart';

const rect = RectGraphic(
  id: 'r',
  figureName: 'r',
  displayName: '矩形',
  groupId: 'g',
  varKey: 'battery.level',
  startX: 40,
  startY: 40,
  endX: 80,
  endY: 80,
);
const line = LineGraphic(
  id: 'l',
  figureName: 'l',
  displayName: '线',
  groupId: 'g',
  startX: 80,
  startY: 40,
  endX: 40,
  endY: 80,
);
const ellipse = EllipseGraphic(
  id: 'e',
  figureName: 'e',
  displayName: '椭圆',
  groupId: 'g',
  centerX: 60,
  centerY: 60,
  rx: 20,
  ry: 10,
);
const arc = ArcGraphic(
  id: 'a',
  figureName: 'a',
  displayName: '弧',
  groupId: 'g',
  centerX: 60,
  centerY: 60,
  rx: 20,
  ry: 10,
  startAngle: 350,
  endAngle: 20,
);
const circle = CircleGraphic(
  id: 'c',
  figureName: 'c',
  displayName: '圆',
  groupId: 'g',
  centerX: 60,
  centerY: 60,
  radius: 20,
);
const label = TextGraphic(
  id: 't',
  figureName: 't',
  displayName: '文字',
  groupId: 'g',
  x: 100,
  y: 100,
  fontSize: 20,
  text: '状态🔋',
);
const meter = FloatGraphic(
  id: 'f',
  figureName: 'f',
  displayName: '读数',
  groupId: 'g',
  x: 100,
  y: 100,
  fontSize: 20,
  value: -1.25,
);
const count = IntGraphic(
  id: 'i',
  figureName: 'i',
  displayName: '计数',
  groupId: 'g',
  x: 100,
  y: 100,
  fontSize: 20,
  value: -12,
);

void main() {
  test('坐标往返、指针取整、视口钳位与非有限输入', () {
    for (final (x, y) in [(0, 0), (1920, 1080), (300, 721)]) {
      final canvas = rmPointToCanvas(x, y);
      expect(canvas, (x: x.toDouble(), y: (1080 - y).toDouble()));
      expect(canvasPointToRm(canvas.x, canvas.y), (x: x, y: y));
    }
    expect(canvasPointToRm(1922, -2), (x: 1920, y: 1080));
    expect(canvasPointToRm(-2, 1100), (x: 0, y: 0));
    expect(canvasPointToRm(0.5, 1079.5), (x: 1, y: 1));
    expect(clampInt(double.nan, -3, 4), -3);
    expect(clampInt(-1.5, -3, 4), -1);
  });
  test('跨零度顺时针扫描、同角整周、非整数起点', () {
    final wrap = rmArcToCanvasRadians(350, 10);
    expect(wrap.startRad, closeTo(260 * math.pi / 180, 1e-12));
    expect(wrap.sweepDeg, 20);
    expect(wrap.endRad - wrap.startRad, closeTo(wrap.sweepRad, 1e-12));
    expect(wrap.sweepRad, closeTo(math.pi / 9, 1e-12));
    expect(rmArcToCanvasRadians(-360, 720).sweepRad, 2 * math.pi);
    expect(rmArcToCanvasRadians(0, 90).startRad, -math.pi / 2);
    expect(rmArcToCanvasRadians(10.5, 20).sweepDeg, 9.5);
    expect(normalizeAngleDeg(-0.5), 0);
    expect(normalizeAngleDeg(-1.5), 359);
  });
  test('椭圆四个锚点与所有整数角往返', () {
    final points = [(0, -11), (80, 0), (0, 11), (-80, 0)];
    for (var deg = 0; deg < 360; deg++) {
      final offset = rmAngleToCanvasOffset(deg, 80, 11);
      expect(canvasOffsetToRmAngle(offset.dx, offset.dy, 80, 11), deg);
      if (deg % 90 == 0) {
        expect(offset.dx, closeTo(points[deg ~/ 90].$1, 1e-10));
        expect(offset.dy, closeTo(points[deg ~/ 90].$2, 1e-10));
      }
    }
  });
  test('规范化保留线段方向、排序矩形并保留绑定', () {
    final raw = rect.copyWith(
      startX: 2200,
      startY: 800,
      endX: 400,
      endY: -10,
      layer: 20,
      color: 12,
      lineWidth: 0,
    );
    final fixed = normalizeGraphic(raw);
    expect(
      (fixed.startX, fixed.startY, fixed.endX, fixed.endY),
      (400, 0, 1920, 800),
    );
    expect(
      (fixed.layer, fixed.color, fixed.lineWidth, fixed.varKey),
      (9, 8, 1, 'battery.level'),
    );
    expect(raw.startX, 2200);
    expect(normalizeGraphic(line), line);
  });
  test('半径、半轴、弧角、字号和数值规范化', () {
    expect(normalizeGraphic(circle.copyWith(radius: -3000)).radius, 1023);
    final e = normalizeGraphic(ellipse.copyWith(rx: -4000, ry: 0));
    expect((e.rx, e.ry), (2047, 1));
    final a = normalizeGraphic(
      arc.copyWith(rx: -80, ry: -11, startAngle: -10, endAngle: 360),
    );
    expect((a.rx, a.ry, a.startAngle, a.endAngle), (80, 11, 350, 0));
    expect(normalizeGraphic(meter.copyWith(value: -0.0005)).value, 0);
    expect(normalizeGraphic(meter.copyWith(value: 0.0005)).value, 0.001);
    expect(normalizeGraphic(meter.copyWith(value: double.nan)).value, 0);
    expect(
      normalizeGraphic(count.copyWith(value: 2147483648)).value,
      2147483647,
    );
    expect(
      normalizeGraphic(count.copyWith(value: -2147483649)).value,
      -2147483648,
    );
    expect(normalizeGraphic(label.copyWith(fontSize: 777)).fontSize, 511);
  });
  test('八类图元包围盒、平移取整与坐标边缘', () {
    final shapes = [line, rect, circle, ellipse, arc, label, meter, count];
    final bounds = [
      (40, 40, 80, 80),
      (40, 40, 80, 80),
      (40, 40, 80, 80),
      (40, 50, 80, 70),
      (40, 50, 80, 70),
      (100, 78, 158, 100),
      (100, 78, 178, 100),
      (100, 78, 139, 100),
    ];
    for (var i = 0; i < shapes.length; i++) {
      final b = getGraphicRmBoundingBox(shapes[i]);
      expect((b.minX, b.minY, b.maxX, b.maxY), bounds[i]);
      expect(
        getGraphicRmBoundingBox(translateGraphicRm(shapes[i], 2.5, -1.5)),
        (
          minX: b.minX + 3,
          minY: b.minY - 1,
          maxX: b.maxX + 3,
          maxY: b.maxY - 1,
        ),
      );
    }
    expect(translateGraphicRm(rect, 2000, -100).startX, 1920);
    expect(getGraphicRmBoundingBox(circle.copyWith(centerX: 0)).minX, -20);
  });
  const handles = {
    GraphicResizeHandle.topLeft: (20, 90, 80, 40),
    GraphicResizeHandle.top: (40, 90, 80, 40),
    GraphicResizeHandle.topRight: (40, 90, 20, 40),
    GraphicResizeHandle.right: (40, 80, 20, 40),
    GraphicResizeHandle.bottomRight: (40, 80, 20, 90),
    GraphicResizeHandle.bottom: (40, 80, 80, 90),
    GraphicResizeHandle.bottomLeft: (20, 80, 80, 90),
    GraphicResizeHandle.left: (20, 80, 80, 40),
  };
  for (final entry in handles.entries) {
    test('矩形手柄 ${entry.key.name} 固定对边，支持跨边拖动', () {
      final (left, top, right, bottom) = entry.value;
      final resized = resizeGraphicRm(rect, entry.key, 20, 90);
      expect(
        (resized.startX, resized.startY, resized.endX, resized.endY),
        (
          math.min(left, right),
          math.min(bottom, top),
          math.max(left, right),
          math.max(bottom, top),
        ),
      );
    });
  }
  test('缩放线段、圆与椭圆弧保留几何约束', () {
    final l = resizeGraphicRm(line, GraphicResizeHandle.topLeft, 20, 90);
    expect((l.startX, l.startY, l.endX, l.endY), (80, 40, 20, 90));
    final c = resizeGraphicRm(circle, GraphicResizeHandle.left, 20, 777);
    expect((c.centerX, c.centerY, c.radius), (50, 60, 30));
    final a = resizeGraphicRm(arc, GraphicResizeHandle.topRight, 100, 90);
    expect(
      (a.centerX, a.centerY, a.rx, a.ry, a.startAngle, a.endAngle),
      (70, 70, 30, 20, 350, 20),
    );
    final e = resizeGraphicRm(ellipse, GraphicResizeHandle.bottom, 0, 30);
    expect((e.centerX, e.centerY, e.rx, e.ry), (60, 50, 20, 20));
  });
  test('椭圆奇数直径取整时对边保持原位', () {
    final e = resizeGraphicRm(ellipse, GraphicResizeHandle.left, 31, 0);
    expect((e.centerX, e.rx), (55, 25));
    expect(getGraphicRmBoundingBox(e).maxX, 80);
  });
  test('文字与数值的下边手柄按字号缩放并固定上沿', () {
    for (final g in [label, meter, count]) {
      final resized = resizeGraphicRm(g, GraphicResizeHandle.bottom, 0, 56);
      expect(resized.toJson()['fontSize'], 40);
      expect(getGraphicRmBoundingBox(resized).maxY, 100);
    }
  });
  test('六个对齐方向均按所选联合框，保留列表顺序', () {
    final other = rect.copyWith(
      id: 'second',
      startX: 100,
      startY: 90,
      endX: 120,
      endY: 110,
    );
    final targets = {
      AlignOperation.left: (40, 40, 40, 90),
      AlignOperation.right: (80, 40, 100, 90),
      AlignOperation.centerX: (60, 40, 70, 90),
      AlignOperation.bottom: (40, 40, 100, 40),
      AlignOperation.top: (40, 70, 100, 90),
      AlignOperation.centerY: (40, 55, 100, 65),
    };
    for (final entry in targets.entries) {
      final aligned = alignGraphicsRm([
        rect,
        other,
      ], entry.key).cast<RectGraphic>();
      expect((
        aligned[0].startX,
        aligned[0].startY,
        aligned[1].startX,
        aligned[1].startY,
      ), entry.value);
      expect(aligned.map((g) => g.id), ['r', 'second']);
    }
  });
  test('不同尺寸、无序输入的水平和垂直等间隙分布', () {
    final first = rect.copyWith(startX: 0, startY: 0, endX: 10, endY: 10);
    final mid = rect.copyWith(startX: 20, startY: 20, endX: 50, endY: 60);
    final last = rect.copyWith(startX: 100, startY: 130, endX: 160, endY: 200);
    final input = [last, first, mid];
    final h = alignGraphicsRm(
      input,
      AlignOperation.distributeHorizontal,
    ).cast<RectGraphic>();
    final v = alignGraphicsRm(
      input,
      AlignOperation.distributeVertical,
    ).cast<RectGraphic>();
    expect([h.first, h[1], v.first, v[1]], [last, first, last, first]);
    expect((h.last.startX, h.last.startY, h.last.endX), (40, 20, 70));
    expect((v.last.startX, v.last.startY, v.last.endY), (20, 50, 90));
    expect(alignGraphicsRm([rect], AlignOperation.left), [rect]);
    expect(alignGraphicsRm([], AlignOperation.left), isEmpty);
    expect(alignGraphicsRm([last, mid], AlignOperation.distributeVertical), [
      last,
      mid,
    ]);
  });
  test('UTF-8 字节边界、编辑器短名与变量键', () {
    expect(getUtf8ByteLength('电' * 10), 30);
    expect(getUtf8ByteLength('${'电' * 9}🔋'), 31);
    for (final name in ['x', '!~', 'a_9']) {
      expect(isValidFigureName(name), isTrue);
    }
    for (final name in ['', '电', '☃', 'abcd', ' ', 'a\x00', 'a\n']) {
      expect(isValidFigureName(name), isFalse);
    }
    expect(isValidCIdentifier('_x7'), isTrue);
    expect(isValidCIdentifier('7x'), isFalse);
    expect(isValidCIdentifier('link.rssi'), isFalse);
    expect(isValidVarKey('link.rssi'), isTrue);
    expect(isValidVarKey('link-rate'), isFalse);
    expect(isValidVarKey('.link'), isFalse);
  });
  test('短名过滤、去重、字母前缀及三位 36 进制回退', () {
    expect(allocateFigureName({}, preferred: ' 电A!z4'), 'A!z');
    expect(allocateFigureName({'A!z', 'g01'}, preferred: 'A!z4'), 'g02');
    final used = {
      for (var i = 1; i <= 99; i++) 'g${i.toString().padLeft(2, '0')}',
    };
    expect(allocateFigureName(used), 'a00');
    for (final letter
        in 'abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ'.split('')) {
      for (var i = 0; i < 100; i++) {
        used.add(letter + i.toString().padLeft(2, '0'));
      }
    }
    expect(allocateFigureName(used), '000');
    for (var i = 0; i < 46656; i++) {
      used.add(i.toRadixString(36).padLeft(3, '0'));
    }
    expect(() => allocateFigureName(used), throwsStateError);
  });
  test('内部 ID 使用默认或指定前缀', () {
    expect(createStableId(), matches(RegExp(r'^id_[0-9a-f]{8}$')));
    expect(createStableId('frame'), matches(RegExp(r'^frame_[0-9a-f]{8}$')));
  });
}
