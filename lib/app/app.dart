import 'dart:async';

import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../core/state/app_prefs_provider.dart';
import '../core/state/project_provider.dart';
import '../core/unsaved_guard/unsaved_guard.dart';
import 'router/app_router.dart';
import 'window/desktop_window_controller.dart';

/// 整个应用共用一个基于 Riverpod 的工程会话。测试可替换存储与引擎。
class MoKairosApp extends StatelessWidget {
  const MoKairosApp({super.key, this.overrides = const []});
  final List<Override> overrides;

  @override
  Widget build(BuildContext context) =>
      ProviderScope(overrides: overrides, child: const _Workbench());
}

class _Workbench extends ConsumerStatefulWidget {
  const _Workbench();

  @override
  ConsumerState<_Workbench> createState() => _WorkbenchState();
}

class _WorkbenchState extends ConsumerState<_Workbench> {
  final _navigator = GlobalKey<NavigatorState>();
  final _desktop = DesktopWindowController();
  late final GoRouter _router;
  late final VoidCallback _unregisterUnload;

  @override
  void initState() {
    super.initState();
    _router = createAppRouter(ref, _navigator, _desktop);
    _unregisterUnload = registerWebBeforeUnload(() => hasUnsavedChanges(ref));
    _desktop.attach(
      hasUnsaved: () => hasUnsavedChanges(ref),
      confirmClose: () async {
        final overlay = _navigator.currentState?.overlay?.context;
        if (overlay == null) return false;
        return confirmWindowCloseWithGuard(overlay);
      },
    );
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted) return;
      unawaited(ref.read(appPrefsProvider.notifier).hydrate());
      unawaited(ref.read(projectProvider.notifier).hydrate());
    });
  }

  @override
  void dispose() {
    _unregisterUnload();
    _desktop.dispose();
    _router.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final prefs = ref.watch(appPrefsProvider);
    return MaterialApp.router(
      title: 'MoKairos Studio',
      debugShowCheckedModeBanner: false,
      theme: MkTheme.light(),
      darkTheme: MkTheme.dark(),
      themeMode: prefs.themeMode,
      routerConfig: _router,
      builder: (_, child) => MkWebContextMenuGuard(
        child: LiquidGlassScope(
          settings: prefs.glassSettings,
          child: LiquidGlassHost(child: MkToastHost(child: child!)),
        ),
      ),
    );
  }
}
