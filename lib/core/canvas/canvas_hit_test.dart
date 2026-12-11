import 'dart:math' as math;
import 'dart:ui';

import 'package:mokairos_protocol/mokairos_protocol.dart';

/// 每层保留文档顺序。命中和绘制使用同一个可见图元序列。
List<MkuiGraphic> visibleCanvasGraphics({
  required MkuiFrame frame,
  required Set<int> visibleLayers,
  Map<String, MkuiGraphic> transientOverrides = const {},
  bool unlockedOnly = false,
}) {
  final groups = {for (final group in frame.groups) group.id: group};
  final layers = List.generate(10, (_) => <MkuiGraphic>[]);
  for (final original in frame.graphics) {
    final g = transientOverrides[original.id] ?? original;
    final group = groups[g.groupId];
    if (!g.visible ||
        group?.visible == false ||
        !visibleLayers.contains(g.layer) ||
        g.layer < 0 ||
        g.layer >= layers.length ||
        (unlockedOnly && (g.locked || group?.locked == true))) {
      continue;
    }
    layers[g.layer].add(g);
  }
  return layers.expand((layer) => layer).toList(growable: false);
}

Offset _point(int x, int y) => Offset(x.toDouble(), rmYToCanvasY(y));

Rect graphicCanvasBounds(MkuiGraphic graphic) {
  final b = getGraphicRmBoundingBox(graphic);
  return Rect.fromPoints(_point(b.minX, b.maxY), _point(b.maxX, b.minY));
}

double _segmentDistance(Offset p, Offset a, Offset b) {
  final d = b - a;
  if (d.distanceSquared == 0) return (p - a).distance;
  final v = p - a;
  final t = ((v.dx * d.dx + v.dy * d.dy) / d.distanceSquared).clamp(0.0, 1.0);
  return (v - d * t).distance;
}

/// 对称到第一象限，在椭圆参数角上二分距离平方的导数，保留扁椭圆短轴附近精度。
double _ellipseDistance(Offset delta, double rx, double ry) {
  final x = delta.dx.abs(), y = delta.dy.abs();
  var lo = 0.0, hi = math.pi / 2;
  for (var i = 0; i < 32; i++) {
    final a = (lo + hi) / 2;
    final s = math.sin(a), c = math.cos(a);
    final derivative = (ry * ry - rx * rx) * s * c + rx * x * s - ry * y * c;
    if (derivative < 0) {
      lo = a;
    } else {
      hi = a;
    }
  }
  final a = (lo + hi) / 2;
  return Offset(rx * math.cos(a) - x, ry * math.sin(a) - y).distance;
}

bool _hit(MkuiGraphic g, Offset p, double tolerance) {
  final bounds = graphicCanvasBounds(g);
  if (!bounds.inflate(tolerance + 0.000001).contains(p)) return false;
  switch (g) {
    case LineGraphic():
      return _segmentDistance(
            p,
            _point(g.startX, g.startY),
            _point(g.endX, g.endY),
          ) <=
          tolerance;
    case RectGraphic():
      final nearest = Offset(
        p.dx.clamp(bounds.left, bounds.right),
        p.dy.clamp(bounds.top, bounds.bottom),
      );
      return (p - nearest).distance <= tolerance;
    case CircleGraphic():
      return ((p - bounds.center).distance - g.radius).abs() <= tolerance;
    case ArcGraphic():
      final delta = p - bounds.center;
      final sweep = rmArcToCanvasRadians(g.startAngle, g.endAngle);
      final angle = canvasOffsetToRmAngle(delta.dx, delta.dy, g.rx, g.ry);
      if ((angle - g.startAngle) % 360 > sweep.sweepDeg) return false;
      return _ellipseDistance(delta, g.rx.toDouble(), g.ry.toDouble()) <=
          tolerance;
    case EllipseGraphic():
      return _ellipseDistance(
            p - bounds.center,
            g.rx.toDouble(),
            g.ry.toDouble(),
          ) <=
          tolerance;
    case FloatGraphic() || IntGraphic() || TextGraphic():
      return true;
  }
}

