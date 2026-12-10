import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos/app/app.dart';
import 'package:mokairos/app/shell/shortcuts_help_dialog.dart';
import 'package:mokairos/core/state/app_prefs_provider.dart';
import 'package:mokairos/core/state/document_provider.dart';
import 'package:mokairos/core/storage/prefs_storage.dart';
import 'package:mokairos/features/launchpad/launchpad_view.dart';
import 'package:mokairos/features/launchpad/new_project_dialog.dart';
import 'package:mokairos/features/launchpad/recent_project_card.dart';
import 'package:mokairos/features/launchpad/settings_dialog.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

/// 使用可重建的内存偏好，真实应用负责主题继承、导航与列表恢复。
class _Prefs implements MkPrefsStorage {
  final data = <String, Object>{};

  @override
  Future<double?> getDouble(String key) async => data[key] as double?;
  @override
  Future<String?> getString(String key) async => data[key] as String?;
  @override
  Future<void> setDouble(String key, double value) async => data[key] = value;
  @override
  Future<void> setString(String key, String value) async => data[key] = value;
}

Future<_Prefs> _mount(
  WidgetTester tester, {
  List<RecentProjectEntry> recent = const [],
}) async {
  tester.view.devicePixelRatio = 1;
  tester.view.physicalSize = const Size(1024, 720);
  addTearDown(tester.view.resetPhysicalSize);
  addTearDown(tester.view.resetDevicePixelRatio);
  final prefs = _Prefs();
  prefs.data['mokairos.recentProjects.v1'] = jsonEncode(recent);
  await tester.pumpWidget(
    MoKairosApp(overrides: [prefsStorageProvider.overrideWithValue(prefs)]),
  );
  await tester.pumpAndSettle();
  return prefs;
}

Future<void> click(WidgetTester tester, Finder target) async {
  await tester.ensureVisible(target);
  await tester.tap(target);
  await tester.pumpAndSettle();
}

RecentProjectEntry recent(String name, String path, RobotRole2027 role) =>
    RecentProjectEntry(
      projectId: name,
      name: name,
      filePath: path,
      robotRole: role,
      frameCount: 1,
      graphicCount: 2,
      commitCount: 3,
      updatedAt: '2026-12-11T00:00:00Z',
    );

