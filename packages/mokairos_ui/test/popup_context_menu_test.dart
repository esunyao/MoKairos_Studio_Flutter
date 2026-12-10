import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'package:mokairos_ui/src/glass/liquid_glass.dart';
import 'package:mokairos_ui/src/menu/mk_context_menu.dart';
import 'package:mokairos_ui/src/menu/mk_popup.dart';
import 'package:mokairos_ui/src/theme/mk_theme.dart';

Widget app(Widget child) => MaterialApp(
  theme: MkTheme.dark(),
  builder: (context, child) => MkWebContextMenuGuard(
    child: LiquidGlassScope(
      settings: const MkGlassSettings(mode: MkGlassMode.off),
      child: child!,
    ),
  ),
  home: Scaffold(body: Center(child: child)),
);

Future<void> secondary(WidgetTester tester, Offset global) async {
  final press = await tester.startGesture(
    global,
    kind: PointerDeviceKind.mouse,
    buttons: kSecondaryMouseButton,
  );
  await press.up();
  await tester.pumpAndSettle();
}

void setMotion(WidgetTester tester, {required bool reduced}) {
  tester.platformDispatcher.accessibilityFeaturesTestValue =
      FakeAccessibilityFeatures(disableAnimations: reduced);
  addTearDown(tester.platformDispatcher.clearAccessibilityFeaturesTestValue);
}

Future<void> contextKey(WidgetTester tester, LogicalKeyboardKey key) async {
  if (key == LogicalKeyboardKey.f10) {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
  }
  await tester.sendKeyEvent(key);
  if (key == LogicalKeyboardKey.f10) {
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
  }
  await tester.pumpAndSettle();
}

