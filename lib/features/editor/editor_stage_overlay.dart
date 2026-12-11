import 'dart:ui';

import 'package:mokairos_protocol/mokairos_protocol.dart';

import '../../core/canvas/canvas_hit_test.dart';

/// 共享视口已应用平移和缩放；柄尺寸、边框和虚线间距保持屏幕像素大小。
void paintEditorOverlay(
  Canvas canvas,
  double scale, {
  required List<MkuiGraphic> selected,
  required bool showHandles,
  Rect? marquee,
  Rect? construction,
}) {
  const accent = Color(0xff00d4ff);
  final border = Paint()
    ..color = accent
    ..style = PaintingStyle.stroke
    ..strokeWidth = 1.5 / scale;
  for (final g in selected) {
    canvas.drawRect(graphicCanvasBounds(g), border);
  }
  if (showHandles && selected.length == 1) {
    final handles = selectionHandles(selected.single, scale: scale);
    for (final handle in handles) {
      if (handle.point != handle.anchor) {
        canvas.drawLine(handle.anchor, handle.point, border);
      }
    }
    for (final handle in handles.reversed) {
      final rect = Rect.fromCenter(
        center: handle.point,
        width: 8 / scale,
        height: 8 / scale,
      );
      final color = switch (handle.kind) {
        CanvasHandleKind.arcStart => const Color(0xffffd60a),
        CanvasHandleKind.resize => const Color(0xff0d1117),
        _ => accent,
      };
      if (handle.kind == CanvasHandleKind.resize) {
        canvas.drawRect(rect, Paint()..color = color);
        canvas.drawRect(rect, border);
      } else {
        canvas.drawCircle(handle.point, 5 / scale, Paint()..color = color);
        canvas.drawCircle(
          handle.point,
          5 / scale,
          Paint()
            ..color = const Color(0xff0d1117)
            ..style = PaintingStyle.stroke
            ..strokeWidth = 1.5 / scale,
        );
      }
    }
  }
  if (marquee != null) {
    canvas.drawRect(marquee, Paint()..color = const Color(0x2000d4ff));
    canvas.drawRect(marquee, border);
  }
  if (construction != null) {
    final path = Path()..addRect(construction);
    for (final segment in path.computeMetrics()) {
      for (double start = 0; start < segment.length; start += 10 / scale) {
        canvas.drawPath(segment.extractPath(start, start + 6 / scale), border);
      }
    }
  }
}

MkuiGraphic dragEditorHandle(
  MkuiGraphic graphic,
  CanvasSelectionHandle handle,
  RmPoint rm,
  Offset point,
) {
  // 用按下时记录的偏移还原真实锚点；预览重排手柄时仍基于同一次抓取。
  final anchor = point - handle.grabOffset;
  final target = handle.grabOffset == Offset.zero
      ? rm
      : canvasPointToRm(anchor.dx, anchor.dy);
  switch (handle.kind) {
    case CanvasHandleKind.resize:
      return resizeGraphicRm(graphic, handle.resize!, target.x, target.y);
    case CanvasHandleKind.lineStart:
    case CanvasHandleKind.lineEnd:
      final line = graphic as LineGraphic;
      return handle.kind == CanvasHandleKind.lineStart
          ? line.copyWith(startX: target.x, startY: target.y)
          : line.copyWith(endX: target.x, endY: target.y);
    case CanvasHandleKind.arcStart:
    case CanvasHandleKind.arcEnd:
      final arc = graphic as ArcGraphic;
      final delta = anchor - graphicCanvasBounds(arc).center;
      final angle = canvasOffsetToRmAngle(delta.dx, delta.dy, arc.rx, arc.ry);
      return handle.kind == CanvasHandleKind.arcStart
          ? arc.copyWith(startAngle: angle)
          : arc.copyWith(endAngle: angle);
  }
}
