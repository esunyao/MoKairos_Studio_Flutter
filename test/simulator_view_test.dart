import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos/core/canvas/protocol_canvas_viewport.dart';
import 'package:mokairos/core/state/document_provider.dart';
import 'package:mokairos/core/state/editor_ui_provider.dart';
import 'package:mokairos/core/state/simulator_provider.dart';
import 'package:mokairos/features/simulator/simulator_view.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

const line = LineGraphic(
  id: 'line',
  figureName: 'LIN',
  displayName: '横线',
  groupId: 'g',
  dynamic: true,
  startX: 60,
  startY: 120,
  endX: 180,
  endY: 120,
);
const label = TextGraphic(
  id: 'text',
  figureName: 'TXT',
  displayName: '状态',
  groupId: 'g',
  dynamic: true,
  x: 120,
  y: 100,
  fontSize: 20,
  text: '就绪',
);
const circle = CircleGraphic(
  id: 'circle',
  figureName: 'CIR',
  displayName: '静态圆',
  groupId: 'g',
  centerX: 100,
  centerY: 100,
  radius: 20,
);

Future<ProviderContainer> mount(
  WidgetTester tester, {
  bool wrapSeq = false,
  List<MkuiGraphic> graphics = const [line, label, circle],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1024, 720);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final container = ProviderContainer();
  addTearDown(container.dispose);
  final doc = createDocumentFromTemplate(StarterTemplateId.blank);
  final frame = doc.frames.first.copyWith(
    groups: const [MkuiGroup(id: 'g', name: '测试分组')],
    graphics: graphics,
  );
  container
      .read(documentProvider.notifier)
      .loadDocument(
        doc.copyWith(robotRole: RobotRole2027.infantry_3, frames: [frame]),
      );
  if (wrapSeq) {
    container
        .read(simulatorProvider.notifier)
        .appendPacketLogs(
          encodeFramePackets(
            frame: frame.copyWith(graphics: [circle]),
            senderId: 3,
            receiverId: 0x103,
            startSeq: 254,
            operate: GraphicOperateType.add,
          ),
        );
  }
  await tester.pumpWidget(
    UncontrolledProviderScope(
      container: container,
      child: MaterialApp(
        theme: MkTheme.light(),
        home: const Scaffold(body: SimulatorView()),
      ),
    ),
  );
  await tester.pumpAndSettle();
  return container;
}

Future<void> tap(WidgetTester t, String label) async {
  final target = find.text(label);
  await t.ensureVisible(target);
  await t.tap(target);
  await t.pumpAndSettle();
}

