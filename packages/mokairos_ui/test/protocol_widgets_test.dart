import 'dart:ui' show PointerDeviceKind;

import 'package:flutter/gestures.dart' show kDoubleTapTimeout;
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// Web 测试的虚拟根位于 test/，跨到 lib/ 时须使用同一入口的包 URI。
// ignore: avoid_relative_lib_imports
import '../lib/src/protocol/mk_protocol_controls.dart'
    if (dart.library.js_interop) 'package:mokairos_ui/src/protocol/mk_protocol_controls.dart';

Widget _panel(Widget child) => MaterialApp(
  home: Scaffold(
    body: Center(child: SizedBox(width: 240, child: child)),
  ),
);

final _allLayers = Set<int>.from(List.generate(10, (i) => i));

Finder _tooltip(String message) =>
    find.byWidgetPredicate((w) => w is Tooltip && w.message == message);

Future<void> _mountLayers(WidgetTester tester, List<Set<int>> changes) async {
  var visible = Set<int>.unmodifiable(_allLayers);
  await tester.pumpWidget(
    _panel(
      StatefulBuilder(
        builder: (context, setState) => MkLayerChipBar(
          visibleLayers: visible,
          countsByLayer: const {3: 2, 4: 0},
          onChanged: (next) {
            changes.add(next);
            setState(() => visible = Set.unmodifiable(next));
          },
        ),
      ),
    ),
  );
}

