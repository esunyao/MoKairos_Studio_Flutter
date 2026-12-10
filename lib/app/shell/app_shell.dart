import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/services/project_coordinator.dart';
import '../../core/state/document_provider.dart';
import '../../core/state/project_provider.dart';
import '../../core/state/shell_ui_provider.dart';
import '../../features/version_control/version_drawer.dart';
import '../window/desktop_window_controller.dart';
import 'app_title_bar.dart';
import 'shortcuts_help_dialog.dart';

/// 编辑文本时保留问号输入；功能键 F1 始终可打开指南。
class _HelpCharacter extends CharacterActivator {
  const _HelpCharacter() : super('?');

  @override
  bool accepts(KeyEvent event, HardwareKeyboard state) {
    final focus = FocusManager.instance.primaryFocus?.context;
    if (focus?.widget is EditableText ||
        focus?.findAncestorWidgetOfExactType<EditableText>() != null) {
      return false;
    }
    return super.accepts(event, state);
  }
}

class AppShell extends ConsumerWidget {
  const AppShell({
    super.key,
    required this.path,
    required this.desktop,
    required this.child,
  });
  final String path;
  final DesktopWindowController desktop;
  final Widget child;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final mac = defaultTargetPlatform == TargetPlatform.macOS;
    final workspace = path != '/';
    final hasProject = ref.watch(
      projectProvider.select((s) => s.hasOpenProject),
    );
    final drawer = ref.watch(
      shellUiProvider.select((s) => s.versionDrawerOpen),
    );
    SingleActivator command(LogicalKeyboardKey key, {bool shift = false}) =>
        SingleActivator(key, control: !mac, meta: mac, shift: shift);
    void help() => ShortcutsHelpDialog.show(context);
    final bindings = <ShortcutActivator, VoidCallback>{
      const SingleActivator(LogicalKeyboardKey.f1): help,
      const _HelpCharacter(): help,
      if (hasProject) ...{
        command(LogicalKeyboardKey.keyS): () =>
            ref.read(projectCoordinatorProvider).saveCurrentProject(context),
        command(LogicalKeyboardKey.keyS, shift: true): () => ref
            .read(projectCoordinatorProvider)
            .saveCurrentProject(context, saveAs: true),
      },
      if (workspace) ...{
        command(LogicalKeyboardKey.keyZ): ref
            .read(documentProvider.notifier)
            .undo,
        command(LogicalKeyboardKey.keyZ, shift: true): ref
            .read(documentProvider.notifier)
            .redo,
        command(LogicalKeyboardKey.keyY): ref
            .read(documentProvider.notifier)
            .redo,
      },
    };
    return CallbackShortcuts(
      bindings: bindings,
      child: Focus(
        autofocus: true,
        child: Scaffold(
          body: Column(
            children: [
              AppTitleBar(path: path, desktop: desktop),
              Expanded(
                child: Stack(
                  fit: StackFit.expand,
                  children: [
                    SurfaceScope(level: SurfaceLevel.page, child: child),
                    if (workspace && drawer) const VersionDrawer(),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
