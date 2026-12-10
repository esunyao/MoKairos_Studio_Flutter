import 'package:flutter_test/flutter_test.dart';
import 'package:mokairos/main.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

void main() {
  testWidgets('展示页开关挂载 M3 组件，已有引擎报告保留探针入口', (tester) async {
    await tester.pumpWidget(const MyApp(uiGallery: true));
    await tester.pump();
    expect(find.byType(MkDesignSystemGallery), findsOneWidget);
    expect(find.byType(MkToastHost), findsOneWidget);
    expect(find.byType(LiquidGlassHost), findsOneWidget);
    await tester.pumpWidget(
      const MyApp(uiGallery: true, engineReport: 'M1 Rust: probe'),
    );
    await tester.pump();
    expect(find.byType(MkDependencySmokePanel), findsOneWidget);
    expect(find.text('M1 Rust: probe'), findsOneWidget);
    expect(tester.takeException(), isNull);
  });
}
