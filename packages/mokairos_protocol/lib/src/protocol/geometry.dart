import 'dart:math' as math;

import 'constants.dart';
import 'models.dart';

/// 文档坐标为整像素，画布坐标与椭圆锚点保留浮点精度。
typedef RmPoint = ({int x, int y});
typedef CanvasPoint = ({double x, double y});
typedef CanvasOffset = ({double dx, double dy});
typedef RmBoundingBox = ({int minX, int minY, int maxX, int maxY});
typedef CanvasArcRadians = ({
  double startRad,
  double endRad,
  double sweepRad,
  double sweepDeg,
});

int _round(num value) => value is int ? value : (value + 0.5).floor();

/// 与参考编辑器一致，半值向正无穷取整，非有限输入回退至下界。
int clampInt(num value, int min, int max) =>
    value.isFinite ? _round(value.clamp(min, max)) : min;

double rmYToCanvasY(num rmY) => (rmCanvasHeight - rmY).toDouble();
int canvasYToRmY(num canvasY) =>
    clampInt(rmCanvasHeight - canvasY, 0, rmCanvasHeight);
CanvasPoint rmPointToCanvas(num rmX, num rmY) =>
    (x: rmX.toDouble(), y: rmYToCanvasY(rmY));
RmPoint canvasPointToRm(num canvasX, num canvasY) =>
    (x: clampInt(canvasX, 0, rmCanvasWidth), y: canvasYToRmY(canvasY));

int normalizeAngleDeg(num deg) => deg.isFinite ? _round(deg % 360) % 360 : 0;

/// 从十二点钟方向顺时针扫描。起止重合表示整周。
CanvasArcRadians rmArcToCanvasRadians(num startDeg, num endDeg) {
  final start = startDeg.isFinite ? startDeg % 360 : 0;
  final end = endDeg.isFinite ? endDeg % 360 : 0;
  final sweepDeg = (start == end ? 360 : (end - start) % 360).toDouble();
  final startRad = (start - 90) * math.pi / 180;
  final sweepRad = sweepDeg * math.pi / 180;
  return (
    startRad: startRad,
    endRad: startRad + sweepRad,
    sweepRad: sweepRad,
    sweepDeg: sweepDeg,
  );
}

CanvasOffset rmAngleToCanvasOffset(num angleDeg, num rx, num ry) {
  final radians = (angleDeg - 90) * math.pi / 180;
  return (dx: rx * math.cos(radians), dy: ry * math.sin(radians));
}

int canvasOffsetToRmAngle(num dx, num dy, num rx, num ry) => normalizeAngleDeg(
  math.atan2(dy / math.max(1, ry), dx / math.max(1, rx)) * 180 / math.pi + 90,
);

int _x(num x) => clampInt(x, 0, rmCanvasWidth);
int _y(num y) => clampInt(y, 0, rmCanvasHeight);
int _axis(int size) => clampInt(
  size.abs(),
  RmProtocolLimits.minSemiAxis,
  RmProtocolLimits.maxSemiAxis,
);
int _radius(int size) => clampInt(
  size.abs(),
  RmProtocolLimits.minRadius,
  RmProtocolLimits.maxRadius,
);
int _font(num size) =>
    clampInt(size, RmProtocolLimits.minFontSize, RmProtocolLimits.maxFontSize);

double _roundFloat(double value) {
  if (!value.isFinite) return 0;
  // 此量级的 double 已无小数位；直接返回也避免放大时溢出。
  if (value.abs() >= 4503599627370496) return value;
  final scaled = value * RmProtocolLimits.floatScaleFactor;
  return (scaled + 0.5).floorToDouble() / RmProtocolLimits.floatScaleFactor;
}

