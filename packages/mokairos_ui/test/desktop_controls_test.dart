import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mokairos_ui/src/controls/mk_controls.dart';
import 'package:mokairos_ui/src/glass/liquid_glass.dart';
import 'package:mokairos_ui/src/menu/mk_popup.dart';
import 'package:mokairos_ui/src/theme/mk_theme.dart';

Widget _host(Widget child) => MaterialApp(
  theme: MkTheme.dark(),
  builder: (context, child) => LiquidGlassScope(
    settings: const MkGlassSettings(mode: MkGlassMode.off),
    child: child!,
  ),
  home: Scaffold(
    body: Center(child: SizedBox(width: 260, child: child)),
  ),
);

void main() {
  testWidgets('步进键、Shift 十倍步进、小数精度和双端钳位', (tester) async {
    var value = .2;
    final changes = <double>[];
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) {
            return MkNumberStepper(
              value: value,
              min: 0,
              max: .8,
              step: .1,
              label: 'X',
              unit: 'px',
              onChanged: (next) {
                changes.add(next);
                setState(() => value = next);
              },
            );
          },
        ),
      ),
    );
    final field = find.byType(TextField);
    await tester.tap(field);
    await tester.pump();
    final input = tester.widget<TextField>(field);
    expect(
      input.controller!.selection.textInside(input.controller!.text),
      '0.2',
    );
    expect(input.textAlign, TextAlign.right);
    expect(input.style!.fontFamily, 'JetBrainsMono');
    expect(
      input.style!.fontFeatures,
      contains(const FontFeature.tabularFigures()),
    );
    expect(find.text('px'), findsOneWidget);
    for (final key in [
      LogicalKeyboardKey.arrowUp,
      LogicalKeyboardKey.arrowDown,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    for (final key in [
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowDown,
      LogicalKeyboardKey.arrowUp,
    ]) {
      await tester.sendKeyEvent(key);
      await tester.pump();
    }
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(changes, [.3, .2, 0, .8]);
    expect(input.controller!.text, '0.8');
  });

  testWidgets('回车和失焦各提交一次，非法输入恢复，外部更新可见', (tester) async {
    final model = ValueNotifier<double>(2);
    addTearDown(model.dispose);
    final changes = <double>[];
    await tester.pumpWidget(
      _host(
        ValueListenableBuilder<double>(
          valueListenable: model,
          builder: (context, value, _) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MkNumberStepper(
                value: value,
                min: -5,
                max: 8,
                onChanged: (next) {
                  changes.add(next);
                  model.value = next;
                },
              ),
              const TextField(),
            ],
          ),
        ),
      ),
    );
    final field = find.byType(TextField).first;
    await tester.enterText(field, '12');
    expect(changes, isEmpty);
    await tester.testTextInput.receiveAction(TextInputAction.done);
    await tester.pump();
    expect(changes, [8]);
    await tester.enterText(field, '-2.5');
    await tester.tap(find.byType(TextField).last);
    await tester.pump();
    expect(changes, [8, -2]);
    for (final invalid in ['x', 'NaN', 'Infinity', '']) {
      await tester.enterText(field, invalid);
      await tester.testTextInput.receiveAction(TextInputAction.done);
      await tester.pump();
      expect(tester.widget<TextField>(field).controller!.text, '-2');
    }
    expect(changes, [8, -2]);
    model.value = 4;
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, '4');
  });

  testWidgets('选择器从真实弹簧菜单切换业务值', (tester) async {
    var value = 1;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => MkSelect<int>(
            value: value,
            options: const {1: '单层', 2: '全部'},
            onChanged: (next) => setState(() => value = next),
          ),
        ),
      ),
    );
    await tester.tap(find.byType(MkPopupButton));
    await tester.pumpAndSettle();
    expect(find.text('全部'), findsOneWidget);
    await tester.tap(find.text('全部'));
    await tester.pumpAndSettle();
    expect(value, 2);
    expect(
      find.descendant(
        of: find.byType(MkPopupButton),
        matching: find.text('全部'),
      ),
      findsOneWidget,
    );
    expect(find.text('单层'), findsNothing);
  });

  testWidgets('分段控件切换业务值，禁用选择器不可打开', (tester) async {
    var selected = 1;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MkSegmentedControl<int>(
                value: selected,
                options: const {1: '标准', 2: '极致'},
                onChanged: (next) => setState(() => selected = next),
              ),
              const MkSelect<int>(
                value: 1,
                options: {1: '当前', 2: '隐藏'},
                onChanged: null,
              ),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.text('极致'));
    await tester.pumpAndSettle();
    expect(selected, 2);
    expect(
      tester
          .widget<SegmentedButton<int>>(find.byType(SegmentedButton<int>))
          .selected,
      {2},
    );
    await tester.tap(find.text('当前'));
    await tester.pumpAndSettle();
    expect(find.text('隐藏'), findsNothing);
  });

  testWidgets('按钮可激活，加载锁定操作，玻璃图标按钮带快捷键提示', (tester) async {
    var clicks = 0;
    await tester.pumpWidget(
      _host(
        Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            MkButton(label: '保存', onPressed: () => clicks++),
            MkButton(label: '导出中', loading: true, onPressed: () => clicks++),
            MkIconButton(
              icon: Icons.undo,
              tooltip: '撤销',
              shortcut: 'Ctrl+Z',
              selected: true,
              glass: true,
              onPressed: () => clicks++,
            ),
          ],
        ),
      ),
    );
    expect(find.byType(MkFocusRing), findsNWidgets(3));
    expect(find.byType(MkGlassPanel), findsOneWidget);
    expect(find.byTooltip('撤销  Ctrl+Z'), findsOneWidget);
    expect(
      tester.widget<IconButton>(find.byType(IconButton)).isSelected,
      isTrue,
    );
    await tester.tap(find.text('保存'));
    await tester.tap(find.text('导出中'));
    expect(clicks, 1);
    await tester.tap(find.byIcon(Icons.undo));
    expect(clicks, 2);
    await tester.pumpWidget(const SizedBox());
  });

  testWidgets('开关与滑轨回传操作值，徽标使用主题状态色', (tester) async {
    var enabled = false;
    var level = 0.0;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MkSwitch(
                value: enabled,
                onChanged: (next) => setState(() => enabled = next),
              ),
              MkSlider(
                value: level,
                min: 0,
                max: 10,
                divisions: 10,
                onChanged: (next) => setState(() => level = next),
              ),
              const MkBadge(label: '警告', tone: MkBadgeTone.warn),
            ],
          ),
        ),
      ),
    );
    await tester.tap(find.byType(Switch));
    await tester.tap(find.byType(Slider));
    await tester.pumpAndSettle();
    expect(enabled, isTrue);
    expect(level, 5);
    expect(
      tester.widget<Text>(find.text('警告')).style!.color,
      const Color(0xFFF59E0B),
    );
  });
}