MkuiGraphic? hitTestGraphicAtCanvasPoint({
  required MkuiFrame frame,
  required Offset canvasPoint,
  required Set<int> visibleLayers,
  required double scale,
  Map<String, MkuiGraphic> transientOverrides = const {},
}) {
  // 图元绘制被画板裁剪。边界本身可命中，但容差不能延伸到外围工作区。
  if (canvasPoint.dx < 0 ||
      canvasPoint.dx > rmCanvasWidth ||
      canvasPoint.dy < 0 ||
      canvasPoint.dy > rmCanvasHeight) {
    return null;
  }
  for (final g in visibleCanvasGraphics(
    frame: frame,
    visibleLayers: visibleLayers,
    transientOverrides: transientOverrides,
    unlockedOnly: true,
  ).reversed) {
    if (_hit(g, canvasPoint, math.max(12.0, g.lineWidth + 8.0) / scale)) {
      return g;
    }
  }
  return null;
}

enum CanvasHandleKind { resize, lineStart, lineEnd, arcStart, arcEnd }

typedef CanvasSelectionHandle = ({
  CanvasHandleKind kind,
  GraphicResizeHandle? resize,
  Offset anchor,
  Offset point,
  Offset grabOffset,
});

/// anchor 是真实几何位置，point 是可见柄中心。相邻圆弧柄至少相隔两个命中半径。
List<CanvasSelectionHandle> selectionHandles(
  MkuiGraphic graphic, {
  double scale = 1,
}) {
  if (graphic.locked || !graphic.visible) return [];
  final handles = <CanvasSelectionHandle>[];
  final box = graphicCanvasBounds(graphic);
  void add(
    CanvasHandleKind kind,
    Offset anchor, {
    GraphicResizeHandle? resize,
  }) {
    var point = anchor;
    if (graphic is ArcGraphic) {
      final spacing = 16 / scale;
      final radial = anchor - box.center;
      final direction = radial.distance == 0
          ? const Offset(0, -1)
          : radial / radial.distance;
      while (handles.any((h) => (h.point - point).distance < spacing - 1e-9)) {
        point += direction * spacing;
      }
    }
    handles.add((
      kind: kind,
      resize: resize,
      anchor: anchor,
      point: point,
      grabOffset: point - anchor,
    ));
  }

  if (graphic is LineGraphic) {
    add(CanvasHandleKind.lineStart, _point(graphic.startX, graphic.startY));
    add(CanvasHandleKind.lineEnd, _point(graphic.endX, graphic.endY));
    return handles;
  }
  if (graphic is ArcGraphic) {
    Offset arcPoint(int angle) {
      final offset = rmAngleToCanvasOffset(angle, graphic.rx, graphic.ry);
      return box.center + Offset(offset.dx, offset.dy);
    }

    // 优先保留真实起止角。整周或近重合时，第二个角柄沿径向外移。
    add(CanvasHandleKind.arcStart, arcPoint(graphic.startAngle));
    add(CanvasHandleKind.arcEnd, arcPoint(graphic.endAngle));
  }
  for (final handle in GraphicResizeHandle.values) {
    add(
      CanvasHandleKind.resize,
      box.center +
          Offset(
            handle.horizontal * box.width / 2,
            -handle.vertical * box.height / 2,
          ),
      resize: handle,
    );
  }
  return handles;
}

CanvasSelectionHandle? hitTestSelectionHandle({
  required MkuiGraphic graphic,
  required Offset canvasPoint,
  required double scale,
}) {
  CanvasSelectionHandle? nearest;
  var distance = 8.0 / scale;
  for (final handle in selectionHandles(graphic, scale: scale)) {
    final d = (canvasPoint - handle.point).distance;
    if (d <= distance && (nearest == null || d < distance - 1e-9)) {
      nearest = (
        kind: handle.kind,
        resize: handle.resize,
        point: handle.point,
        anchor: handle.anchor,
        grabOffset: canvasPoint - handle.anchor,
      );
      distance = d;
    }
  }
  return nearest;
}
