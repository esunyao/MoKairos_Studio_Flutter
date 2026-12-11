import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos/core/canvas/protocol_canvas_viewport.dart';
import 'package:mokairos/core/state/document_provider.dart';
import 'package:mokairos/core/state/editor_ui_provider.dart';
import 'package:mokairos/features/editor/editor_canvas_stage.dart';
import 'package:mokairos/features/editor/editor_shortcuts.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

class _Stage {
  _Stage(this.tester);
  final WidgetTester tester;
  final viewport = ProtocolCanvasViewportController();
  final container = ProviderContainer();
  DocumentNotifier get doc => container.read(documentProvider.notifier);
  DocumentState get history => container.read(documentProvider);
  EditorUiState get state => container.read(editorUiProvider);
  EditorUiNotifier get ui => container.read(editorUiProvider.notifier);
  List<MkuiGraphic> get graphics => history.activeFrame!.graphics;

  Future<void> mount() async {
    ui.toggleBackground();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: container,
        child: MaterialApp(
          theme: MkTheme.dark(),
          home: LiquidGlassScope(
            settings: const MkGlassSettings(mode: MkGlassMode.off),
            child: Scaffold(
              body: MkToastHost(
                child: EditorShortcuts(
                  controller: viewport,
                  child: Column(
                    children: [
                      const TextField(),
                      Expanded(child: EditorCanvasStage(controller: viewport)),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    addTearDown(container.dispose);
  }

  Offset at(num x, num y) =>
      tester.getTopLeft(find.byType(ProtocolCanvasViewport)) +
      Offset(
        state.offsetX + x * state.scale,
        state.offsetY + rmYToCanvasY(y) * state.scale,
      );
  Future<void> key(
    LogicalKeyboardKey key, {
    LogicalKeyboardKey? modifier,
  }) async {
    if (modifier != null) await tester.sendKeyDownEvent(modifier);
    await tester.sendKeyEvent(key);
    if (modifier != null) await tester.sendKeyUpEvent(modifier);
    await tester.pump();
  }

  Future<void> rightClick(Offset p) async {
    final g = await tester.startGesture(
      p,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await g.up();
    await tester.pumpAndSettle();
  }
}

void main() {
  testWidgets('选择工具拖动时 Escape 清除预览，继续移动和松手均不写历史', (tester) async {
    final s = _Stage(tester);
    final rect = s.doc.addGraphic(GraphicKind.rect, rmX: 400, rmY: 450);
    await s.mount();
    final past = s.history.past.length;
    final drag = await tester.startGesture(s.at(470, 500));
    await drag.moveTo(s.at(500, 530));
    await tester.pump();
    ProtocolCanvasViewport view() =>
        tester.widget(find.byType(ProtocolCanvasViewport));
    expect(view().transientOverrides, contains(rect.id));
    await s.key(LogicalKeyboardKey.escape);
    expect(view().transientOverrides, isEmpty);
    expect(s.state.selectedIds, isEmpty);
    await drag.moveTo(s.at(550, 560));
    await drag.up();
    await tester.pump();
    expect(s.graphics.single, rect);
    expect(s.history.past.length, past);
    await tester.tapAt(s.at(470, 500));
    await tester.pump();
    expect(s.state.selectedIds, {rect.id});
  });

  testWidgets('空选区框选时 Escape 后松手保持空选区，下一次框选仍可生效', (tester) async {
    final s = _Stage(tester);
    final rect = s.doc.addGraphic(GraphicKind.rect, rmX: 400, rmY: 450);
    await s.mount();
    final past = s.history.past.length;
    for (final cancel in [true, false]) {
      final box = await tester.startGesture(s.at(300, 650));
      await box.moveTo(s.at(600, 420));
      await tester.pump();
      if (cancel) await s.key(LogicalKeyboardKey.escape);
      await box.moveTo(s.at(650, 400));
      await box.up();
      await tester.pump();
      expect(s.state.selectedIds, cancel ? isEmpty : {rect.id});
      expect(s.history.past.length, past);
    }
  });

  testWidgets('全选与方向键同时尊重组锁和图元锁，纯锁定选区不写历史', (tester) async {
    final s = _Stage(tester);
    final group = s.doc.addGroup('Locked');
    final free = s.doc.addGraphic(GraphicKind.rect, rmX: 400, rmY: 450);
    final member = s.doc.addGraphic(GraphicKind.rect, groupId: group);
    final locked = s.doc.addGraphic(GraphicKind.rect);
    s.doc.toggleGroupProp(group, GroupProperty.locked);
    s.doc.updateGraphic(locked.id, (g) => g.copyWith(locked: true));
    await s.mount();
    await tester.tapAt(s.at(300, 650));
    for (final modifier in [
      LogicalKeyboardKey.controlLeft,
      LogicalKeyboardKey.metaLeft,
    ]) {
      s.ui.clearSelection();
      await s.key(LogicalKeyboardKey.keyA, modifier: modifier);
      expect(s.state.selectedIds, {free.id});
    }
    final original = s.graphics;
    final past = s.history.past.length;
    s.ui.setSelectedIds([member.id, locked.id]);
    await s.key(LogicalKeyboardKey.arrowRight);
    expect(s.graphics, original);
    expect(s.history.past.length, past);
    s.ui.setSelectedIds([free.id, member.id, locked.id]);
    await s.key(
      LogicalKeyboardKey.arrowUp,
      modifier: LogicalKeyboardKey.shiftLeft,
    );
    expect(s.graphics, [translateGraphicRm(free, 0, 10), ...original.skip(1)]);
    expect(s.history.past.length, past + 1);
    s.doc.toggleGroupProp(group, GroupProperty.locked);
    await s.key(
      LogicalKeyboardKey.keyA,
      modifier: LogicalKeyboardKey.controlLeft,
    );
    expect(s.state.selectedIds, {free.id, member.id});
  });

  testWidgets('点选、Shift 多选、框选过滤与整体移动单步撤销', (tester) async {
    final s = _Stage(tester);
    final a = s.doc.addGraphic(GraphicKind.rect, rmX: 400, rmY: 450);
    final b = s.doc.addGraphic(GraphicKind.rect, rmX: 800, rmY: 450);
    final locked = s.doc.addGraphic(GraphicKind.rect, rmX: 550, rmY: 500);
    final hidden = s.doc.addGraphic(GraphicKind.rect, rmX: 600, rmY: 520);
    s.doc.updateGraphic(locked.id, (g) => g.copyWith(locked: true));
    s.doc.updateGraphic(hidden.id, (g) => g.copyWith(visible: false));
    await s.mount();
    await tester.tapAt(s.at(470, 500));
    await tester.pump();
    expect(s.state.selectedIds, {a.id});
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.tapAt(s.at(870, 500));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    await tester.pump();
    expect(s.state.selectedIds, {a.id, b.id});
    final past = s.history.past.length;
    final gesture = await tester.startGesture(s.at(470, 500));
    await gesture.moveTo(s.at(480, 510));
    await gesture.moveTo(s.at(510, 530));
    await tester.pump();
    expect(s.history.past.length, past);
    final view = tester.widget<ProtocolCanvasViewport>(
      find.byType(ProtocolCanvasViewport),
    );
    expect((view.transientOverrides[a.id]! as RectGraphic).startY, 480);
    await gesture.up();
    await tester.pump();
    expect(s.history.past.length, past + 1);
    expect((s.graphics[1] as RectGraphic).startX, 840);
    s.doc.undo();
    await tester.pump();
    final box = await tester.startGesture(s.at(300, 650));
    await box.moveTo(s.at(1000, 400));
    await box.up();
    await tester.pump();
    expect(s.state.selectedIds, {a.id, b.id});
    expect(find.text('已选 2'), findsOneWidget);
    final center = find.byWidgetPredicate(
      (w) => w is MkIconButton && w.tooltip == '对齐到画布中心',
    );
    await tester.tap(center);
    await tester.pump();
    final first = s.graphics.first as RectGraphic,
        second = s.graphics[1] as RectGraphic;
    expect((first.startX + second.endX) / 2, 960);
    expect((first.startY + first.endY) / 2, 540);
  });

  testWidgets('六向对齐和两向分布使用当前选区，分布至少需要三个图元', (tester) async {
    final s = _Stage(tester);
    final a = s.doc.addGraphic(GraphicKind.rect, rmX: 400, rmY: 420);
    final b = s.doc.addGraphic(GraphicKind.rect, rmX: 780, rmY: 650);
    final c = s.doc.addGraphic(GraphicKind.rect, rmX: 920, rmY: 510);
    await s.mount();
    s.ui.setSelectedIds([a.id, b.id]);
    await tester.pump();
    Finder button(String label) =>
        find.byWidgetPredicate((w) => w is MkIconButton && w.tooltip == label);
    expect(tester.widget<MkIconButton>(button('水平等距分布')).onPressed, isNull);
    s.ui.setSelectedIds([a.id, b.id, c.id]);
    await tester.pump();
    for (final (label, operation) in [
      ('左对齐', AlignOperation.left),
      ('水平居中对齐', AlignOperation.centerX),
      ('右对齐', AlignOperation.right),
      ('顶对齐', AlignOperation.top),
      ('垂直居中对齐', AlignOperation.centerY),
      ('底对齐', AlignOperation.bottom),
      ('水平等距分布', AlignOperation.distributeHorizontal),
      ('垂直等距分布', AlignOperation.distributeVertical),
    ]) {
      final expected = alignGraphicsRm(s.graphics, operation);
      final past = s.history.past.length;
      await tester.tap(button(label));
      await tester.pump();
      expect(
        s.graphics.map(getGraphicRmBoundingBox),
        expected.map(getGraphicRmBoundingBox),
        reason: label,
      );
      expect(s.history.past.length, past + 1);
      s.doc.undo();
      await tester.pump();
    }
  });

  testWidgets('拖动创建矩形、八向缩放、直线端点与圆弧角度柄', (tester) async {
    final s = _Stage(tester);
    await s.mount();
    s.ui.setActiveTool(CanvasTool.rect);
    final create = await tester.startGesture(s.at(500, 450));
    await create.moveTo(s.at(800, 650));
    await create.up();
    await tester.pump();
    final original = s.graphics.single as RectGraphic;
    expect(
      (original.startX, original.startY, original.endX, original.endY),
      (500, 450, 800, 650),
    );
    expect(s.state.activeTool, CanvasTool.select);
    for (final handle in GraphicResizeHandle.values) {
      final x = 650 + handle.horizontal * 150;
      final y = 550 + handle.vertical * 100;
      final newX = x + handle.horizontal * 35;
      final newY = y + handle.vertical * 35;
      final past = s.history.past.length;
      final drag = await tester.startGesture(s.at(x, y));
      await drag.moveTo(s.at(newX, newY));
      await tester.pump();
      expect(s.history.past.length, past);
      await drag.up();
      await tester.pump();
      expect(s.history.past.length, past + 1);
      expect(
        getGraphicRmBoundingBox(s.graphics.single),
        getGraphicRmBoundingBox(resizeGraphicRm(original, handle, newX, newY)),
      );
      s.doc.undo();
      await tester.pump();
    }
    final line = s.doc.addGraphic(GraphicKind.line, rmX: 700, rmY: 400);
    s.ui.setSelectedIds([line.id]);
    await tester.pump();
    final endpoint = await tester.startGesture(s.at(840, 400));
    await endpoint.moveTo(s.at(900, 450));
    await endpoint.up();
    expect((s.graphics.last as LineGraphic).endY, 450);
    final arc =
        s.doc.addGraphic(GraphicKind.arc, rmX: 1000, rmY: 550) as ArcGraphic;
    s.ui.setSelectedIds([arc.id]);
    await tester.pump();
    for (final start in [true, false]) {
      final offset = rmAngleToCanvasOffset(
        start ? arc.startAngle : arc.endAngle,
        arc.rx,
        arc.ry,
      );
      final drag = await tester.startGesture(
        s.at(arc.centerX + offset.dx, arc.centerY - offset.dy),
      );
      await drag.moveTo(
        start
            ? s.at(arc.centerX, arc.centerY + arc.ry)
            : s.at(arc.centerX + arc.rx, arc.centerY),
      );
      await drag.up();
      await tester.pump();
      final result = s.graphics.last as ArcGraphic;
      expect(start ? result.startAngle : result.endAngle, start ? 0 : 90);
    }
  });

  testWidgets('图元右键指定目标、锁定与解锁，空白二级菜单按 RM 坐标插入', (tester) async {
    final s = _Stage(tester);
    final rect = s.doc.addGraphic(GraphicKind.rect, rmX: 550, rmY: 450);
    await s.mount();
    await s.rightClick(s.at(620, 500));
    expect(s.state.selectedIds, {rect.id});
    expect(find.text('再制图元'), findsOneWidget);
    await tester.tap(find.text('锁定图元'));
    await tester.pumpAndSettle();
    expect(s.graphics.single.locked, isTrue);
    await s.rightClick(s.at(620, 500));
    await tester.tap(find.text('解锁图元'));
    await tester.pumpAndSettle();
    expect(s.graphics.single.locked, isFalse);
    await s.rightClick(s.at(1100, 450));
    final submenu = find.text('在此处插入图元 (1100, 450)');
    await tester.tap(submenu);
    await tester.pumpAndSettle();
    for (final kind in GraphicKind.values) {
      expect(find.text(kind.meta.label), findsOneWidget);
    }
    await tester.ensureVisible(find.text('字符'));
    await tester.tap(find.text('字符'));
    await tester.pumpAndSettle();
    final text = s.graphics.last as TextGraphic;
    expect((text.x, text.y), (1100, 450));
    expect(s.state.selectedIds, {text.id});
  });

  testWidgets('工具、视口、剪贴板快照、RM 微调和文本焦点', (tester) async {
    final s = _Stage(tester);
    await s.mount();
    await tester.tapAt(s.at(600, 500));
    for (final (index, key) in [
      LogicalKeyboardKey.digit1,
      LogicalKeyboardKey.digit2,
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.digit4,
      LogicalKeyboardKey.digit5,
      LogicalKeyboardKey.digit6,
      LogicalKeyboardKey.digit7,
      LogicalKeyboardKey.digit8,
    ].indexed) {
      await s.key(key);
      expect(s.state.activeTool.kind, GraphicKind.values[index]);
    }
    await s.key(LogicalKeyboardKey.keyH);
    expect(s.state.activeTool, CanvasTool.pan);
    await s.key(LogicalKeyboardKey.keyV);
    expect(s.state.activeTool, CanvasTool.select);
    await s.key(LogicalKeyboardKey.keyG);
    expect(s.state.showGrid, isFalse);
    await s.key(LogicalKeyboardKey.keyB);
    expect(s.state.showBackground, isTrue);
    const ctrl = LogicalKeyboardKey.controlLeft;
    final fit = s.state.scale;
    await s.key(LogicalKeyboardKey.digit1, modifier: ctrl);
    expect(s.state.scale, 1);
    await s.key(LogicalKeyboardKey.digit0, modifier: ctrl);
    expect(s.state.scale, fit);
    final a = s.doc.addGraphic(GraphicKind.rect, rmX: 700, rmY: 500);
    final locked = s.doc.addGraphic(GraphicKind.line);
    s.doc.updateGraphic(locked.id, (g) => g.copyWith(locked: true));
    await s.key(LogicalKeyboardKey.keyA, modifier: ctrl);
    expect(s.state.selectedIds, {a.id});
    await s.key(LogicalKeyboardKey.arrowUp);
    await s.key(
      LogicalKeyboardKey.arrowDown,
      modifier: LogicalKeyboardKey.shiftLeft,
    );
    expect((s.graphics.first as RectGraphic).startY, 491);
    await s.key(LogicalKeyboardKey.keyC, modifier: ctrl);
    expect(s.state.clipboard.single.id, a.id);
    await s.key(LogicalKeyboardKey.delete);
    await s.key(LogicalKeyboardKey.keyV, modifier: ctrl);
    expect((s.graphics.last as RectGraphic).startY, 467);
    await s.key(LogicalKeyboardKey.keyD, modifier: LogicalKeyboardKey.metaLeft);
    expect(s.graphics.length, 3);
    final before = s.history.past.length;
    await tester.tap(find.byType(TextField));
    await tester.pump();
    for (final key in [
      LogicalKeyboardKey.digit3,
      LogicalKeyboardKey.backspace,
      LogicalKeyboardKey.delete,
      LogicalKeyboardKey.arrowRight,
    ]) {
      await s.key(key);
    }
    expect(s.history.past.length, before);
    expect(s.state.activeTool, CanvasTool.select);
    await tester.tapAt(s.at(620, 400));
    await s.key(LogicalKeyboardKey.escape);
    expect(s.state.selectedIds, isEmpty);
    await tester.pump(const Duration(seconds: 5));
  });
}
