import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mokairos/app/app.dart';
import 'package:go_router/go_router.dart';
import 'package:mokairos/features/launchpad/launchpad_view.dart';
import 'package:mokairos/main.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

void main() {
  testWidgets('默认入口挂载工程大厅、共享材质宿主与打包资产', (tester) async {
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    expect(find.byType(MoKairosApp), findsOneWidget);
    expect(find.byType(LaunchpadView), findsOneWidget);
    expect(find.byType(LiquidGlassHost), findsOneWidget);
    expect(find.byType(MkToastHost), findsOneWidget);
    for (final asset in [
      'assets/fonts/JetBrainsMono-Regular.ttf',
      'assets/images/rm-client-background.png',
    ]) {
      expect((await rootBundle.load(asset)).lengthInBytes, greaterThan(0));
    }
    expect(tester.takeException(), isNull);
  });

  testWidgets('路由直达保护与返回大厅的取消、丢弃通过同一入口', (tester) async {
    tester.view.physicalSize = const Size(1280, 800);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MyApp());
    await tester.pumpAndSettle();
    final router = GoRouter.of(tester.element(find.byType(LaunchpadView)));
    router.go('/editor');
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/');

    final create = find.widgetWithText(MkButton, '使用模板').first;
    await tester.ensureVisible(create);
    await tester.tap(create);
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/editor');
    router.go('/');
    await tester.pumpAndSettle();
    expect(find.byType(MkUnsavedChangesDialog), findsOneWidget);
    await tester.tap(find.text('取消'));
    await tester.pumpAndSettle();
    expect(router.routerDelegate.currentConfiguration.uri.path, '/editor');
    router.go('/');
    await tester.pumpAndSettle();
    await tester.tap(find.text('不保存直接返回大厅'));
    await tester.pumpAndSettle();
    expect(find.byType(LaunchpadView), findsOneWidget);
    expect(find.text('回到当前编辑'), findsNothing);
    expect(tester.takeException(), isNull);
  });
}
