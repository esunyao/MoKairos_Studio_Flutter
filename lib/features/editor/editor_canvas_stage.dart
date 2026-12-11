import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/canvas/canvas_hit_test.dart';
import '../../core/canvas/protocol_canvas_viewport.dart';
import '../../core/state/document_provider.dart';
import '../../core/state/editor_ui_provider.dart';
import 'align_toolbar.dart';
import 'editor_actions.dart';
import 'editor_stage_menu.dart';
import 'editor_stage_overlay.dart';

class EditorCanvasStage extends ConsumerStatefulWidget {
  const EditorCanvasStage({super.key, required this.controller});
  final ProtocolCanvasViewportController controller;
  @override
  ConsumerState<EditorCanvasStage> createState() => _EditorCanvasStageState();
}

enum _Drag { marquee, move, handle, insert }

class _EditorCanvasStageState extends ConsumerState<EditorCanvasStage> {
  _Drag? drag;
  int? pointer;
  Offset start = Offset.zero, current = Offset.zero;
  Set<String> initialSelection = const {};
  List<MkuiGraphic> originals = const [];
  Map<String, MkuiGraphic> preview = const {};
  CanvasSelectionHandle? handle;
  MkuiGraphic? menuTarget;

  EditorActions get actions => EditorActions(ref);
  MkuiFrame get frame => ref.read(documentProvider).activeFrame!;
  RmPoint rm(Offset p) => widget.controller.canvasToRm(p);

  List<MkuiGraphic> editableGraphics() => visibleCanvasGraphics(
    frame: frame,
    visibleLayers: actions.state.visibleLayers,
    unlockedOnly: true,
  );

  MkuiGraphic? hit(Offset p, {bool includeLocked = false}) {
    final state = actions.state;
    // 右键允许解锁已锁定图元。沿用共享命中算法的轮廓和图层顺序。
    var target = frame;
    if (includeLocked && target.graphics.any((g) => g.locked)) {
      target = target.copyWith(
        graphics: [
          for (final g in target.graphics)
            g.locked ? g.copyWith(locked: false) : g,
        ],
      );
    }
    final found = hitTestGraphicAtCanvasPoint(
      frame: target,
      canvasPoint: p,
      visibleLayers: state.visibleLayers,
      scale: state.scale,
    );
    return found;
  }

  void down(PointerEvent event, Offset point) {
    if (pointer != null || event.buttons != kPrimaryButton) return;
    final state = actions.state;
    final tool = state.activeTool;
    if (tool == CanvasTool.pan) return;
    if (tool.kind != null &&
        (point.dx < 0 ||
            point.dx > rmCanvasWidth ||
            point.dy < 0 ||
            point.dy > rmCanvasHeight)) {
      return;
    }
    pointer = event.pointer;
    start = current = point;
    if (tool.kind != null) {
      setState(() => drag = _Drag.insert);
      return;
    }
    final shift = HardwareKeyboard.instance.isShiftPressed;
    final editable = editableGraphics();
    final selected = editable
        .where((g) => state.selectedIds.contains(g.id))
        .toList();
    if (!shift && state.selectedIds.length == 1 && selected.length == 1) {
      handle = hitTestSelectionHandle(
        graphic: selected.single,
        canvasPoint: point,
        scale: state.scale,
      );
      if (handle != null) {
        originals = selected;
        setState(() => drag = _Drag.handle);
        return;
      }
    }
    final target = hit(point);
    if (target == null) {
      initialSelection = shift ? state.selectedIds : const {};
      if (!shift) actions.ui.clearSelection();
      setState(() => drag = _Drag.marquee);
      return;
    }
    if (shift) {
      actions.ui.toggleSelection(target.id);
    } else if (!state.selectedIds.contains(target.id)) {
      actions.ui.setSelectedIds([target.id]);
    }
    final ids = actions.state.selectedIds;
    if (!ids.contains(target.id)) {
      cancel();
      return;
    }
    originals = editable.where((g) => ids.contains(g.id)).toList();
    setState(() => drag = _Drag.move);
  }

  /// 预览始终从按下瞬间的原始几何计算，松手时只写一次历史。
  void updatePreview(Offset point) {
    current = point;
    final end = rm(point), origin = rm(start);
    if (drag == _Drag.move) {
      preview = {
        for (final g in originals)
          g.id: translateGraphicRm(g, end.x - origin.x, end.y - origin.y),
      };
    } else if (drag == _Drag.handle) {
      final g = originals.single;
      preview = {g.id: dragEditorHandle(g, handle!, end, point)};
    }
  }

  void move(PointerEvent event, Offset point) {
    if (pointer != event.pointer || current == point) return;
    setState(() => updatePreview(point));
  }

