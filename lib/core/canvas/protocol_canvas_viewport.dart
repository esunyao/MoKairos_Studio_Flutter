import 'dart:ui' as ui;

import 'package:flutter/gestures.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../state/editor_ui_provider.dart';
import '../state/simulator_provider.dart';
import 'canvas_viewport_math.dart';
import 'protocol_canvas_painter.dart';

part 'viewport_interaction.dart';
part 'viewport_chrome.dart';

/// 指针事件保留原始按键及局部位置，canvasPoint 已移除视口平移和缩放。
typedef CanvasEditCallback = void Function(
  PointerEvent event,
  Offset canvasPoint,
);

class ProtocolCanvasViewportController {
  _ProtocolCanvasViewportState? _view;

  void fit() => _view?._apply(computeFitViewport);
  void zoom100() => _view?._apply(computeReset100Viewport);
  Offset screenToCanvas(Offset local) => _view!._screenToCanvas(local);
  RmPoint canvasToRm(Offset point) => canvasPointToRm(point.dx, point.dy);
}

/// 编辑器与模拟器共用的协议视口，编辑叠层在画板坐标系绘制。
class ProtocolCanvasViewport extends ConsumerStatefulWidget {
  const ProtocolCanvasViewport({
    super.key,
    required this.controller,
    required this.frame,
    required this.editable,
    this.simOverrides = const {},
    this.transientOverrides = const {},
    this.onEditDown,
    this.onEditMove,
    this.onEditUp,
    this.onEditCancel,
    this.paintOverlay,
  });

  final ProtocolCanvasViewportController controller;
  final MkuiFrame frame;
  final bool editable;
  final Map<String, TelemetryOverride> simOverrides;
  final Map<String, MkuiGraphic> transientOverrides;
  final CanvasEditCallback? onEditDown, onEditMove, onEditUp;
  final VoidCallback? onEditCancel;
  final void Function(Canvas canvas, double scale)? paintOverlay;

  @override
  ConsumerState<ProtocolCanvasViewport> createState() =>
      _ProtocolCanvasViewportState();
}
