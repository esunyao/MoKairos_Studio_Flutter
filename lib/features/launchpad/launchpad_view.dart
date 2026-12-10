import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/services/project_coordinator.dart';
import '../../core/state/project_provider.dart';
import 'new_project_dialog.dart';
import 'recent_project_card.dart';

enum _Section {
  home('工作空间首页', MkIcons.openFile),
  templates('2027 遥测模板', MkIcons.layers),
  cmake('CMake 接入概览', MkIcons.codegen);

  const _Section(this.label, this.icon);
  final String label;
  final IconData icon;
}

String _roleGroup(RobotRole2027 role) => switch (role) {
  RobotRole2027.infantry_3 ||
  RobotRole2027.infantry_4 ||
  RobotRole2027.infantry_5 => '步兵',
  RobotRole2027.heavy_1 => '重装',
  RobotRole2027.aerial_6 => '空中',
  RobotRole2027.sentry_7 => '哨兵',
  RobotRole2027.custom => '通用',
};

/// 外壳传入快捷键指南入口。工程切换统一交给核心协调器处理。
class LaunchpadView extends ConsumerStatefulWidget {
  const LaunchpadView({super.key, required this.onShowShortcuts});
  final VoidCallback onShowShortcuts;

  @override
  ConsumerState<LaunchpadView> createState() => _LaunchpadViewState();
}

class _LaunchpadViewState extends ConsumerState<LaunchpadView> {
  var section = _Section.home;
  var filter = '全部';
  final search = TextEditingController();

  @override
  void dispose() {
    search.dispose();
    super.dispose();
  }

  Future<void> _create(
    StarterTemplateId template,
    String name,
    RobotRole2027 role, {
    String route = '/editor',
  }) async {
    final ok = await ref
        .read(projectCoordinatorProvider)
        .createNewProjectFromWizard(
          context,
          templateId: template,
          name: name,
          robotRole: role,
        );
    if (ok && mounted) context.go(route);
  }

  Future<void> _open({RecentProjectEntry? recent, bool import = false}) async {
    final coordinator = ref.read(projectCoordinatorProvider);
    final ok = import
        ? await coordinator.importRmuiProject(context)
        : recent == null
        ? await coordinator.openProjectWithDialog(context)
        : await coordinator.openRecentProject(context, recent);
    if (ok && mounted) context.go('/editor');
  }

  Future<void> _wizard([
    StarterTemplateId initial = StarterTemplateId.blank,
  ]) async {
    final result = await showNewProjectDialog(
      context,
      initialTemplate: initial,
    );
    if (!mounted) return;
    switch (result) {
      case CreateProjectChoice(:final template, :final name, :final role):
        await _create(template, name, role);
      case ImportProjectChoice():
        await _open(import: true);
      case null:
        return;
    }
  }

  void _simulate() {
    if (ref.read(projectProvider).hasOpenProject) {
      context.go('/simulator');
    } else {
      final item = starterTemplates.firstWhere(
        (item) => item.id == StarterTemplateId.linkStatus,
      );
      _create(item.id, '遥测模拟工程', item.recommendedRole, route: '/simulator');
    }
  }

