import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

void main() {
  testWidgets('展示页切换主题和三档材质，编辑器卸载后释放资源', (tester) async {
    tester.view.physicalSize = const Size(1280, 900);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    await tester.pumpWidget(const MkDesignSystemGallery());
    await tester.pump();
    expect(find.byType(MkCodeEditor, skipOffstage: false), findsOneWidget);
    for (final entry in {
      '关闭': 'off',
      '标准': 'standard',
      '极致': 'ultra',
    }.entries) {
      await tester.tap(find.text(entry.key));
      await tester.pump();
      expect(find.textContaining('mode=${entry.value}'), findsOneWidget);
    }
    await tester.tap(find.byTooltip('切换至浅色'));
    await tester.pumpAndSettle();
    expect(
      Theme.of(tester.element(find.byType(Scaffold))).brightness,
      Brightness.light,
    );
    await tester.pumpWidget(const SizedBox.shrink());
    await tester.pump();
    expect(tester.takeException(), isNull);
  });
}
