import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../core/state/project_provider.dart';
import '../../core/state/shell_ui_provider.dart';
import '../../core/unsaved_guard/unsaved_guard.dart';
import '../../features/editor/editor_workspace.dart';
import '../../features/launchpad/launchpad_view.dart';
import '../../features/simulator/simulator_view.dart';
import '../shell/app_shell.dart';
import '../shell/shortcuts_help_dialog.dart';
import '../window/desktop_window_controller.dart';
import '../workspace/placeholder_views.dart';

/// 页面按钮、浏览器后退与深链接都通过同一个路由判定。
GoRouter createAppRouter(
  WidgetRef ref,
  GlobalKey<NavigatorState> rootKey,
  DesktopWindowController desktop,
) {
  return GoRouter(
    navigatorKey: rootKey,
    redirect: (_, state) =>
        state.uri.path != '/' && !ref.read(projectProvider).hasOpenProject
        ? '/'
        : null,
    onEnter: (_, current, next, _) async {
      if (current.uri.path != '/' && next.uri.path == '/') {
        final overlay = rootKey.currentState?.overlay?.context;
        if (overlay != null) {
          final allowed = await navigateToLaunchpadWithGuard(
            overlay,
            onContinue: () {},
          );
          if (!allowed) return const Block.stop();
        }
        ref.read(shellUiProvider.notifier).setVersionDrawerOpen(false);
      }
      return const Allow();
    },
    routes: [
      ShellRoute(
        builder: (_, state, child) =>
            AppShell(path: state.uri.path, desktop: desktop, child: child),
        routes: [
          GoRoute(
            path: '/',
            builder: (context, _) => LaunchpadView(
              onShowShortcuts: () => ShortcutsHelpDialog.show(context),
            ),
          ),
          GoRoute(path: '/editor', builder: (_, _) => const EditorWorkspace()),
          GoRoute(path: '/simulator', builder: (_, _) => const SimulatorView()),
          GoRoute(
            path: '/codegen',
            builder: (_, _) => const CodegenPlaceholderView(),
          ),
        ],
      ),
    ],
  );
}
