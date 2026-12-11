import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';

import '../state/simulator_provider.dart';
import 'canvas_hit_test.dart';

/// 先绘工作区和参考底图，再绘协议图元，最后交由编辑器绘制交互叠层。
class ProtocolCanvasPainter extends CustomPainter {
  ProtocolCanvasPainter({
    required this.frame,
    required this.previewTeam,
    required this.visibleLayers,
    required this.showGrid,
    required this.showBackground,
    required this.backgroundOpacity,
    this.backgroundImage,
    required this.scale,
    required this.offset,
    this.simOverrides = const {},
    this.transientOverrides = const {},
    this.paintOverlay,
  });
  final MkuiFrame frame;
  final TeamSide previewTeam;
  final Set<int> visibleLayers;
  final bool showGrid, showBackground;
  final double backgroundOpacity, scale;
  final ui.Image? backgroundImage;
  final Offset offset;
  final Map<String, TelemetryOverride> simOverrides;
  final Map<String, MkuiGraphic> transientOverrides;
  final void Function(Canvas, double)? paintOverlay;

  @override
  void paint(Canvas canvas, Size size) {
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    if (showGrid) {
      final step = 48 * scale;
      final paint = Paint()..color = const Color(0x3894a3b8);
      final radius = math.max(1.2, 0.8 * scale);
      for (
        var x = offset.dx % step - step;
        x < size.width + radius;
        x += step
      ) {
        for (
          var y = offset.dy % step - step;
          y < size.height + radius;
          y += step
        ) {
          canvas.drawCircle(Offset(x, y), radius, paint);
        }
      }
    }
    canvas.translate(offset.dx, offset.dy);
    canvas.scale(scale);
    final board = Rect.fromLTWH(
      0,
      0,
      rmCanvasWidth.toDouble(),
      rmCanvasHeight.toDouble(),
    );
    canvas.drawRect(board, Paint()..color = const Color(0xff35383f));
    canvas.drawRect(
      board,
      Paint()
        ..style = PaintingStyle.stroke
        ..strokeWidth = 2 / math.max(0.25, scale)
        ..color = const Color(0xff475569),
    );
    canvas.save();
    canvas.clipRect(board);
    final image = backgroundImage;
    if (showBackground && image != null) {
      canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        board,
        Paint()..color = Color.fromRGBO(255, 255, 255, backgroundOpacity),
      );
    }
    for (final graphic in visibleCanvasGraphics(
      frame: frame,
      visibleLayers: visibleLayers,
      transientOverrides: transientOverrides,
    )) {
      final override = simOverrides[graphic.id];
      if (override?.visible != false) _paintGraphic(canvas, graphic, override);
    }
    canvas.restore();
    paintOverlay?.call(canvas, scale);
    canvas.restore();
  }

  /// 图元颜色只从协议色表取得，模拟遥测只覆盖当前帧的显示值。
  void _paintGraphic(
    Canvas canvas,
    MkuiGraphic g,
    TelemetryOverride? override,
  ) {
    final hex = getProtocolColorHex(override?.color ?? g.color, previewTeam);
    final color = Color(0xff000000 | int.parse(hex.substring(1), radix: 16));
    final paint = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeCap = StrokeCap.butt
      ..strokeJoin = StrokeJoin.miter
      ..strokeWidth = g.lineWidth.toDouble();
    switch (g) {
      case LineGraphic():
        canvas.drawLine(
          Offset(g.startX.toDouble(), rmYToCanvasY(g.startY)),
          Offset(
            (override?.endX ?? g.endX).toDouble(),
            rmYToCanvasY(override?.endY ?? g.endY),
          ),
          paint,
        );
      case RectGraphic():
        canvas.drawRect(graphicCanvasBounds(g), paint);
      case CircleGraphic():
        canvas.drawCircle(
          Offset(g.centerX.toDouble(), rmYToCanvasY(g.centerY)),
          g.radius.toDouble(),
          paint,
        );
      case EllipseGraphic():
        canvas.drawOval(graphicCanvasBounds(g), paint);
      case ArcGraphic():
        final arc = rmArcToCanvasRadians(
          override?.startAngle ?? g.startAngle,
          override?.endAngle ?? g.endAngle,
        );
        final rect = graphicCanvasBounds(g);
        if (arc.sweepDeg >= 360) {
          canvas.drawOval(rect, paint);
        } else {
          canvas.drawArc(rect, arc.startRad, arc.sweepRad, false, paint);
        }
      case FloatGraphic(:final x, :final y, :final fontSize) ||
          IntGraphic(:final x, :final y, :final fontSize) ||
          TextGraphic(:final x, :final y, :final fontSize):
        final label = switch (g) {
          FloatGraphic() => (override?.value ?? g.value).toStringAsFixed(3),
          IntGraphic() => (override?.value ?? g.value).round().toString(),
          TextGraphic() => override?.text ?? g.text,
          _ => throw StateError('不支持的文本图元'),
        };
        final painter = TextPainter(
          text: TextSpan(
            text: label,
            style: TextStyle(
              fontFamily: 'JetBrainsMono',
              fontSize: fontSize.toDouble(),
              color: color,
            ),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        painter.paint(canvas, Offset(x.toDouble(), rmYToCanvasY(y)));
        painter.dispose();
    }
  }

  @override
  bool shouldRepaint(ProtocolCanvasPainter old) =>
      old.frame != frame ||
      old.previewTeam != previewTeam ||
      old.visibleLayers != visibleLayers ||
      old.showGrid != showGrid ||
      old.showBackground != showBackground ||
      old.backgroundOpacity != backgroundOpacity ||
      old.backgroundImage != backgroundImage ||
      old.scale != scale ||
      old.offset != offset ||
      old.simOverrides != simOverrides ||
      old.transientOverrides != transientOverrides ||
      paintOverlay != null ||
      old.paintOverlay != null;
}
