import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/state/codegen_provider.dart';
import '../../core/state/document_provider.dart';
import '../../core/state/editor_ui_provider.dart';
import '../../core/services/project_coordinator.dart';

/// M4 暴露真实文档操作，用于工程编辑、撤销和版本回滚。
class EditorPlaceholderView extends ConsumerWidget {
  const EditorPlaceholderView({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final state = ref.watch(documentProvider);
    final document = state.doc;
    final actions = ref.read(documentProvider.notifier);
    final frame = state.activeFrame;
    return _WorkspaceSection(
      title: document.name,
      caption: '1920×1080 协议画布将在 M5 接入',
      children: [
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            MkBadge(label: getRobotRoleMeta(document.robotRole).label),
            MkBadge(label: frame?.name ?? '无活动画面'),
            MkBadge(label: '${frame?.graphics.length ?? 0} 个图元'),
          ],
        ),
        Wrap(
          spacing: 8,
          runSpacing: 8,
          children: [
            MkButton(
              label: '快速添加示例图元',
              icon: MkIcons.add,
              onPressed: frame == null
                  ? null
                  : () => actions.addGraphic(GraphicKind.line),
            ),
            MkButton(
              label: '修改工程名称',
              variant: MkButtonVariant.secondary,
              onPressed: () async {
                var name = document.name;
                final result = await showMkDialog<String>(
                  context,
                  builder: (dialog) => MkDialogFrame(
                    title: '修改工程名称',
                    actions: [
                      MkButton(
                        label: '取消',
                        variant: MkButtonVariant.ghost,
                        onPressed: () => Navigator.pop(dialog),
                      ),
                      MkButton(
                        label: '确定',
                        onPressed: () {
                          if (name.trim().isNotEmpty) {
                            Navigator.pop(dialog, name.trim());
                          }
                        },
                      ),
                    ],
                    child: TextFormField(
                      initialValue: name,
                      autofocus: true,
                      decoration: const InputDecoration(labelText: '工程名'),
                      onChanged: (value) => name = value,
                      onFieldSubmitted: (value) {
                        if (value.trim().isNotEmpty) {
                          Navigator.pop(dialog, value.trim());
                        }
                      },
                    ),
                  ),
                );
                if (context.mounted && result != null) {
                  actions.updateMeta(name: result);
                }
              },
            ),
            MkButton(
              label: '切换活动画面',
              variant: MkButtonVariant.secondary,
              onPressed: () {
                if (document.frames.length < 2) {
                  actions.addFrame('画面 ${document.frames.length + 1}');
                } else {
                  final i = document.frames.indexWhere(
                    (f) => f.id == document.activeFrameId,
                  );
                  actions.setActiveFrame(
                    document.frames[(i + 1) % document.frames.length].id,
                  );
                }
              },
            ),
          ],
        ),
        Wrap(
          spacing: 12,
          runSpacing: 8,
          children: [
            MkButton(
              label: '导出 .rmui',
              icon: MkIcons.exportFile,
              variant: MkButtonVariant.ghost,
              onPressed: () => ref
                  .read(projectCoordinatorProvider)
                  .exportCurrentAsRmui(context),
            ),
            MkButton(
              label: '导出 JSON',
              variant: MkButtonVariant.ghost,
              onPressed: () => ref
                  .read(projectCoordinatorProvider)
                  .exportCurrentAsJson(context),
            ),
          ],
        ),
      ],
    );
  }
}

class SimulatorPlaceholderView extends ConsumerWidget {
  const SimulatorPlaceholderView({super.key});
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(documentProvider.select((s) => s.doc));
    final role = getRobotRoleMeta(doc.robotRole);
    final red =
        ref.watch(editorUiProvider.select((s) => s.previewTeam)) ==
        TeamSide.red;
    final client = red ? role.redClientId : role.blueClientId;
    final report = preflightDocument(doc);
    return _WorkspaceSection(
      title: 'HUD 模拟器',
      caption: '画布预览与串口模拟将在 M5 接入',
      children: [
        Text(role.label),
        Text(
          '机器人 ID  ${red ? role.redRobotId : role.blueRobotId}     客户端 ID  ${client == null ? '无' : '0x${client.toRadixString(16).padLeft(4, '0')}'}',
        ),
        Text('带宽上限  ${role.bandwidthLimitBytesPerSec} B/s'),
        Text(
          '协议预检  ${report.passed ? '通过' : '未通过'} · ${report.errorCount} 个错误 · ${report.warningCount} 个警告',
        ),
        for (final issue in report.issues) Text(issue.message),
      ],
    );
  }
}

class CodegenPlaceholderView extends ConsumerStatefulWidget {
  const CodegenPlaceholderView({super.key});
  @override
  ConsumerState<CodegenPlaceholderView> createState() =>
      _CodegenPlaceholderState();
}

class _CodegenPlaceholderState extends ConsumerState<CodegenPlaceholderView> {
  late Future<void> metadata;
  @override
  void initState() {
    super.initState();
    metadata = ref.read(codegenProvider.notifier).bootstrapMetadata();
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(codegenProvider);
    return _WorkspaceSection(
      title: '代码生成',
      caption: '代码与节点编辑器将在 M6 接入',
      children: [
        Text('Profile  ${state.profile.mode.name} · ${state.profile.prefix}'),
        Text('基底  ${state.profile.base}'),
        Text('Rust 内置预设', style: Theme.of(context).textTheme.titleMedium),
        FutureBuilder<void>(
          future: metadata,
          builder: (context, value) {
            if (value.hasError) {
              return Wrap(
                children: [
                  Text('读取预设失败：${value.error}'),
                  MkButton(
                    label: '重试',
                    onPressed: () => setState(
                      () => metadata = ref
                          .read(codegenProvider.notifier)
                          .bootstrapMetadata(),
                    ),
                  ),
                ],
              );
            }
            if (value.connectionState != ConnectionState.done) {
              return const LinearProgressIndicator();
            }
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              children: [
                for (final preset in state.builtinPresets)
                  MkBadge(label: preset.id),
              ],
            );
          },
        ),
      ],
    );
  }
}

class _WorkspaceSection extends StatelessWidget {
  const _WorkspaceSection({
    required this.title,
    required this.caption,
    required this.children,
  });
  final String title, caption;
  final List<Widget> children;
  @override
  Widget build(BuildContext context) => ListView(
    padding: const EdgeInsets.symmetric(horizontal: 32, vertical: 28),
    children: [
      Text(title, style: Theme.of(context).textTheme.headlineMedium),
      const SizedBox(height: 6),
      Text(caption, style: TextStyle(color: context.mkTokens.textMuted)),
      const SizedBox(height: 24),
      MkSurfaceCard(
        padding: const EdgeInsets.all(20),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            for (final (index, child) in children.indexed) ...[
              if (index > 0) const SizedBox(height: 14),
              child,
            ],
          ],
        ),
      ),
    ],
  );
}