void main() {
  testWidgets('1024×720 大厅与指南可操作，目录列出四套通用模板', (tester) async {
    await _mount(tester);
    for (final item in starterTemplates) {
      expect(find.text(item.name), findsOneWidget);
    }
    await click(tester, find.text('2027 遥测模板').first);
    for (final item in starterTemplates) {
      expect(find.text(item.subtitle), findsOneWidget);
    }
    await click(tester, find.text('CMake 接入概览').first);
    expect(find.textContaining('mokairos_add_ui'), findsOneWidget);
    await click(tester, find.text('快捷键操作指南'));
    expect(find.byType(ShortcutsHelpDialog), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.f1);
    await tester.pumpAndSettle();
    expect(find.byType(ShortcutsHelpDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });

  testWidgets('最近工程按名称、路径和角色组合筛选，并支持右键和显式移除', (tester) async {
    final entries = [
      recent('Alpha', 'C:/Radar/Alpha.mkui', RobotRole2027.infantry_5),
      recent('Beta', 'C:/Radar/Beta.mkui', RobotRole2027.heavy_1),
      recent('Gamma', 'C:/Else/Gamma.mkui', RobotRole2027.custom),
    ];
    final prefs = await _mount(tester, recent: entries);
    final input = find.byType(TextField);
    await tester.enterText(input, ' BETA ');
    await tester.pump();
    expect(find.byType(RecentProjectCard), findsOneWidget);
    expect(find.text('Beta'), findsOneWidget);
    await tester.enterText(input, 'radar/');
    await tester.pump();
    expect(find.byType(RecentProjectCard), findsNWidgets(2));
    await click(tester, find.text('通用').first);
    expect(find.textContaining('没有匹配的最近工程'), findsOneWidget);
    await click(tester, find.text('步兵'));
    final card = find.byType(RecentProjectCard);
    expect(card, findsOneWidget);
    expect(find.text('Alpha'), findsOneWidget);
    expect(
      find.descendant(of: card, matching: find.byType(MkContextMenuRegion)),
      findsOneWidget,
    );
    await tester.ensureVisible(card);
    final mouse = await tester.startGesture(
      tester.getCenter(card),
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('打开工程'), findsOneWidget);
    await click(tester, find.text('从最近列表移除'));
    expect(find.text('Alpha'), findsNothing);
    await click(tester, find.text('全部'));
    await click(tester, find.byTooltip('从最近列表移除'));
    expect(find.text('Beta'), findsNothing);
    final stored =
        jsonDecode(prefs.data['mokairos.recentProjects.v1']! as String) as List;
    expect(stored.single['name'], 'Gamma');
    expect(tester.takeException(), isNull);
  });

  testWidgets('向导切换模板会重选推荐角色，保留手填名称并进入 /editor', (tester) async {
    await _mount(tester);
    await click(tester, find.text('新建 HUD 工程'));
    final dialog = find.byType(NewProjectDialog);
    Finder inside(Finder f) => find.descendant(of: dialog, matching: f);
    await tester.enterText(inside(find.byType(TextField)), '  车载遥测  ');
    await click(tester, inside(find.byType(MkSelect<RobotRole2027>)));
    await click(tester, find.text('4 号步兵机器人'));
    await click(tester, inside(find.text('电池仪表')));
    expect(inside(find.text('通用自定义工程')), findsOneWidget);
    await click(tester, inside(find.byType(MkSelect<RobotRole2027>)));
    await click(tester, find.text('5 号步兵机器人'));
    final context = tester.element(find.byType(LaunchpadView));
    final container = ProviderScope.containerOf(context);
    final router = GoRouter.of(context);
    await click(tester, inside(find.text('创建并进入画布')));
    expect(router.routerDelegate.currentConfiguration.uri.path, '/editor');
    final doc = container.read(documentProvider).doc;
    expect(doc.name, '车载遥测');
    expect(doc.robotRole, RobotRole2027.infantry_5);
    expect(
      doc.frames.first.graphics.map((g) => g.varKey),
      contains('battery.percent'),
    );
    expect(tester.takeException(), isNull);
  });

  testWidgets('偏好修改即时进入根主题和玻璃 Scope，作者按保存落盘', (tester) async {
    final store = await _mount(tester);
    await click(tester, find.byTooltip('设置'));
    final context = tester.element(find.byType(LaunchpadView));
    MkGlassSettings glass() => LiquidGlassScope.of(context);
    await click(tester, find.text('Light Precision'));
    expect(Theme.of(context).brightness, Brightness.light);
    expect(store.data['mokairos.themeMode'], 'light');
    await click(tester, find.text('关闭 off'));
    expect(glass().mode, MkGlassMode.off);
    expect(find.byType(MkSlider), findsNothing);
    await click(tester, find.text('标准 standard'));
    expect(glass().mode, MkGlassMode.standard);
    for (var i = 0; i < 3; i++) {
      final slider = find.byType(Slider).at(i);
      await tester.ensureVisible(slider);
      final box = tester.getRect(slider);
      await tester.tapAt(Offset(box.left + box.width * .7, box.center.dy));
      await tester.pumpAndSettle();
    }
    for (final value in [
      glass().refractionScale,
      glass().blurScale,
      glass().tintOpacityScale,
    ]) {
      expect(value, greaterThan(1));
    }
    await click(tester, find.text('极致 ultra'));
    expect(glass().mode, MkGlassMode.ultra);
    await click(tester, find.text('恢复推荐默认'));
    expect(glass(), const MkGlassSettings());
    await click(tester, find.text('蓝方'));
    final input = find.descendant(
      of: find.byType(SettingsDialog),
      matching: find.byType(TextField),
    );
    await tester.ensureVisible(input);
    await tester.enterText(input, '  Operator  ');
    expect(store.data['mokairos.authorName'], isNull);
    await click(tester, find.text('保存'));
    expect(store.data['mokairos.authorName'], 'Operator');
    expect(
      ProviderScope.containerOf(context)
          .read(appPrefsProvider)
          .defaultPreviewTeam,
      TeamSide.blue,
    );
    expect(find.byType(SettingsDialog), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
