import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/src/menu/mk_context_menu.dart';
import 'package:mokairos_ui/src/theme/mk_theme.dart';
import 'package:mokairos_ui/src/wrappers/mk_code_editor.dart';
import 'package:mokairos_ui/src/wrappers/mk_node_flow_canvas.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/languages/c.dart';
import 'package:re_highlight/languages/cpp.dart';
import 'package:re_highlight/languages/ini.dart';
import 'package:vyuh_node_flow/vyuh_node_flow.dart' as flow;

Widget _host(Widget child, {bool dark = true}) => MaterialApp(
  theme: dark ? MkTheme.dark() : MkTheme.light(),
  themeAnimationDuration: Duration.zero,
  home: Scaffold(body: SizedBox(width: 520, height: 320, child: child)),
);

void main() {
  testWidgets('首次挂载保持页面焦点，可立即卸载', (tester) async {
    final controller = MkCodeEditorController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _host(MkCodeEditor(controller: controller, language: MkCodeLanguage.cpp)),
    );
    await tester.pump();
    final editor = tester.widget<CodeEditor>(find.byType(CodeEditor));
    expect(editor.autofocus, isFalse);
    expect(editor.focusNode!.hasFocus, isFalse);
    expect(tester.testTextInput.hasAnyClients, isFalse);
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  test('控制器初始文本、重复赋值、订阅和移除', () {
    final controller = MkCodeEditorController();
    addTearDown(controller.dispose);
    expect(controller.text, '');
    final updates = <String>[];
    void record() => updates.add(controller.text);
    controller.addListener(record);
    controller.text = 'a\nb';
    controller.text = 'a\nb';
    controller.removeListener(record);
    controller.text = 'c';
    expect(updates, ['a\nb']);
    expect(controller.text, 'c');
  });

  testWidgets('键盘删除更新文本，切换只读后禁止编辑', (tester) async {
    final controller = MkCodeEditorController(text: 'abc');
    addTearDown(controller.dispose);
    final edits = <String>[];
    Widget editor(bool readOnly) => _host(
      MkCodeEditor(
        controller: controller,
        language: MkCodeLanguage.plain,
        readOnly: readOnly,
        onChanged: edits.add,
      ),
    );
    await tester.pumpWidget(editor(false));
    await tester.pumpAndSettle();
    final native = find.byType(CodeEditor);
    final guard = tester.widget<MkWebContextMenuGuard>(
      find.ancestor(of: native, matching: find.byType(MkWebContextMenuGuard)),
    );
    expect(guard.enabled, isFalse);
    await tester.tapAt(tester.getTopLeft(native) + const Offset(80, 14));
    await tester.pump(Duration.zero);
    await tester.sendKeyEvent(LogicalKeyboardKey.end);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    // re_editor 在键盘编辑后延迟 50 ms 更新补全状态。
    await tester.pump(const Duration(milliseconds: 50));
    expect(controller.text, 'ab');
    expect(edits, ['ab']);
    await tester.pumpWidget(editor(true));
    await tester.tapAt(tester.getTopLeft(native) + const Offset(80, 14));
    await tester.pump(Duration.zero);
    await tester.sendKeyEvent(LogicalKeyboardKey.backspace);
    await tester.pump();
    expect(controller.text, 'ab');
    expect(edits, ['ab']);
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('外部控制器替换和暗浅主题、四种语言实时切换', (tester) async {
    final first = MkCodeEditorController(text: 'first');
    final second = MkCodeEditorController(text: 'second');
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    for (final language in MkCodeLanguage.values) {
      final dark = language == MkCodeLanguage.c;
      await tester.pumpWidget(
        _host(
          MkCodeEditor(controller: dark ? first : second, language: language),
          dark: dark,
        ),
      );
      await tester.pumpAndSettle();
      final native = tester.widget<CodeEditor>(find.byType(CodeEditor));
      expect(native.controller!.text, dark ? 'first' : 'second');
      expect(native.style!.fontFamily, 'JetBrainsMono');
      expect(
        native.style!.backgroundColor,
        dark ? MkColorTokens.dark.codeBg : MkColorTokens.light.codeBg,
      );
      final expected = {
        MkCodeLanguage.c: langC,
        MkCodeLanguage.cpp: langCpp,
        MkCodeLanguage.toml: langIni,
      }[language];
      if (expected == null) {
        expect(native.style!.codeTheme, isNull);
      } else {
        expect(
          native.style!.codeTheme!.languages[language.name]!.mode,
          same(expected),
        );
      }
    }
    first.text = 'detached';
    second.text = 'active';
    expect(
      tester.widget<CodeEditor>(find.byType(CodeEditor)).controller!.text,
      'active',
    );
    await tester.pumpWidget(const SizedBox());
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));

  testWidgets('节点按 ID 增删改，拖动位置保留，外部移动与换肤生效', (tester) async {
    Widget canvas(List<MkFlowNodeItem<String>> nodes, {bool dark = true}) =>
        _host(
          MkFlowCanvas<String>(
            nodes: nodes,
            nodeBuilder: (context, item) => Center(child: Text(item.data)),
          ),
          dark: dark,
        );
    const a = MkFlowNodeItem(id: 'a', data: '输入', position: Offset(16, 20));
    const b = MkFlowNodeItem(id: 'b', data: '输出', position: Offset(220, 20));
    await tester.pumpWidget(canvas([a, b]));
    await tester.pumpAndSettle();
    final graph = find.byType(flow.NodeFlowEditor<String, Object?>);
    final native = tester.widget<flow.NodeFlowEditor<String, Object?>>(graph);
    final node = native.controller.getNode('a')!;
    expect(native.theme, same(flow.NodeFlowTheme.dark));
    final mouse = await tester.startGesture(
      tester.getCenter(find.text('输入')),
      kind: PointerDeviceKind.mouse,
    );
    await mouse.moveBy(const Offset(12, 8));
    await tester.pump();
    await mouse.moveBy(const Offset(40, 36));
    await tester.pump();
    await mouse.up();
    await tester.pumpAndSettle();
    final dragged = node.position.value;
    expect(dragged, isNot(a.position));
    const updated = MkFlowNodeItem(
      id: 'a',
      data: '已更新',
      position: Offset(16, 20),
    );
    const c = MkFlowNodeItem(id: 'c', data: '新节点', position: Offset(220, 80));
    await tester.pumpWidget(canvas([updated, c], dark: false));
    await tester.pumpAndSettle();
    expect(
      tester.widget<flow.NodeFlowEditor<String, Object?>>(graph).theme,
      same(flow.NodeFlowTheme.light),
    );
    expect(native.controller.getNode('a'), same(node));
    expect(node.position.value, dragged);
    expect(find.text('已更新'), findsOneWidget);
    expect(find.text('新节点'), findsOneWidget);
    expect(find.text('输出'), findsNothing);
    const moved = MkFlowNodeItem(
      id: 'a',
      data: '已移动',
      position: Offset(80, 60),
      size: Size(160, 80),
    );
    await tester.pumpWidget(canvas([moved]));
    await tester.pumpAndSettle();
    expect(node.position.value, moved.position);
    expect(node.size.value, moved.size);
    await tester.pumpWidget(canvas([]));
    await tester.pumpAndSettle();
    expect(find.text('已移动'), findsNothing);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  }, variant: TargetPlatformVariant.only(TargetPlatform.windows));
}