void main() {
  testWidgets('协议色板五列九色，主色对角平分且两队预览均使用精确色值', (tester) async {
    const fixedColors = [
      0xffffd60a,
      0xff00e676,
      0xffff8c00,
      0xffc040ff,
      0xffff69b4,
      0xff00e5ff,
      0xff000000,
      0xffffffff,
    ];
    final picked = <int>[];
    for (final team in TeamSide.values) {
      await tester.pumpWidget(
        _panel(
          MkProtocolColorPicker(value: 0, team: team, onChanged: picked.add),
        ),
      );
      final picker = find.byType(MkProtocolColorPicker);
      expect(
        find.descendant(of: picker, matching: find.byType(InkWell)),
        findsNWidgets(9),
      );
      expect(find.byType(EditableText), findsNothing);
      final p0 = tester.getCenter(find.text('0'));
      expect(tester.getCenter(find.text('4')).dy, p0.dy);
      expect(tester.getCenter(find.text('5')).dx, p0.dx);
      expect(tester.getCenter(find.text('5')).dy, greaterThan(p0.dy));

      final hex = team == TeamSide.red ? '#FF3B30' : '#00A8FF';
      final name = team == TeamSide.red ? '红方' : '蓝方';
      expect(_tooltip('0 红蓝主色 · $name $hex'), findsOneWidget);
      for (var i = 0; i < 9; i++) {
        final tile = find.ancestor(
          of: find.text('$i'),
          matching: find.byType(InkWell),
        );
        final colors = tester
            .widgetList<ColoredBox>(
              find.descendant(of: tile, matching: find.byType(ColoredBox)),
            )
            .map((box) => box.color.toARGB32());
        if (i == 0) {
          expect(colors, unorderedEquals([0xffff3b30, 0xff00a8ff]));
          final clip = tester.widget<ClipPath>(
            find.descendant(of: tile, matching: find.byType(ClipPath)),
          );
          final path = clip.clipper!.getClip(const Size(24, 14));
          expect(path.contains(const Offset(2, 2)), isTrue);
          expect(path.contains(const Offset(22, 12)), isFalse);
        } else {
          expect(colors.single, fixedColors[i - 1]);
        }
        await tester.tap(tile);
      }
    }
    expect(picked, [
      ...List.generate(9, (i) => i),
      ...List.generate(9, (i) => i),
    ]);
  });

  testWidgets('混态无选中色，点选后由调用方确认唯一色号', (tester) async {
    int? value = 3;
    var mixed = true;
    await tester.pumpWidget(
      _panel(
        StatefulBuilder(
          builder: (context, setState) => MkProtocolColorPicker(
            value: value,
            isMixed: mixed,
            team: TeamSide.red,
            onChanged: (next) => setState(() {
              value = next;
              mixed = false;
            }),
          ),
        ),
      ),
    );
    final selected = find.byWidgetPredicate(
      (w) =>
          w is Semantics &&
          w.properties.button == true &&
          w.properties.selected == true,
    );
    expect(selected, findsNothing);
    await tester.tap(find.text('8'));
    await tester.pump();
    expect(value, 8);
    expect(tester.widget<Semantics>(selected).properties.label, '8 白色');
  });

  testWidgets('十层五列两排，单击切换并且仅非空图层显示圆点', (tester) async {
    final changes = <Set<int>>[];
    await _mountLayers(tester, changes);
    final dots = find.byWidgetPredicate(
      (w) =>
          w is DecoratedBox &&
          w.decoration is BoxDecoration &&
          (w.decoration as BoxDecoration).shape == BoxShape.circle,
    );
    expect(dots, findsOneWidget);
    final tile = find.ancestor(
      of: find.text('L3'),
      matching: find.byType(InkWell),
    );
    expect(find.descendant(of: tile, matching: dots), findsOneWidget);
    for (var i = 0; i < 5; i++) {
      final upper = tester.getCenter(find.text('L$i'));
      final lower = tester.getCenter(find.text('L${i + 5}'));
      expect(lower.dx, upper.dx);
      expect(lower.dy, greaterThan(upper.dy));
      expect(upper.dy, tester.getCenter(find.text('L0')).dy);
    }
    await tester.tap(find.text('L3'), kind: PointerDeviceKind.mouse);
    await tester.pump(kDoubleTapTimeout);
    expect(changes.single, _allLayers.difference({3}));
    await tester.tap(find.text('L3'), kind: PointerDeviceKind.mouse);
    await tester.pump(kDoubleTapTimeout);
    expect(changes.last, _allLayers);
    expect(find.text('恢复全显'), findsNothing);
  });

  for (final alt in [false, true]) {
    testWidgets('${alt ? "Alt+点击" : "双击"}仅触发一次隔离，恢复全部十层', (tester) async {
      final changes = <Set<int>>[];
      await _mountLayers(tester, changes);
      final chip = find.text('L9');
      if (alt) {
        await tester.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
        await tester.tap(chip, kind: PointerDeviceKind.mouse);
        await tester.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      } else {
        await tester.tap(chip, kind: PointerDeviceKind.mouse);
        await tester.pump(const Duration(milliseconds: 80));
        await tester.tap(chip, kind: PointerDeviceKind.mouse);
      }
      await tester.pump(kDoubleTapTimeout);
      expect(changes, [
        <int>{9},
      ]);
      await tester.tap(find.text('恢复全显'));
      await tester.pump();
      expect(changes.last, _allLayers);
      expect(find.text('恢复全显'), findsNothing);
    });
  }

  testWidgets('阵营开关交回 TeamSide，滑块平滑移动，选色器同步预览', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: false);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    var team = TeamSide.red;
    final changes = <TeamSide>[];
    await tester.pumpWidget(
      _panel(
        StatefulBuilder(
          builder: (context, setState) => Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              MkTeamToggle(
                team: team,
                onChanged: (side) {
                  changes.add(side);
                  setState(() => team = side);
                },
              ),
              MkProtocolColorPicker(value: 0, team: team, onChanged: (_) {}),
            ],
          ),
        ),
      ),
    );
    final thumb = find.descendant(
      of: find.byType(AnimatedAlign),
      matching: find.byType(DecoratedBox),
    );
    Color? thumbColor() =>
        (tester.widget<DecoratedBox>(thumb).decoration as ShapeDecoration)
            .color;
    final start = tester.getCenter(thumb).dx;
    expect(thumbColor(), const Color(0xffef4444));
    await tester.tap(find.text('蓝方'));
    await tester.pump();
    expect(_tooltip('0 红蓝主色 · 蓝方 #00A8FF'), findsOneWidget);
    await tester.pump(const Duration(milliseconds: 60));
    final mid = tester.getCenter(thumb).dx;
    await tester.pumpAndSettle();
    expect(mid, greaterThan(start));
    expect(mid, lessThan(tester.getCenter(thumb).dx));
    expect(thumbColor(), const Color(0xff0284c7));
    await tester.tap(find.text('红方'));
    await tester.pumpAndSettle();
    expect(changes, [TeamSide.blue, TeamSide.red]);
    expect(tester.getCenter(thumb).dx, start);
    expect(_tooltip('0 红蓝主色 · 红方 #FF3B30'), findsOneWidget);
  });

  testWidgets('系统减少动效时，阵营滑块在下一帧到位', (tester) async {
    tester.platformDispatcher.accessibilityFeaturesTestValue =
        const FakeAccessibilityFeatures(disableAnimations: true);
    addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
    var team = TeamSide.red;
    await tester.pumpWidget(
      _panel(
        StatefulBuilder(
          builder: (context, setState) => MkTeamToggle(
            team: team,
            onChanged: (side) => setState(() => team = side),
          ),
        ),
      ),
    );
    await tester.tap(find.text('蓝方'));
    await tester.pump();
    final track = find.byType(AnimatedAlign);
    final thumb = find.descendant(
      of: track,
      matching: find.byType(DecoratedBox),
    );
    expect(tester.widget<AnimatedAlign>(track).duration, Duration.zero);
    expect(tester.getTopRight(thumb).dx, tester.getTopRight(track).dx);
  });
}