  void up(PointerEvent event, Offset point) {
    if (pointer != event.pointer) return;
    updatePreview(point);
    final end = rm(point), origin = rm(start);
    final distance = (point - start).distance * actions.state.scale;
    switch (drag) {
      case _Drag.insert:
        final kind = actions.state.activeTool.kind;
        if (kind != null) {
          actions.insert(kind, origin, distance > 6 ? end : null);
        }
      case _Drag.move:
        if (end != origin) {
          actions.document.moveGraphicsDelta(
            originals.map((g) => g.id),
            end.x - origin.x,
            end.y - origin.y,
          );
        }
      case _Drag.handle:
        if (point != start) {
          final g = preview.values.single;
          actions.document.updateGraphic(g.id, (_) => g);
        }
      case _Drag.marquee:
        final box = Rect.fromPoints(start, point);
        if (distance > 4) {
          actions.ui.setSelectedIds({
            ...initialSelection,
            for (final g in editableGraphics())
              if (_intersects(box, graphicCanvasBounds(g))) g.id,
          });
        }
      case null:
        break;
    }
    cancel();
  }

  void cancel() {
    if (pointer == null) return;
    setState(() {
      pointer = null;
      drag = null;
      handle = null;
      originals = const [];
      preview = const {};
      initialSelection = const {};
    });
  }

  // 视口按下时获得焦点。先丢弃指针会话，后续移动和松手都不能提交。
  KeyEventResult _onStageKey(FocusNode node, KeyEvent event) {
    if (pointer == null ||
        event is! KeyDownEvent ||
        event.logicalKey != LogicalKeyboardKey.escape) {
      return KeyEventResult.ignored;
    }
    cancel();
    actions.returnToSelectionTool();
    return KeyEventResult.handled;
  }

  // 包含接触边界及水平/垂直线段的零面积包围盒。
  bool _intersects(Rect a, Rect b) =>
      a.left <= b.right &&
      a.right >= b.left &&
      a.top <= b.bottom &&
      a.bottom >= b.top;

  @override
  Widget build(BuildContext context) {
    final active = ref.watch(documentProvider.select((s) => s.activeFrame));
    ref.listen(
      documentProvider.select((s) => s.activeFrame),
      (_, _) => cancel(),
    );
    ref.listen(
      editorUiProvider.select((s) => s.activeTool),
      (_, _) => cancel(),
    );
    ref.listen(editorUiProvider, (before, after) {
      if (!setEquals(before?.selectedIds, after.selectedIds) ||
          !setEquals(before?.visibleLayers, after.visibleLayers)) {
        setState(() {});
      }
    });
    if (active == null) return const SizedBox.shrink();
    final state = actions.state;
    final selected = visibleCanvasGraphics(
      frame: active,
      visibleLayers: state.visibleLayers,
      transientOverrides: preview,
    ).where((g) => state.selectedIds.contains(g.id)).toList();
    final showHandles =
        state.selectedIds.length == 1 &&
        selected.length == 1 &&
        !selected.single.locked &&
        !active.groups.any((g) => g.id == selected.single.groupId && g.locked);
    final box = Rect.fromPoints(start, current);
    final construction =
        drag == _Drag.insert &&
        (state.activeTool == CanvasTool.line ||
            state.activeTool == CanvasTool.rect);
    return Stack(
      fit: StackFit.expand,
      children: [
        MkContextMenuRegion(
          onBeforeOpen: (local) {
            cancel();
            menuTarget = hit(
              widget.controller.screenToCanvas(local),
              includeLocked: true,
            );
            final id = menuTarget?.id;
            if (id != null && !actions.state.selectedIds.contains(id)) {
              actions.ui.setSelectedIds([id]);
            }
          },
          itemsBuilder: (_, local) => editorStageMenu(
            context: context,
            actions: actions,
            controller: widget.controller,
            point: rm(widget.controller.screenToCanvas(local)),
            hitGraphic: menuTarget != null,
          ),
          child: Focus(
            canRequestFocus: false,
            onKeyEvent: _onStageKey,
            child: ProtocolCanvasViewport(
              controller: widget.controller,
              frame: active,
              editable: true,
              transientOverrides: preview,
              onEditDown: down,
              onEditMove: move,
              onEditUp: up,
              onEditCancel: cancel,
              paintOverlay: (canvas, scale) => paintEditorOverlay(
                canvas,
                scale,
                selected: selected,
                showHandles: showHandles,
                marquee: drag == _Drag.marquee ? box : null,
                construction: construction ? box : null,
              ),
            ),
          ),
        ),
        const Positioned(
          top: 10,
          left: 8,
          right: 8,
          child: Center(child: AlignToolbar()),
        ),
      ],
    );
  }
}