/// 保留线段端点方向，只对矩形重排端点。显示、绑定与分组信息随副本保留。
T normalizeGraphic<T extends MkuiGraphic>(T graphic) {
  final g = graphic.copyWith(
    layer: clampInt(
      graphic.layer,
      RmProtocolLimits.minLayer,
      RmProtocolLimits.maxLayer,
    ),
    color: clampInt(graphic.color, 0, rmProtocolColors.length - 1),
    lineWidth: clampInt(
      graphic.lineWidth,
      RmProtocolLimits.minLineWidth,
      RmProtocolLimits.maxLineWidth,
    ),
  );
  return (switch (g) {
    LineGraphic() => g.copyWith(
      startX: _x(g.startX),
      startY: _y(g.startY),
      endX: _x(g.endX),
      endY: _y(g.endY),
    ),
    RectGraphic() => g.copyWith(
      startX: _x(math.min(g.startX, g.endX)),
      startY: _y(math.min(g.startY, g.endY)),
      endX: _x(math.max(g.startX, g.endX)),
      endY: _y(math.max(g.startY, g.endY)),
    ),
    CircleGraphic() => g.copyWith(
      centerX: _x(g.centerX),
      centerY: _y(g.centerY),
      radius: _radius(g.radius),
    ),
    EllipseGraphic() => g.copyWith(
      centerX: _x(g.centerX),
      centerY: _y(g.centerY),
      rx: _axis(g.rx),
      ry: _axis(g.ry),
    ),
    ArcGraphic() => g.copyWith(
      centerX: _x(g.centerX),
      centerY: _y(g.centerY),
      rx: _axis(g.rx),
      ry: _axis(g.ry),
      startAngle: normalizeAngleDeg(g.startAngle),
      endAngle: normalizeAngleDeg(g.endAngle),
    ),
    TextGraphic() => g.copyWith(
      x: _x(g.x),
      y: _y(g.y),
      fontSize: _font(g.fontSize),
    ),
    FloatGraphic() => g.copyWith(
      x: _x(g.x),
      y: _y(g.y),
      fontSize: _font(g.fontSize),
      value: _roundFloat(g.value),
    ),
    IntGraphic() => g.copyWith(
      x: _x(g.x),
      y: _y(g.y),
      fontSize: _font(g.fontSize),
      value: clampInt(
        g.value,
        RmProtocolLimits.int32Min,
        RmProtocolLimits.int32Max,
      ),
    ),
  }) as T;
}

RmBoundingBox _corners(int x1, int y1, int x2, int y2) => (
  minX: math.min(x1, x2),
  maxX: math.max(x1, x2),
  minY: math.min(y1, y2),
  maxY: math.max(y1, y2),
);
RmBoundingBox _oval(int cx, int cy, int rx, int ry) =>
    _corners(cx - rx, cy - ry, cx + rx, cy + ry);

RmBoundingBox _label(int x, int y, int font, int length, double factor) =>
    _corners(
      x,
      y,
      x + math.max(20, _round(length * font * factor)),
      y - math.max(12, _round(font * 1.1)),
    );

/// 保留越界边缘供预检使用。圆弧使用完整椭圆框，文字沿用编辑器的估算宽高。
RmBoundingBox getGraphicRmBoundingBox(MkuiGraphic graphic) => switch (graphic) {
  LineGraphic(:final startX, :final startY, :final endX, :final endY) ||
  RectGraphic(
    :final startX,
    :final startY,
    :final endX,
    :final endY,
  ) => _corners(startX, startY, endX, endY),
  CircleGraphic() => _oval(
    graphic.centerX,
    graphic.centerY,
    graphic.radius,
    graphic.radius,
  ),
  EllipseGraphic(:final centerX, :final centerY, :final rx, :final ry) ||
  ArcGraphic(
    :final centerX,
    :final centerY,
    :final rx,
    :final ry,
  ) => _oval(centerX, centerY, rx, ry),
  TextGraphic() => _label(
    graphic.x,
    graphic.y,
    graphic.fontSize,
    graphic.text.length,
    0.72,
  ),
  FloatGraphic() => _label(
    graphic.x,
    graphic.y,
    graphic.fontSize,
    graphic.value.toStringAsFixed(3).length,
    0.65,
  ),
  IntGraphic() => _label(
    graphic.x,
    graphic.y,
    graphic.fontSize,
    graphic.value.toString().length,
    0.65,
  ),
};

