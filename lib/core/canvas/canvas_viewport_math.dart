import 'dart:math' as math;
import 'dart:ui';

import 'package:mokairos_protocol/mokairos_protocol.dart';

typedef CanvasViewportTransform = ({double scale, Offset offset});

CanvasViewportTransform _center(Size container, double scale) => (
  scale: scale,
  offset: Offset(
    (container.width - rmCanvasWidth * scale) / 2,
    (container.height - rmCanvasHeight * scale) / 2,
  ),
);

/// 四周预留 56 个屏幕逻辑像素，超宽屏与超高屏均保持画板比例。
CanvasViewportTransform computeFitViewport(Size container) {
  final width = math.max(120.0, container.width - 112);
  final height = math.max(120.0, container.height - 112);
  return _center(
    container,
    math.min(1.5, math.min(width / rmCanvasWidth, height / rmCanvasHeight)),
  );
}

CanvasViewportTransform computeReset100Viewport(Size container) =>
    _center(container, 1);

/// 缩放前后鼠标指针指向同一画板坐标，边界钳位后仍用实际倍率求平移。
CanvasViewportTransform computeWheelZoom({
  required double oldScale,
  required Offset oldOffset,
  required Offset pointerLocal,
  required double deltaY,
}) {
  if (deltaY == 0) return (scale: oldScale, offset: oldOffset);
  final scale = (deltaY < 0 ? oldScale * 1.08 : oldScale / 1.08).clamp(
    0.15,
    6.0,
  );
  return (
    scale: scale,
    offset: pointerLocal - (pointerLocal - oldOffset) * (scale / oldScale),
  );
}