  @override
  Widget build(BuildContext context) {
    final projects = ref.watch(
      projectProvider.select((state) => state.recentProjects),
    );
    final query = search.text.trim().toLowerCase();
    final filtered = projects.where(
      (p) =>
          (filter == '全部' || filter == _roleGroup(p.robotRole)) &&
          (p.name.toLowerCase().contains(query) ||
              p.filePath.toLowerCase().contains(query)),
    );
    return Material(
      color: SurfaceLevel.page.colorOf(context.colorScheme),
      child: Row(
        children: [
          SizedBox(
            width: 224,
            child: SurfaceScope(
              level: SurfaceLevel.card,
              child: Material(
                color: SurfaceLevel.card.colorOf(context.colorScheme),
                child: Padding(
                  padding: const EdgeInsets.all(12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(
                        child: ListView(
                          children: [
                            MkButton(
                              label: '新建 HUD 工程',
                              icon: MkIcons.newFile,
                              onPressed: _wizard,
                            ),
                            const SizedBox(height: 18),
                            for (final tab in _Section.values)
                              ListTile(
                                dense: true,
                                selected: tab == section,
                                leading: Icon(tab.icon, size: 18),
                                title: Text(tab.label),
                                onTap: () => setState(() => section = tab),
                              ),
                            const Divider(),
                            ListTile(
                              dense: true,
                              leading: const Icon(MkIcons.simulate, size: 18),
                              title: const Text('启动 HUD 模拟器'),
                              onTap: _simulate,
                            ),
                            ListTile(
                              dense: true,
                              leading: const Icon(MkIcons.info, size: 18),
                              title: const Text('快捷键操作指南'),
                              onTap: widget.onShowShortcuts,
                            ),
                          ],
                        ),
                      ),
                      MkSurfaceCard(
                        child: ListTile(
                          title: const Text('MoKairosUI.cmake'),
                          subtitle: const Text('查看构建接入示例'),
                          trailing: const Icon(MkIcons.chevronRight, size: 16),
                          onTap: () => setState(() => section = _Section.cmake),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          Expanded(
            child: SingleChildScrollView(
              key: ValueKey(section),
              padding: const EdgeInsets.all(24),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Text(
                    section.label,
                    style: Theme.of(context).textTheme.headlineMedium,
                  ),
                  const SizedBox(height: 16),
                  if (section == _Section.home) ...[
                    TextField(
                      controller: search,
                      decoration: const InputDecoration(
                        labelText: '搜索工程名或路径',
                        prefixIcon: Icon(MkIcons.openFile),
                      ),
                      onChanged: (_) => setState(() {}),
                    ),
                    const SizedBox(height: 16),
                    _CardGrid(
                      minWidth: 185,
                      maxColumns: 3,
                      children: [
                        for (final (title, icon, action)
                            in <(String, IconData, VoidCallback)>[
                              ('新建 1920×1080 HUD', MkIcons.newFile, _wizard),
                              ('打开 .mkui 工程包', MkIcons.openFile, () => _open()),
                              (
                                '兼容导入 .rmui 工程',
                                MkIcons.file,
                                () => _open(import: true),
                              ),
                            ])
                          MkSurfaceCard(
                            child: InkWell(
                              onTap: action,
                              child: Padding(
                                padding: const EdgeInsets.all(16),
                                child: Column(
                                  crossAxisAlignment: CrossAxisAlignment.start,
                                  children: [
                                    Icon(
                                      icon,
                                      color: context.colorScheme.primary,
                                    ),
                                    const SizedBox(height: 12),
                                    Text(
                                      title,
                                      style: Theme.of(context)
                                          .textTheme
                                          .titleSmall,
                                    ),
                                  ],
                                ),
                              ),
                            ),
                          ),
                      ],
                    ),
                    const SizedBox(height: 24),
                    Text('最近工程', style: Theme.of(context).textTheme.titleLarge),
                    const SizedBox(height: 8),
                    Wrap(
                      spacing: 6,
                      runSpacing: 4,
                      children: [
                        for (final role in const [
                          '全部',
                          '步兵',
                          '重装',
                          '空中',
                          '哨兵',
                          '通用',
                        ])
                          ChoiceChip(
                            label: Text(role),
                            selected: role == filter,
                            showCheckmark: false,
                            onSelected: (_) => setState(() => filter = role),
                          ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    if (filtered.isEmpty)
                      MkSurfaceCard(
                        padding: const EdgeInsets.all(18),
                        child: Text(
                          projects.isEmpty
                              ? '暂无最近工程。打开或保存 .mkui 后，可在这里继续编辑。'
                              : '没有匹配的最近工程，请调整搜索词或角色筛选。',
                        ),
                      )
                    else
                      _CardGrid(
                        minWidth: 215,
                        maxColumns: 4,
                        children: [
                          for (final p in filtered)
                            RecentProjectCard(
                              key: ValueKey(
                                ref
                                    .read(projectProvider.notifier)
                                    .recentProjectKey(p),
                              ),
                              entry: p,
                              onOpen: () => _open(recent: p),
                              onRemove: () => ref
                                  .read(projectProvider.notifier)
                                  .removeRecentProject(p),
                            ),
                        ],
                      ),
                    const SizedBox(height: 24),
                    Text(
                      '从模板启动',
                      style: Theme.of(context).textTheme.titleLarge,
                    ),
                    const SizedBox(height: 12),
                  ],
                  if (section != _Section.cmake)
                    _CardGrid(
                      minWidth: 230,
                      maxColumns: 4,
                      children: [
                        for (final template in starterTemplates)
                          MkSurfaceCard(
                            padding: const EdgeInsets.all(14),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Text(
                                  template.name,
                                  style: Theme.of(context)
                                      .textTheme
                                      .titleMedium,
                                ),
                                Text(template.subtitle),
                                const SizedBox(height: 12),
                                Wrap(
                                  spacing: 6,
                                  runSpacing: 4,
                                  children: [
                                    MkButton(
                                      label: '使用模板',
                                      size: MkButtonSize.sm,
                                      onPressed: () => _create(
                                        template.id,
                                        template.name,
                                        template.recommendedRole,
                                      ),
                                    ),
                                    MkButton(
                                      label: '自定义',
                                      size: MkButtonSize.sm,
                                      variant: MkButtonVariant.secondary,
                                      onPressed: () => _wizard(template.id),
                                    ),
                                  ],
                                ),
                              ],
                            ),
                          ),
                      ],
                    )
                  else
                    const MkSurfaceCard(
                      padding: EdgeInsets.all(20),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('将 .mkui 接入 CMake 目标'),
                          SizedBox(height: 8),
                          Text(
                            '导出 MoKairosUI.cmake，把模块和工程包放入固件工程。将示例中的 firmware 替换为已有目标名。',
                          ),
                          SizedBox(height: 12),
                          SelectableText(
                            'include(cmake/MoKairosUI.cmake)\n\nmokairos_add_ui(hud\n    MKUI ${r"${CMAKE_CURRENT_SOURCE_DIR}"}/ui/hud.mkui\n    TARGET firmware\n)',
                          ),
                        ],
                      ),
                    ),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

/// 卡片按可用宽度均分列宽，行高随系统文字缩放自然增长。
class _CardGrid extends StatelessWidget {
  const _CardGrid({
    required this.minWidth,
    required this.maxColumns,
    required this.children,
  });
  final double minWidth;
  final int maxColumns;
  final List<Widget> children;

  @override
  Widget build(BuildContext context) => LayoutBuilder(
    builder: (_, bounds) {
      const gap = 10.0;
      final count = ((bounds.maxWidth + gap) / (minWidth + gap)).floor().clamp(
        1,
        maxColumns,
      );
      final width = (bounds.maxWidth - gap * (count - 1)) / count;
      return Wrap(
        spacing: gap,
        runSpacing: gap,
        children: [
          for (final child in children) SizedBox(width: width, child: child),
        ],
      );
    },
  );
}