/// 按文档坐标增量平移，然后应用协议边界。
T translateGraphicRm<T extends MkuiGraphic>(T g, num dx, num dy) {
  final x = dx.isFinite ? _round(dx) : 0;
  final y = dy.isFinite ? _round(dy) : 0;
  final moved = switch (g as MkuiGraphic) {
    LineGraphic s => s.copyWith(
      startX: s.startX + x,
      startY: s.startY + y,
      endX: s.endX + x,
      endY: s.endY + y,
    ),
    RectGraphic s => s.copyWith(
      startX: s.startX + x,
      startY: s.startY + y,
      endX: s.endX + x,
      endY: s.endY + y,
    ),
    CircleGraphic s => s.copyWith(
      centerX: s.centerX + x,
      centerY: s.centerY + y,
    ),
    EllipseGraphic s => s.copyWith(
      centerX: s.centerX + x,
      centerY: s.centerY + y,
    ),
    ArcGraphic s => s.copyWith(centerX: s.centerX + x, centerY: s.centerY + y),
    TextGraphic s => s.copyWith(x: s.x + x, y: s.y + y),
    FloatGraphic s => s.copyWith(x: s.x + x, y: s.y + y),
    IntGraphic s => s.copyWith(x: s.x + x, y: s.y + y),
  };
  return normalizeGraphic(moved) as T;
}

enum GraphicResizeHandle {
  topLeft(-1, 1),
  top(0, 1),
  topRight(1, 1),
  right(1, 0),
  bottomRight(1, -1),
  bottom(0, -1),
  bottomLeft(-1, -1),
  left(-1, 0);

  const GraphicResizeHandle(this.horizontal, this.vertical);
  final int horizontal;
  final int vertical;
}

/// 将手柄拖到绝对 RM 坐标。矩形可跨过对边，线段同时保留端点身份；
/// 圆与文字维持比例，角手柄以较大的缩放比为准，边手柄固定对边中点。
T resizeGraphicRm<T extends MkuiGraphic>(
  T graphic,
  GraphicResizeHandle handle,
  num rmX,
  num rmY,
) {
  final g = normalizeGraphic(graphic);
  final box = getGraphicRmBoundingBox(g);
  final hx = handle.horizontal;
  final hy = handle.vertical;
  final left = hx < 0 ? _x(rmX) : box.minX;
  final right = hx > 0 ? _x(rmX) : box.maxX;
  final bottom = hy < 0 ? _y(rmY) : box.minY;
  final top = hy > 0 ? _y(rmY) : box.maxY;
  // 整数半轴只能表达偶数直径：将一个像素的舍入差放在拖动端。
  ({int center, int radius}) resizeAxis(int first, int last, int side) {
    final radius = _axis(_round((last - first).abs() / 2));
    final direction = last >= first ? 1 : -1;
    final center = side < 0
        ? last - direction * radius
        : first + direction * radius;
    return (center: center, radius: radius);
  }

  final xAxis = resizeAxis(left, right, hx);
  final yAxis = resizeAxis(bottom, top, hy);
  final resized = switch (g as MkuiGraphic) {
    RectGraphic s => s.copyWith(
      startX: left,
      startY: bottom,
      endX: right,
      endY: top,
    ),
    LineGraphic s => s.copyWith(
      startX: s.startX <= s.endX ? left : right,
      endX: s.startX <= s.endX ? right : left,
      startY: s.startY <= s.endY ? bottom : top,
      endY: s.startY <= s.endY ? top : bottom,
    ),
    EllipseGraphic s => s.copyWith(
      centerX: xAxis.center,
      centerY: yAxis.center,
      rx: xAxis.radius,
      ry: yAxis.radius,
    ),
    ArcGraphic s => s.copyWith(
      centerX: xAxis.center,
      centerY: yAxis.center,
      rx: xAxis.radius,
      ry: yAxis.radius,
    ),
    CircleGraphic() || FloatGraphic() || IntGraphic() || TextGraphic() =>
      _resizeProportional(g, handle, left, right, bottom, top, box),
  };
  return normalizeGraphic(resized) as T;
}

