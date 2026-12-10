import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/services/project_coordinator.dart';
import '../../core/state/app_prefs_provider.dart';
import '../../core/state/codegen_provider.dart';
import '../../core/state/document_provider.dart';
import '../../core/state/editor_ui_provider.dart';
import '../../core/state/project_provider.dart';
import '../../core/state/shell_ui_provider.dart';
import '../../core/state/versioning_provider.dart';
import '../../features/launchpad/settings_dialog.dart';
import '../window/desktop_window_controller.dart';
import 'shortcuts_help_dialog.dart';

/// 44 dp 顶栏的空白段承担拖动，交互控件保持独立命中区域。
class AppTitleBar extends ConsumerWidget {
  const AppTitleBar({super.key, required this.path, required this.desktop});
  final String path;
  final DesktopWindowController desktop;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final lobby = path == '/';
    final prefs = ref.watch(appPrefsProvider);
    final prefActions = ref.read(appPrefsProvider.notifier);
    final project = ref.watch(projectProvider);
    final history = ref.watch(documentProvider);
    final doc = history.doc;
    final dirty =
        project.isDirty || ref.watch(codegenProvider.select((s) => s.isDirty));
    final theme = Theme.of(context);
    final title = !lobby && project.hasOpenProject
        ? '${dirty ? '• ' : ''}${doc.name} — MoKairos Studio'
        : 'MoKairos Studio';
    desktop.setTitle(title);
    return SizedBox(
      height: MkLayoutMetrics.topBarHeight,
      child: ColoredBox(
        color: context.mkTokens.chromeSurface,
        child: LayoutBuilder(
          builder: (context, constraints) {
            final compact = constraints.maxWidth < 1320;
            final row = Row(
              children: [
                SizedBox(
                  width:
                      !kIsWeb && defaultTargetPlatform == TargetPlatform.macOS
                      ? 80
                      : 8,
                ),
                Tooltip(
                  message: '返回工程大厅',
                  child: TextButton(
                    onPressed: () => context.go('/'),
                    child: Row(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Container(
                          width: 24,
                          height: 24,
                          alignment: Alignment.center,
                          decoration: ShapeDecoration(
                            shape: MkShape.sm,
                            color: theme.colorScheme.primary,
                          ),
                          child: Text(
                            'M',
                            style: TextStyle(
                              fontWeight: FontWeight.bold,
                              color: theme.colorScheme.onPrimary,
                            ),
                          ),
                        ),
                        if (!compact || lobby) ...[
                          const SizedBox(width: 8),
                          const Text('MoKairos Studio'),
                        ],
                      ],
                    ),
                  ),
                ),
                if (!lobby) ...[
                  _TitleAction(
                    icon: MkIcons.home,
                    tooltip: '返回大厅',
                    onPressed: () => context.go('/'),
                  ),
                  if (dirty)
                    Semantics(
                      label: '未保存修改',
                      child: Icon(
                        Icons.circle,
                        size: 8,
                        color: context.mkTokens.statusWarn,
                      ),
                    ),
                  Flexible(
                    child: Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 5),
                      child: Text(
                        doc.name,
                        overflow: TextOverflow.ellipsis,
                        maxLines: 1,
                      ),
                    ),
                  ),
                  if (doc.frames.isNotEmpty)
                    ConstrainedBox(
                      constraints: BoxConstraints(maxWidth: compact ? 86 : 130),
                      child: MkSelect(
                        value: doc.activeFrameId,
                        options: {for (final f in doc.frames) f.id: f.name},
                        onChanged: (id) => ref
                            .read(documentProvider.notifier)
                            .setActiveFrame(id),
                      ),
                    ),
                ],
                Expanded(
                  child: desktop.dragArea(
                    SizedBox.expand(
                      child: lobby
                          ? Align(
                              alignment: Alignment.centerLeft,
                              child: Text(
                                'RoboMaster 2027 协议 HUD 桌面工作台',
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                                style: theme.textTheme.bodySmall,
                              ),
                            )
                          : null,
                    ),
                  ),
                ),
                if (!lobby) ...[
                  MkSegmentedControl<String>(
                    value: path,
                    options: const {
                      '/editor': '编辑',
                      '/simulator': '模拟',
                      '/codegen': '代码生成',
                    },
                    onChanged: context.go,
                  ),
                  if (path == '/editor') ...[
                    _TitleAction(
                      icon: MkIcons.undo,
                      tooltip: '撤销',
                      onPressed: history.canUndo
                          ? ref.read(documentProvider.notifier).undo
                          : null,
                    ),
                    _TitleAction(
                      icon: MkIcons.redo,
                      tooltip: '重做',
                      onPressed: history.canRedo
                          ? ref.read(documentProvider.notifier).redo
                          : null,
                    ),
                  ],
                  MkTeamToggle(
                    team: ref.watch(
                      editorUiProvider.select((s) => s.previewTeam),
                    ),
                    onChanged: ref
                        .read(editorUiProvider.notifier)
                        .setPreviewTeam,
                  ),
                  _TitleAction(
                    icon: MkIcons.versionHistory,
                    tooltip: '版本历史',
                    onPressed: () => ref
                        .read(shellUiProvider.notifier)
                        .setVersionDrawerOpen(
                          !ref.read(shellUiProvider).versionDrawerOpen,
                        ),
                  ),
                  MkBadge(
                    label:
                        '${ref.watch(versioningProvider.select((s) => s.index.commits.length))}',
                  ),
                  MkButton(
                    label: '保存 .mkui',
                    icon: MkIcons.save,
                    size: MkButtonSize.sm,
                    onPressed: () => ref
                        .read(projectCoordinatorProvider)
                        .saveCurrentProject(context),
                  ),
                ] else if (project.hasOpenProject)
                  MkButton(
                    label: '回到当前编辑',
                    size: MkButtonSize.sm,
                    onPressed: () => context.go('/editor'),
                  ),
                _TitleAction(
                  icon: MkIcons.keyboard,
                  tooltip: '快捷键指南',
                  shortcut: 'F1',
                  onPressed: () => ShortcutsHelpDialog.show(context),
                ),
                _TitleAction(
                  icon: MkIcons.glass,
                  tooltip: '液态玻璃：${prefs.glassSettings.mode.name}',
                  onPressed: prefActions.cycleGlassMode,
                ),
                _TitleAction(
                  icon: prefs.themeMode == ThemeMode.dark
                      ? MkIcons.lightTheme
                      : MkIcons.darkTheme,
                  tooltip: '切换主题',
                  onPressed: prefActions.toggleThemeMode,
                ),
                _TitleAction(
                  icon: MkIcons.settings,
                  tooltip: '设置',
                  onPressed: () => showSettingsDialog(context),
                ),
                desktop.captionButtons(theme.brightness),
              ],
            );
            if (constraints.maxWidth >= 1024) return row;
            return SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: SizedBox(width: 1024, child: row),
            );
          },
        ),
      ),
    );
  }
}

/// 同时提供工具提示和稳定的无障碍名称，便于屏幕阅读器辨认纯图标命令。
class _TitleAction extends StatelessWidget {
  const _TitleAction({
    required this.icon,
    required this.tooltip,
    required this.onPressed,
    this.shortcut,
  });
  final IconData icon;
  final String tooltip;
  final VoidCallback? onPressed;
  final String? shortcut;

  @override
  Widget build(BuildContext context) => Semantics(
    container: true,
    label: tooltip,
    button: true,
    enabled: onPressed != null,
    onTap: onPressed,
    excludeSemantics: true,
    child: MkIconButton(
      icon: icon,
      tooltip: tooltip,
      shortcut: shortcut,
      onPressed: onPressed,
    ),
  );
}
