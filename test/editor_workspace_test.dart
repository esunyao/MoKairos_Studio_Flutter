import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos/core/files/file_gateway.dart';
import 'package:mokairos/core/state/document_provider.dart';
import 'package:mokairos/core/state/editor_ui_provider.dart';
import 'package:mokairos/features/editor/editor_workspace.dart';
import 'package:mokairos/features/editor/left_sidebar.dart';
import 'package:mokairos/features/editor/right_inspector.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

class _Images extends Fake implements MkFileGateway {
  Uint8List? result;
  @override
  Future<Uint8List?> pickImageBytes() async => result;
}

class _Editor {
  _Editor(this.tester);
  final WidgetTester tester;
  final images = _Images();
  late final state = ProviderContainer(
    overrides: [fileGatewayProvider.overrideWithValue(images)],
  );
  EditorUiState get ui => state.read(editorUiProvider);
  MkuiFrame get frame => state.read(documentProvider).activeFrame!;
  DocumentNotifier get doc => state.read(documentProvider.notifier);
  int get steps => state.read(documentProvider).past.length;

  Future<void> mount() async {
    tester.view.physicalSize = const Size(1024, 720);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(state.dispose);
    state.read(editorUiProvider.notifier).toggleBackground();
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: state,
        child: MaterialApp(
          theme: MkTheme.dark(),
          home: LiquidGlassScope(
            settings: const MkGlassSettings(mode: MkGlassMode.off),
            child: const Scaffold(body: MkToastHost(child: EditorWorkspace())),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
  }

  Future<void> tap(Finder f) async {
    expect(f, findsOneWidget);
    await tester.ensureVisible(f);
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Future<void> insert(GraphicKind kind) async {
    final f = find.byKey(ValueKey('tool-${kind.jsonValue}'));
    await tester.tap(f);
    await tester.pump(const Duration(milliseconds: 70));
    await tester.tap(f);
    await tester.pumpAndSettle();
  }

  Finder sidebar(Finder target) =>
      find.descendant(of: find.byType(LeftSidebar), matching: target);
  Finder inspector(Finder target) =>
      find.descendant(of: find.byType(RightInspector), matching: target);
  Finder popup(String label) =>
      find.descendant(of: find.byType(MkPopupMenu), matching: find.text(label));
  Finder graphicRow(MkuiGraphic graphic) =>
      sidebar(find.byKey(ValueKey(graphic.id)));
  Finder frameAction(String frameName, String action) => find.descendant(
    of: sidebar(find.widgetWithText(Row, frameName)),
    matching: find.byWidgetPredicate(
      (widget) => widget is IconButton && widget.tooltip == action,
    ),
  );
  Finder field(String key) => inspector(find.byKey(ValueKey(key)));
  Future<void> enter(String key, String v) async {
    await tester.ensureVisible(field(key));
    await tester.enterText(field(key), v);
    await tester.pumpAndSettle();
  }

  Future<void> menu(Finder f, String label) async {
    expect(f, findsOneWidget);
    await tester.ensureVisible(f);
    final gesture = await tester.startGesture(
      tester.getCenter(f),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await gesture.up();
    await tester.pumpAndSettle();
    await tap(popup(label));
  }
}

void main() {
  testWidgets('连续更新 RM 光标不会重建图层条、图元行或检查器', (tester) async {
    final e = _Editor(tester);
    await e.mount();
    final g = e.doc.addGraphic(GraphicKind.line);
    final ui = e.state.read(editorUiProvider.notifier);
    ui.setSelectedIds([g.id]);
    await tester.pump();
    final chip = e.sidebar(find.byType(MkLayerChipBar));
    final picker = e.inspector(find.byType(MkProtocolColorPicker));
    final row = find.descendant(
      of: e.graphicRow(g),
      matching: find.byType(MkContextMenuRegion),
    );
    final before = [
      for (final f in [chip, row, picker]) tester.widget(f),
    ];
    for (int i = 0; i < 10; i++) {
      ui.setCursorRm((x: i, y: i));
      await tester.pump();
    }
    for (final (i, f) in [chip, row, picker].indexed) {
      expect(tester.widget(f), same(before[i]));
    }
  });

  testWidgets('八类工具真实单击切换、双击一次插入，可撤销与重做', (tester) async {
    final e = _Editor(tester);
    await e.mount();
    for (final kind in GraphicKind.values) {
      final before = e.steps;
      final count = e.frame.graphics.length;
      final tool = find.byKey(ValueKey('tool-${kind.jsonValue}'));
      expect(tester.widget<InkWell>(tool).onDoubleTap, isNotNull);
      await tester.tap(tool);
      await tester.pump(const Duration(milliseconds: 350));
      await tester.pump();
      expect(e.ui.activeTool.kind, kind);
      await e.insert(kind);
      final g = e.frame.graphics.last;
      expect(e.steps, before + 1);
      expect(e.frame.graphics.length, count + 1);
      expect(g.kind, kind);
      expect(e.ui.selectedIds, {g.id});
      expect(e.ui.activeTool, CanvasTool.select);
      if (g is LineGraphic) expect((g.startX, g.startY), (960, 400));
      e.doc.undo();
      await tester.pump();
      expect(e.frame.graphics.length, count);
      e.doc.redo();
      await tester.pump();
      expect(e.frame.graphics.last.id, g.id);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('图层树分组与图元右键、Shift 多选、批量颜色及删除', (tester) async {
    final e = _Editor(tester);
    await e.mount();
    final a = e.doc.addGraphic(GraphicKind.line);
    final b = e.doc.addGraphic(GraphicKind.rect);
    e.doc.updateGraphic(b.id, (g) => g.copyWith(color: 1));
    await tester.pump();
    await tester.enterText(
      e.sidebar(find.widgetWithText(TextField, '新建分组')),
      'Sensors',
    );
    await e.tap(e.sidebar(find.byTooltip('新建分组')));
    expect(e.frame.groups.last.name, 'Sensors');
    await e.menu(e.sidebar(find.text('Sensors')), '隐藏整组');
    expect(e.frame.groups.last.visible, isFalse);
    await e.menu(e.sidebar(find.text('Sensors')), '折叠分组');
    expect(e.frame.groups.last.collapsed, isTrue);
    await e.menu(e.sidebar(find.text('Sensors')), '删除分组');
    expect(e.frame.groups.length, 1);
    await e.menu(e.graphicRow(a), '复制图元');
    expect(e.ui.clipboard.single.id, a.id);
    await e.menu(e.graphicRow(a), '再制图元');
    expect(e.frame.graphics.length, 3);
    final copy = e.frame.graphics.last;
    await e.menu(e.graphicRow(copy), '隐藏图元');
    expect(e.frame.graphics.last.visible, isFalse);
    await e.menu(e.graphicRow(copy), '锁定图元');
    expect(e.frame.graphics.last.locked, isTrue);
    await e.menu(e.graphicRow(copy), '删除图元');
    expect(e.frame.graphics.length, 2);
    await e.tap(e.graphicRow(a));
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await e.tap(e.graphicRow(b));
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(e.ui.selectedIds, {a.id, b.id});
    expect(find.text('批量编辑（2 个图元）'), findsOneWidget);
    final picker = e.inspector(find.byType(MkProtocolColorPicker));
    expect(tester.widget<MkProtocolColorPicker>(picker).isMixed, isTrue);
    final before = e.steps;
    await e.tap(find.descendant(of: picker, matching: find.text('8')));
    expect(e.frame.graphics.map((g) => g.color), [8, 8]);
    expect(e.steps, before + 1);
    final group = e.doc.addGroup('Displays');
    await tester.pump();
    await e.tap(e.inspector(find.byType(MkSelect<int>)));
    await e.tap(e.popup('图层 L9'));
    expect(e.frame.graphics.map((g) => g.layer), [9, 9]);
    await e.tap(e.inspector(find.byType(MkSelect<String>)));
    await e.tap(e.popup('Displays'));
    expect(e.frame.graphics.map((g) => g.groupId), [group, group]);
    final width = find.descendant(
      of: e.inspector(find.byType(MkNumberStepper)),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(width);
    await tester.enterText(width, '6');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(e.frame.graphics.map((g) => g.lineWidth), [6, 6]);
    await e.tap(e.inspector(find.byType(MkSwitch)));
    expect(e.frame.graphics.every((g) => g.dynamic), isTrue);
    await e.tap(e.inspector(find.byTooltip('删除选中图元')));
    expect(e.frame.graphics, isEmpty);
  });

  testWidgets('画面切换、复制、最后画面保护、改名与导出入口', (tester) async {
    final e = _Editor(tester);
    await e.mount();
    final original = e.frame;
    await e.tap(e.sidebar(find.text('画面')));
    await tester.enterText(
      e.sidebar(find.widgetWithText(TextField, '新建画面')),
      'Telemetry',
    );
    await e.tap(e.sidebar(find.byTooltip('新建画面')));
    expect(e.frame.name, 'Telemetry');
    await e.tap(e.frameAction('Telemetry', '复制画面'));
    expect(e.frame.name, 'Telemetry_copy');
    await e.tap(e.sidebar(find.widgetWithText(InkWell, original.name)));
    expect(e.frame.id, original.id);
    await e.tap(e.frameAction('Telemetry_copy', '删除画面'));
    await e.tap(e.frameAction('Telemetry', '删除画面'));
    expect(
      tester.widget<IconButton>(e.frameAction(original.name, '删除画面')).onPressed,
      isNull,
    );
    await e.tap(e.sidebar(find.byTooltip('修改工程名称')));
    await tester.enterText(
      find.descendant(
        of: find.byType(MkDialogFrame),
        matching: find.widgetWithText(TextFormField, '工程名'),
      ),
      '我的工程',
    );
    await e.tap(
      find.descendant(
        of: find.byType(MkDialogFrame),
        matching: find.widgetWithText(MkButton, '确定'),
      ),
    );
    expect(e.state.read(documentProvider).doc.name, '我的工程');
    expect(e.sidebar(find.text('导出 .rmui')), findsOneWidget);
    expect(e.sidebar(find.text('导出 JSON')), findsOneWidget);
  });

  testWidgets('参考底图显隐、透明度、选择/取消/恢复及常驻图层过滤', (tester) async {
    final e = _Editor(tester);
    await e.mount();
    await e.tap(e.sidebar(find.text('底图')));
    final sidebar = find.byType(LeftSidebar);
    final slider = find.descendant(
      of: sidebar,
      matching: find.byType(MkSlider),
    );
    await e.tap(slider);
    expect(e.ui.backgroundOpacity, closeTo(.55, .001));
    final toggle = find.descendant(
      of: sidebar,
      matching: find.byType(MkSwitch),
    );
    await e.tap(toggle);
    expect(e.ui.showBackground, isTrue);
    e.images.result = (await rootBundle.load(
      'assets/images/rm-client-background.png',
    )).buffer.asUint8List();
    await e.tap(e.sidebar(find.text('选择本地参考图')));
    expect(e.ui.customBackgroundBytes, isNotNull);
    e.images.result = null;
    await e.tap(e.sidebar(find.text('选择本地参考图')));
    expect(e.ui.customBackgroundBytes, isNotNull);
    await e.tap(e.sidebar(find.text('恢复官方图')));
    expect(e.ui.customBackgroundBytes, isNull);
    final chip = find.descendant(
      of: find.byType(MkLayerChipBar),
      matching: find.text('L3'),
    );
    await tester.tap(chip);
    await tester.pump(const Duration(milliseconds: 350));
    await tester.pump();
    expect(e.ui.visibleLayers.contains(3), isFalse);
  });

  testWidgets('预检定位，单选几何与变量，短名冲突与 UTF-8 草稿保护', (tester) async {
    final e = _Editor(tester);
    await e.mount();
    final a = e.doc.addGraphic(GraphicKind.line);
    final b = e.doc.addGraphic(GraphicKind.text);
    e.doc.updateGraphic(b.id, (g) => g.copyWith(varKey: '?'));
    await tester.pump();
    expect(find.text('串口分包预算 · 0x0301'), findsOneWidget);
    final issue =
        preflightFrame(
          e.frame,
          e.state.read(documentProvider).doc.robotRole,
        ).singleWhere(
          (issue) => issue.graphicId == b.id && issue.code == 'INVALID_VAR_KEY',
        );
    final issueCard = e.inspector(
      find.widgetWithText(MkSurfaceCard, issue.message),
    );
    await e.tap(
      find.descendant(
        of: issueCard,
        matching: find.widgetWithText(TextButton, '定位图元'),
      ),
    );
    expect(e.ui.selectedIds, {b.id});
    await e.enter('协议短名（≤3 B）', '汉');
    expect(find.text('请输入 1–3 个可见 ASCII 字符'), findsOneWidget);
    await e.enter('协议短名（≤3 B）', a.figureName);
    expect(find.text('此短名已在当前画面使用'), findsOneWidget);
    expect(e.frame.graphics.last.figureName, b.figureName);
    await e.enter('协议短名（≤3 B）', 'T9');
    expect(e.frame.graphics.last.figureName, 'T9');
    await e.enter('固件变量键（varKey）', 'hud.temp');
    expect(e.frame.graphics.last.varKey, 'hud.temp');
    final number = find.descendant(
      of: e.field('X'),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(number);
    await tester.enterText(number, '1234');
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect((e.frame.graphics.last as TextGraphic).x, 1234);
    final valid = '汉' * 10;
    await e.enter('字符内容', valid);
    expect(find.text('UTF-8: 30 / 30 B'), findsOneWidget);
    final before = e.steps;
    await e.enter('字符内容', '${valid}a');
    expect(find.text('UTF-8: 31 / 30 B'), findsOneWidget);
    expect(e.steps, before);
    expect((e.frame.graphics.last as TextGraphic).text, valid);
    final picker = find.descendant(
      of: find.byType(RightInspector),
      matching: find.byType(MkProtocolColorPicker),
    );
    await e.tap(find.descendant(of: picker, matching: find.text('7')));
    expect(e.frame.graphics.last.color, 7);
    expect(tester.takeException(), isNull);
  });
}