MkuiGraphic _resizeProportional(
  MkuiGraphic g,
  GraphicResizeHandle handle,
  int left,
  int right,
  int bottom,
  int top,
  RmBoundingBox old,
) {
  final hx = handle.horizontal;
  final hy = handle.vertical;
  final scaleX = (right - left).abs() / (old.maxX - old.minX);
  final scaleY = (top - bottom).abs() / (old.maxY - old.minY);
  final scale = hx == 0
      ? scaleY
      : hy == 0
      ? scaleX
      : math.max(scaleX, scaleY);
  final sized = switch (g) {
    CircleGraphic() => g.copyWith(radius: _radius(_round(g.radius * scale))),
    TextGraphic() => g.copyWith(fontSize: _font(g.fontSize * scale)),
    FloatGraphic() => g.copyWith(fontSize: _font(g.fontSize * scale)),
    IntGraphic() => g.copyWith(fontSize: _font(g.fontSize * scale)),
    _ => throw StateError('此图元不支持等比缩放'),
  };
  final box = getGraphicRmBoundingBox(sized);
  // 以拖动前的对边为锚；穿越对边后改用新框的另一侧。
  num shift(int side, int first, int last, int newMin, int newMax) {
    if (side == 0) return (first + last - newMin - newMax) / 2;
    final fixed = side < 0 ? last : first;
    final moving = side < 0 ? first : last;
    return fixed -
        (moving < fixed || (moving == fixed && side < 0) ? newMax : newMin);
  }

  return translateGraphicRm(
    sized,
    shift(hx, left, right, box.minX, box.maxX),
    shift(hy, bottom, top, box.minY, box.maxY),
  );
}

enum AlignOperation {
  left,
  right,
  centerX,
  top,
  bottom,
  centerY,
  distributeHorizontal,
  distributeVertical,
}

/// 以所选图元的联合包围盒对齐。等距分布保持首末位置，输出仍采用输入顺序。
List<MkuiGraphic> alignGraphicsRm(
  List<MkuiGraphic> graphics,
  AlignOperation operation,
) {
  final result = List.of(graphics);
  if (result.length < 2) return result;
  final boxes = graphics.map(getGraphicRmBoundingBox).toList();
  if (operation == AlignOperation.distributeHorizontal ||
      operation == AlignOperation.distributeVertical) {
    if (result.length < 3) return result;
    final horizontal = operation == AlignOperation.distributeHorizontal;
    int start(int i) => horizontal ? boxes[i].minX : boxes[i].minY;
    int end(int i) => horizontal ? boxes[i].maxX : boxes[i].maxY;
    final order = List.generate(result.length, (i) => i)
      ..sort((a, b) {
        final byStart = start(a).compareTo(start(b));
        return byStart == 0 ? a.compareTo(b) : byStart;
      });
    final occupied = order.fold(0, (sum, i) => sum + end(i) - start(i));
    final gap =
        (end(order.last) - start(order.first) - occupied) / (order.length - 1);
    var occupiedBefore = end(order.first) - start(order.first);
    for (var rank = 1; rank < order.length - 1; rank++) {
      final i = order[rank];
      final offset =
          _round(start(order.first) + occupiedBefore + gap * rank) - start(i);
      result[i] = translateGraphicRm(
        graphics[i],
        horizontal ? offset : 0,
        horizontal ? 0 : offset,
      );
      occupiedBefore += end(i) - start(i);
    }
    return result;
  }
  final left = boxes.map((b) => b.minX).reduce(math.min);
  final right = boxes.map((b) => b.maxX).reduce(math.max);
  final bottom = boxes.map((b) => b.minY).reduce(math.min);
  final top = boxes.map((b) => b.maxY).reduce(math.max);
  for (var i = 0; i < boxes.length; i++) {
    final b = boxes[i];
    final (dx, dy) = switch (operation) {
      AlignOperation.left => (left - b.minX, 0),
      AlignOperation.right => (right - b.maxX, 0),
      AlignOperation.centerX => (
        _round((left + right) / 2) - _round((b.minX + b.maxX) / 2),
        0,
      ),
      AlignOperation.top => (0, top - b.maxY),
      AlignOperation.bottom => (0, bottom - b.minY),
      AlignOperation.centerY => (
        0,
        _round((top + bottom) / 2) - _round((b.minY + b.maxY) / 2),
      ),
      _ => throw StateError('等距分布应在排序后处理'),
    };
    result[i] = translateGraphicRm(graphics[i], dx, dy);
  }
  return result;
}
