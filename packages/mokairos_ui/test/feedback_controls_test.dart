import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

// 分工期间直接测试包内组件，避免依赖同步编辑中的公共导出。
// ignore: avoid_relative_lib_imports
import '../lib/src/feedback/mk_dialog.dart';
// ignore: avoid_relative_lib_imports
import '../lib/src/feedback/mk_toast.dart';
// ignore: avoid_relative_lib_imports
import '../lib/src/glass/liquid_glass.dart';
// ignore: avoid_relative_lib_imports
import '../lib/src/theme/mk_theme.dart';

void main() {
  group('M3 feedback', _feedbackTests);
}

Future<BuildContext> _mountFeedback(WidgetTester tester) async {
  late BuildContext content;
  await tester.pumpWidget(
    MaterialApp(
      theme: MkTheme.dark(),
      builder: (_, child) => LiquidGlassScope(
        settings: const MkGlassSettings(mode: MkGlassMode.off),
        child: MkToastHost(child: child!),
      ),
      home: Scaffold(
        body: Builder(
          builder: (context) {
            content = context;
            return const SizedBox.expand();
          },
        ),
      ),
    ),
  );
  return content;
}

void _feedbackTests() {
  testWidgets('第五条淘汰最旧通知，操作按钮与关闭按钮分别关闭对应卡片', (tester) async {
    final context = await _mountFeedback(tester);
    var calls = 0;
    MkToast.show(context, title: '淘汰');
    MkToast.info(context, title: '打开', duration: Duration.zero);
    MkToast.success(context, title: '成功', duration: Duration.zero);
    MkToast.warn(context, title: '警告', duration: Duration.zero);
    MkToast.error(
      context,
      title: '出错',
      description: '文件已移动',
      duration: Duration.zero,
      action: MkToastAction(label: '重试', onPressed: () => calls++),
    );
    await tester.pump();
    expect(find.text('淘汰'), findsNothing);
    expect(find.byType(MkGlassPanel), findsNWidgets(4));
    expect(find.text('文件已移动'), findsOneWidget);
    await tester.tap(find.text('重试'));
    await tester.pump();
    expect(calls, 1);
    expect(find.text('出错'), findsNothing);
    await tester.tap(find.byTooltip('关闭提示').first);
    await tester.pump(const Duration(seconds: 10));
    expect(find.text('打开'), findsNothing);
    expect(find.byType(MkGlassPanel), findsNWidgets(2));
  });

  testWidgets('悬停冻结剩余进度，移出后按余量关闭', (tester) async {
    final context = await _mountFeedback(tester);
    MkToast.info(context, title: '正在校验', duration: const Duration(seconds: 1));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 350));
    double progress() => tester
        .widget<LinearProgressIndicator>(find.byType(LinearProgressIndicator))
        .value!;
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(tester.getCenter(find.text('正在校验')));
    await tester.pump();
    final paused = progress();
    expect(paused, closeTo(.65, .01));
    await tester.pump(const Duration(seconds: 2));
    expect(progress(), paused);
    await mouse.moveTo(Offset.zero);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 600));
    expect(progress(), closeTo(.05, .01));
    await tester.pump(const Duration(milliseconds: 50));
    expect(find.text('正在校验'), findsNothing);
    await mouse.removePointer();
  });

  testWidgets('通用弹窗显示标题、副文与正文，并返回指定类型的结果', (tester) async {
    final context = await _mountFeedback(tester);
    final result = showMkDialog<int>(
      context,
      builder: (dialogContext) => MkDialogFrame(
        title: '导出',
        description: '选择文件',
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(dialogContext, 27),
            child: const Text('确定'),
          ),
        ],
        child: const Text('工程'),
      ),
    );
    await tester.pumpAndSettle();
    for (final text in ['导出', '选择文件', '工程']) {
      expect(find.text(text), findsOneWidget);
    }
    expect(tester.getSize(find.byType(MkGlassPanel)).width, 480);
    await tester.tap(find.text('确定'));
    await tester.pumpAndSettle();
    expect(await result, 27);
    expect(find.byType(MkDialogFrame), findsNothing);
  });

  for (final (label, expected) in [
    ('保存', MkUnsavedChoice.saveAndContinue),
    ('舍弃', MkUnsavedChoice.discard),
    ('留下', MkUnsavedChoice.cancel),
  ]) {
    testWidgets('未保存弹窗点击$label 返回 ${expected.name}', (tester) async {
      final context = await _mountFeedback(tester);
      final result = showMkUnsavedChangesDialog(
        context,
        title: '离开工程？',
        description: '有更改',
        saveLabel: '保存',
        discardLabel: '舍弃',
        cancelLabel: '留下',
      );
      await tester.pumpAndSettle();
      expect(find.text('离开工程？'), findsOneWidget);
      expect(find.text('有更改'), findsOneWidget);
      await tester.tap(find.text(label));
      await tester.pumpAndSettle();
      expect(await result, expected);
    });
  }

  testWidgets('关闭按钮、遮罩与 Esc 都取消离开', (tester) async {
    final context = await _mountFeedback(tester);
    for (final dismiss in [
      () => tester.tap(find.byTooltip('关闭')),
      () => tester.tapAt(const Offset(4, 4)),
      () => tester.sendKeyEvent(LogicalKeyboardKey.escape),
    ]) {
      final result = showMkUnsavedChangesDialog(context);
      await tester.pumpAndSettle();
      await dismiss();
      await tester.pumpAndSettle();
      expect(find.byType(MkDialogFrame), findsNothing);
      expect(await result, MkUnsavedChoice.cancel);
    }
  });
}