void main() {
  testWidgets('圆弧和数值覆盖保留同图元其他字段，频率联动估算带宽', (t) async {
    const arc = ArcGraphic(
      id: 'arc',
      figureName: 'ARC',
      displayName: '弧线',
      groupId: 'g',
      dynamic: true,
      centerX: 90,
      centerY: 90,
      rx: 40,
      ry: 40,
      startAngle: 20,
      endAngle: 60,
    );
    const number = FloatGraphic(
      id: 'float',
      figureName: 'FLT',
      displayName: '浮点',
      groupId: 'g',
      dynamic: true,
      x: 60,
      y: 60,
      fontSize: 15,
      value: 2.5,
    );
    const integer = IntGraphic(
      id: 'int',
      figureName: 'INT',
      displayName: '整数',
      groupId: 'g',
      dynamic: true,
      x: 60,
      y: 120,
      fontSize: 15,
      value: 5,
    );
    final c = await mount(t, graphics: [arc, number, integer, label]);
    final frequency = t.widget<MkSlider>(find.byType(MkSlider).first);
    frequency.onChanged!(30);
    await t.pump();
    final usage = t.widget<MkBadge>(
      find.widgetWithText(MkBadge, '预计 4500 B/s · 121.0%'),
    );
    expect(usage.tone, MkBadgeTone.warn);
    c
        .read(simulatorProvider.notifier)
        .setGraphicOverride(arc.id, const TelemetryOverride(color: 3));
    final angle = find.descendant(
      of: find.byKey(ValueKey(arc.id)),
      matching: find.byType(MkSlider),
    );
    await t.ensureVisible(angle);
    t.widget<MkSlider>(angle).onChanged!(193);
    await t.pump();
    for (final (g, step, value) in [(number, .5, 1.5), (integer, 1.0, -3.0)]) {
      final field = find.descendant(
        of: find.byKey(ValueKey(g.id)),
        matching: find.byType(MkNumberStepper),
      );
      await t.ensureVisible(field);
      final control = t.widget<MkNumberStepper>(field);
      expect(control.step, step);
      control.onChanged!(value);
      await t.pump();
    }
    final packet = c.read(simulatorProvider).packetLogs.first;
    final content = [
      for (final g in [
        arc.copyWith(endAngle: 193, color: 3),
        number.copyWith(value: 1.5),
        integer.copyWith(value: -3),
      ])
        ...encodeInteractionFigure(g, GraphicOperateType.modify),
    ];
    expect(packet.rawBytes.sublist(13, 13 + content.length), content);
    expect(packet.crcValid, isTrue);
    expect(t.takeException(), isNull);
  });

  testWidgets('只读共享视口提供缩放和显隐菜单', (t) async {
    final c = await mount(t);
    final view = find.byType(ProtocolCanvasViewport);
    final viewport = t.widget<ProtocolCanvasViewport>(view);
    expect(viewport.editable, isFalse);
    expect(viewport.paintOverlay, isNull);
    expect(viewport.onEditDown, isNull);
    final grid = c.read(editorUiProvider).showGrid;
    await t.tapAt(
      t.getCenter(view),
      buttons: kSecondaryMouseButton,
      kind: PointerDeviceKind.mouse,
    );
    await t.pumpAndSettle();
    expect(find.text('缩放到 100%'), findsOneWidget);
    await tap(t, grid ? '隐藏点阵网格' : '显示点阵网格');
    expect(c.read(editorUiProvider).showGrid, !grid);
    expect(t.takeException(), isNull);
  });

  testWidgets('三模式、阵营和角色身份与本地报文地址一致', (t) async {
    final c = await mount(t);
    expect(find.text('发送 3 → 接收 0x0103'), findsOneWidget);
    await tap(t, '蓝方');
    expect(find.text('发送 103 → 接收 0x0167'), findsOneWidget);
    await tap(t, '机器人上行');
    expect(find.textContaining('物理串口联调占位说明'), findsOneWidget);
    await tap(t, '发送整帧突发');
    expect(c.read(simulatorProvider).packetLogs.first.direction, 'RX');
    await tap(t, '下发裁判');
    expect(find.textContaining('物理串口联调占位说明'), findsOneWidget);
    await tap(t, '本地模拟');
    expect(find.textContaining('物理串口联调占位说明'), findsNothing);
    Future<void> role(RobotRole2027 next) async {
      final select = find.byType(MkSelect<RobotRole2027>);
      await t.tap(select);
      await t.pumpAndSettle();
      await tap(t, getRobotRoleMeta(next).label);
      expect(c.read(documentProvider).doc.robotRole, next);
    }

    await role(RobotRole2027.sentry_7);
    expect(find.text('上限 5120 B/s'), findsOneWidget);
    expect(find.textContaining('ID: 107 → 无选手端'), findsOneWidget);
    await tap(t, '发送整帧突发');
    var packet = c.read(simulatorProvider).packetLogs.first;
    expect([packet.senderId, packet.receiverId], [107, 0]);
    await role(RobotRole2027.custom);
    expect(find.text('上限 3720 B/s'), findsOneWidget);
    expect(find.text('发送 103 → 无选手端'), findsOneWidget);
    expect(find.textContaining('ID: 103 → 无选手端'), findsOneWidget);
    expect(find.text('本地默认模拟接收地址 0x0167'), findsOneWidget);
    await tap(t, '发送整帧突发');
    packet = c.read(simulatorProvider).packetLogs.first;
    expect([packet.senderId, packet.receiverId], [103, 0x0167]);
    expect(t.takeException(), isNull);
  });

  testWidgets('当次覆盖进入动态报文，暂停与整帧突发独立，序号按包回绕', (t) async {
    final c = await mount(t, wrapSeq: true);
    final original = c.read(documentProvider);
    final slider = find.descendant(
      of: find.byKey(const ValueKey('line')),
      matching: find.byType(MkSlider),
    );
    await t.ensureVisible(slider);
    await t.tap(slider);
    await t.pumpAndSettle();
    final sim = c.read(simulatorProvider);
    final x = sim.overrides[line.id]!.endX!;
    expect(x, isNot(line.endX));
    final viewport = t.widget<ProtocolCanvasViewport>(
      find.byType(ProtocolCanvasViewport),
    );
    expect(viewport.simOverrides[line.id]!.endX, x);
    final modified = sim.packetLogs.take(2).toList();
    expect(modified.map((p) => p.rawBytes[3]), [0, 255]);
    expect(modified.map((p) => p.itemCount), [1, 1]);
    expect(
      modified.every(
        (p) => (p.rawBytes[16] & 7) == GraphicOperateType.modify.index,
      ),
      isTrue,
    );
    expect(
      modified.first.rawBytes.sublist(13, 28),
      encodeInteractionFigure(
        line.copyWith(endX: x),
        GraphicOperateType.modify,
      ),
    );
    await tap(t, '暂停监听');
    final input = find.descendant(
      of: find.byKey(const ValueKey('text')),
      matching: find.byType(TextField),
    );
    await t.ensureVisible(input);
    final valid = '字' * 10;
    await t.enterText(input, valid);
    await t.pump();
    await t.enterText(input, '$valid字');
    await t.pump();
    expect(c.read(simulatorProvider).overrides[label.id]!.text, valid);
    expect(c.read(simulatorProvider).packetLogs.length, 3);
    await tap(t, '发送整帧突发');
    final logs = c.read(simulatorProvider).packetLogs;
    expect(logs.map((p) => p.rawBytes[3]), [2, 1, 0, 255, 254]);
    expect(logs.first.itemCount, 2);
    expect(
      logs.first.rawBytes.sublist(13, 28),
      encodeInteractionFigure(line.copyWith(endX: x), GraphicOperateType.add),
    );
    expect(logs[1].rawBytes.sublist(28, 58), utf8.encode(valid));
    expect(logs.every((p) => p.crcValid), isTrue);
    await t.tap(find.byKey(ValueKey(logs.first.id)));
    await t.pumpAndSettle();
    expect(find.text(formatHexBytes(logs.first.rawBytes)), findsOneWidget);
    await tap(t, '清空');
    expect(find.text('原始帧字节'), findsNothing);
    expect(c.read(simulatorProvider).packetLogs, isEmpty);
    await tap(t, '重置');
    expect(c.read(simulatorProvider).overrides, isEmpty);
    expect(
      t
          .widget<ProtocolCanvasViewport>(find.byType(ProtocolCanvasViewport))
          .simOverrides,
      isEmpty,
    );
    expect(t.widget<TextField>(input).controller!.text, label.text);
    expect(c.read(documentProvider), same(original));
    await tap(t, '启动监听');
    expect(c.read(simulatorProvider).running, isTrue);
    expect(t.takeException(), isNull);
  });
}