void main() {
  setUp(() {
    if (kIsWeb) {
      // Chrome widget tests bypass engine platform messages. Acknowledge only
      // the two browser-menu methods so the real policy can finish each switch.
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger
          .setMockMethodCallHandler(SystemChannels.contextMenu, (call) async {
            expect(
              call.method,
              anyOf('enableContextMenu', 'disableContextMenu'),
            );
            return null;
          });
    }
  });

  testWidgets(
    'button snapshot morph grows and returns to the original anchor',
    (tester) async {
      setMotion(tester, reduced: false);
      await tester.pumpWidget(
        app(
          const MkPopupButton(
            items: [MkPopupMenuItem(label: 'Save')],
            child: SizedBox(width: 64, height: 28, child: Text('File')),
          ),
        ),
      );
      final origin = tester.getRect(find.byType(MkPopupButton));
      await tester.tap(find.text('File'));
      await tester.pump();
      final menu = find.byType(MkGlassPanel);
      final route = ModalRoute.of(tester.element(menu))! as MkPopupRoute;
      expect(route.sourceImage, isNotNull);
      expect(route.anchor, origin);
      final start = tester.getSize(menu);
      double paintedWidth() =>
          (tester.getTopRight(menu) - tester.getTopLeft(menu)).distance;
      expect(paintedWidth(), closeTo(origin.width, 0.01));
      await tester.pump(const Duration(milliseconds: 50));
      expect(paintedWidth(), greaterThan(origin.width));
      await tester.pumpAndSettle();
      expect(paintedWidth(), closeTo(start.width, 0.01));
      await tester.tapAt(const Offset(8, 8));
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 210));
      expect(paintedWidth(), lessThan(start.width));
      expect(paintedWidth(), greaterThan(origin.width));
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
      expect(find.text('File').hitTestable(), findsOneWidget);
    },
  );

  testWidgets('menu fits a small viewport, avoids its anchor and scrolls', (
    tester,
  ) async {
    await tester.binding.setSurfaceSize(const Size(300, 180));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final avoid = const Rect.fromLTWH(0, 145, 300, 35);
    await tester.pumpWidget(
      app(
        Align(
          alignment: Alignment.bottomRight,
          child: MkPopupButton(
            avoid: avoid,
            items: [
              for (var i = 0; i < 3; i++) MkPopupMenuItem(label: 'Short $i'),
            ],
            child: const Text('Open'),
          ),
        ),
      ),
    );
    await tester.tap(find.text('Open'));
    await tester.pumpAndSettle();
    final panel = tester.getRect(find.byType(MkGlassPanel));
    expect(panel.left, greaterThanOrEqualTo(8));
    expect(panel.right, lessThanOrEqualTo(292));
    expect(panel.top, greaterThanOrEqualTo(8));
    expect(panel.overlaps(avoid), isFalse);
    await tester.tapAt(const Offset(1, 1));
    await tester.pumpAndSettle();
    await tester.pumpWidget(
      app(
        MkPopupButton(
          items: [
            for (var i = 0; i < 30; i++) MkPopupMenuItem(label: 'Long $i'),
          ],
          child: const Text('More'),
        ),
      ),
    );
    await tester.tap(find.text('More'));
    await tester.pumpAndSettle();
    expect(
      tester.getSize(find.byType(MkGlassPanel)).height,
      lessThanOrEqualTo(164),
    );
    await tester.ensureVisible(find.text('Long 29'));
    expect(find.text('Long 29').hitTestable(), findsOneWidget);
  });

  testWidgets(
    'submenu toggles in place and enforces disabled and danger actions',
    (tester) async {
      setMotion(tester, reduced: false);
      var calls = 0;
      await tester.pumpWidget(
        app(
          MkPopupButton(
            items: [
              MkPopupMenuItem(
                label: 'More',
                subItems: [
                  MkPopupMenuItem(
                    label: 'Locked',
                    checked: true,
                    disabled: true,
                    onPressed: () => calls++,
                  ),
                  const MkPopupDivider(),
                  MkPopupMenuItem(
                    label: 'Delete',
                    shortcut: 'Del',
                    danger: true,
                    onPressed: () => calls++,
                  ),
                ],
              ),
            ],
            child: const Text('Actions'),
          ),
        ),
      );
      await tester.tap(find.text('Actions'));
      await tester.pumpAndSettle();
      final menu = find.byType(MkPopupMenu);
      final route = ModalRoute.of(tester.element(menu));
      final folded = tester.getSize(menu).height;
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(tester.getSize(menu).height, greaterThan(folded));
      expect(ModalRoute.of(tester.element(find.text('Delete'))), same(route));
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      expect(find.text('Delete'), findsNothing);
      expect(tester.getSize(menu).height, folded);
      await tester.tap(find.text('More'));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Locked'));
      await tester.pumpAndSettle();
      expect(calls, 0);
      expect(find.byIcon(Icons.check), findsOneWidget);
      expect(
        tester.widget<Text>(find.text('Del')).style!.fontFamily,
        'JetBrainsMono',
      );
      expect(
        tester.widget<Text>(find.text('Delete')).style!.color,
        MkColorTokens.dark.statusError,
      );
      await tester.tap(find.text('Delete'));
      await tester.pumpAndSettle();
      expect(calls, 1);
      expect(menu, findsNothing);
    },
  );

  testWidgets('reduced motion lays out the target submenu on the first frame', (
    tester,
  ) async {
    setMotion(tester, reduced: true);
    await tester.pumpWidget(
      app(
        const MkPopupButton(
          items: [
            MkPopupMenuItem(
              label: 'More',
              subItems: [MkPopupMenuItem(label: 'Save')],
            ),
          ],
          child: Text('File'),
        ),
      ),
    );
    await tester.tap(find.text('File'));
    await tester.pump();
    final menu = find.byType(MkPopupMenu);
    final route = ModalRoute.of(tester.element(menu))! as MkPopupRoute;
    expect(route.transitionDuration, Duration.zero);
    expect(route.reverseTransitionDuration, Duration.zero);
    final folded = tester.getSize(menu).height;
    await tester.tap(find.text('More'));
    await tester.pump();
    expect(find.text('Save').hitTestable(), findsOneWidget);
    expect(tester.getSize(menu).height, greaterThan(folded));
    await tester.tap(find.text('More'));
    await tester.pump();
    expect(find.text('Save'), findsNothing);
    expect(tester.getSize(menu).height, folded);
    expect(tester.takeException(), isNull);
  });

  testWidgets(
    'context menu runs selection before building and closes toward the pointer',
    (tester) async {
      setMotion(tester, reduced: false);
      final calls = <Offset>[];
      await tester.pumpWidget(
        app(
          MkContextMenuRegion(
            onBeforeOpen: calls.add,
            itemsBuilder: (_, local) {
              expect(calls.last, local);
              return const [MkPopupMenuItem(label: 'Align')];
            },
            child: const SizedBox(width: 120, height: 80),
          ),
        ),
      );
      final at =
          tester.getTopLeft(find.byType(MkContextMenuRegion)) +
          const Offset(9, 11);
      await secondary(tester, at);
      expect(calls, [const Offset(9, 11)]);
      final menu = find.byType(MkGlassPanel);
      final route = ModalRoute.of(tester.element(menu))! as MkPopupRoute;
      expect(route.sourceImage, isNull);
      expect(route.anchor, at & Size.zero);
      final center = tester.getCenter(menu);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pump();
      await tester.pump(const Duration(milliseconds: 220));
      expect(
        (tester.getCenter(menu) - at).distance,
        lessThan((center - at).distance),
      );
      expect(
        tester
            .widget<LiquidGlassFade>(find.byType(LiquidGlassFade))
            .opacity
            .value,
        lessThan(1),
      );
      await tester.pumpAndSettle();
      expect(menu, findsNothing);
    },
  );

  testWidgets('Shift+F10 and ContextMenu key open for the focused region', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const MkContextMenuRegion(
          items: [MkPopupMenuItem(label: 'Inspect')],
          child: Focus(autofocus: true, child: Text('Target')),
        ),
      ),
    );
    await tester.pumpAndSettle();
    for (final key in [
      LogicalKeyboardKey.f10,
      LogicalKeyboardKey.contextMenu,
    ]) {
      await contextKey(tester, key);
      expect(find.text('Inspect'), findsOneWidget);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(find.text('Inspect'), findsNothing);
    }
  });

  testWidgets('editable text keeps its own secondary-click handling', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const MkContextMenuRegion(
          items: [MkPopupMenuItem(label: 'Outer action')],
          child: SizedBox(width: 200, child: TextField()),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await secondary(tester, tester.getCenter(find.byType(EditableText)));
    expect(find.text('Outer action'), findsNothing);
    if (kIsWeb) expect(BrowserContextMenu.enabled, isTrue);
    await tester.showKeyboard(find.byType(EditableText));
    for (final key in [
      LogicalKeyboardKey.contextMenu,
      LogicalKeyboardKey.f10,
    ]) {
      await contextKey(tester, key);
      expect(find.text('Outer action'), findsNothing);
      if (kIsWeb) expect(BrowserContextMenu.enabled, isTrue);
    }
  });

  testWidgets('editor restores local pointer and keyboard context menu', (
    tester,
  ) async {
    await tester.pumpWidget(
      app(
        const MkContextMenuRegion(
          items: [MkPopupMenuItem(label: 'Outer action')],
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text('Shell'),
              MkWebContextMenuGuard.restore(
                child: Focus(autofocus: true, child: Text('Editor')),
              ),
            ],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final editor = tester.getCenter(find.text('Editor'));
    final shell = tester.getCenter(find.text('Shell'));
    final mouse = await tester.startGesture(
      editor,
      kind: PointerDeviceKind.mouse,
      buttons: kSecondaryMouseButton,
    );
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('Outer action'), findsNothing);
    if (kIsWeb) expect(BrowserContextMenu.enabled, isTrue);
    for (final key in [
      LogicalKeyboardKey.contextMenu,
      LogicalKeyboardKey.f10,
    ]) {
      await mouse.moveTo(shell);
      await tester.pump();
      if (kIsWeb) expect(BrowserContextMenu.enabled, isFalse);
      await contextKey(tester, key);
      expect(find.text('Outer action'), findsNothing);
      if (kIsWeb) expect(BrowserContextMenu.enabled, isTrue);
      await mouse.moveTo(editor);
    }
    await mouse.down(shell);
    await mouse.up();
    await tester.pumpAndSettle();
    expect(find.text('Outer action'), findsOneWidget);
    if (kIsWeb) expect(BrowserContextMenu.enabled, isFalse);
    await mouse.removePointer();
    await tester.pumpWidget(const SizedBox());
    await tester.pumpAndSettle();
    if (kIsWeb) expect(BrowserContextMenu.enabled, isTrue);
  });
}
