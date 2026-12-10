import 'dart:math' as math;

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/state/document_provider.dart';
import '../../core/state/project_provider.dart';
import '../../core/state/shell_ui_provider.dart';
import '../../core/state/versioning_provider.dart';
import 'version_diff.dart';

/// Shell 在顶栏下方按需挂载；退场完成后再通知 Shell 移除。
class VersionDrawer extends ConsumerStatefulWidget {
  const VersionDrawer({super.key});
  @override
  ConsumerState<VersionDrawer> createState() => _VersionDrawerState();
}

class _VersionDrawerState extends ConsumerState<VersionDrawer>
    with SingleTickerProviderStateMixin {
  late final _motion = AnimationController(vsync: this);
  static final _spring = SpringCurve(
    const SpringDescription(mass: 1, stiffness: 400, damping: 34),
    seconds: .38,
  );
  final _tag = TextEditingController();
  final _message = TextEditingController();
  bool _protect = true;
  bool _closing = false;
  bool _started = false;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _motion.duration = context.motionDuration(
      const Duration(milliseconds: 380),
    );
    if (!_started) {
      _started = true;
      _motion.forward();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted &&
            ref.read(projectProvider).hasOpenProject &&
            !ref.read(versioningProvider).isBusy) {
          _run(
            () => ref.read(versioningProvider.notifier).refreshFromArchive(),
          );
        }
      });
    }
  }

  @override
  void dispose() {
    _motion.dispose();
    _message.dispose();
    _tag.dispose();
    super.dispose();
  }

  Future<void> _close() async {
    if (_closing) return;
    _closing = true;
    await _motion.reverse();
    if (mounted) ref.read(shellUiProvider.notifier).setVersionDrawerOpen(false);
  }

  Future<void> _run(Future<void> Function() action) async {
    try {
      await action();
    } catch (error) {
      if (mounted) {
        MkToast.error(context, title: '版本操作失败', description: error.toString());
      }
    }
  }

  Future<void> _commit() => _run(() async {
    await ref
        .read(versioningProvider.notifier)
        .commitSnapshot(message: _message.text, versionTag: _tag.text);
    if (!mounted) return;
    _message.clear();
    _tag.clear();
    MkToast.success(context, title: '已提交版本快照');
  });

  Future<void> _rollback() => _run(() async {
    await ref.read(versioningProvider.notifier).rollback(protect: _protect);
    if (mounted) {
      MkToast.success(
        context,
        title: '已回滚到选定版本',
        description: '可使用 Ctrl+Z 撤销回滚',
      );
    }
  });

  Future<void> _export(String id) => _run(() async {
    final saved = await ref
        .read(versioningProvider.notifier)
        .exportSnapshotAsMkui(id);
    if (saved && mounted) MkToast.success(context, title: '已导出历史版本 .mkui');
  });

  @override
  Widget build(BuildContext context) {
    final versions = ref.watch(versioningProvider);
    final project = ref.watch(projectProvider);
    final web = ref.watch(versionWebProvider);
    final draft = !web && project.filePath == null;
    final enabled = project.hasOpenProject && !versions.isBusy;
    final offset = Tween(
      begin: const Offset(1, 0),
      end: Offset.zero,
    ).chain(CurveTween(curve: _spring)).animate(_motion);
    return CallbackShortcuts(
      bindings: {const SingleActivator(LogicalKeyboardKey.escape): _close},
      child: FocusScope(
        autofocus: true,
        child: LayoutBuilder(
          builder: (context, bounds) => Stack(
            fit: StackFit.expand,
            children: [
              FadeTransition(
                opacity: _motion,
                child: ModalBarrier(
                  color: context.colorScheme.scrim.withValues(alpha: .38),
                  dismissible: true,
                  onDismiss: _close,
                  semanticsLabel: '关闭版本抽屉',
                ),
              ),
              Align(
                alignment: Alignment.centerRight,
                child: SlideTransition(
                  position: offset,
                  child: SizedBox(
                    width: math.min(430, bounds.maxWidth * .94),
                    height: bounds.maxHeight,
                    child: ElevatedSurfaceTheme(
                      child: Builder(
                        builder: (ctx) =>
                            _panel(ctx, versions, web, draft, enabled),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _panel(
    BuildContext context,
    VersioningState versions,
    bool web,
    bool draft,
    bool enabled,
  ) {
    final commits = versions.index.commits;
    return MkGlassPanel(
      style: LiquidGlassStyle.menu(context.colorScheme),
      radius: 0,
      child: Material(
        type: MaterialType.transparency,
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 8, 8, 8),
              child: Row(
                children: [
                  const Icon(MkIcons.versionHistory, size: 18),
                  const SizedBox(width: 8),
                  const Expanded(child: Text('工程版本控制')),
                  MkBadge(
                    label: '${commits.length} 提交',
                    tone: MkBadgeTone.primary,
                  ),
                  MkIconButton(
                    icon: MkIcons.close,
                    tooltip: '关闭版本抽屉',
                    onPressed: _close,
                  ),
                ],
              ),
            ),
            const Divider(height: 1),
            Expanded(
              child: ListView.builder(
                padding: const EdgeInsets.all(16),
                itemCount: 1 + math.max(1, commits.length),
                itemBuilder: (_, index) {
                  if (index == 0) return _form(enabled, web, draft);
                  if (commits.isEmpty) {
                    return const Center(child: Text('尚未创建版本快照'));
                  }
                  final entry = commits[commits.length - index];
                  return _historyRow(entry, versions, enabled, draft);
                },
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _form(bool enabled, bool web, bool draft) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Wrap(
        spacing: 8,
        runSpacing: 4,
        crossAxisAlignment: WrapCrossAlignment.center,
        children: [
          const Text('提交新快照'),
          if (draft) const MkBadge(label: '草稿暂存', tone: MkBadgeTone.warn),
          if (web) const MkBadge(label: 'Web 内存归档', tone: MkBadgeTone.primary),
        ],
      ),
      const SizedBox(height: 10),
      Row(
        children: [
          SizedBox(
            width: 100,
            child: TextField(
              controller: _tag,
              enabled: enabled,
              decoration: const InputDecoration(
                labelText: '版本标签',
                hintText: 'v1.2',
              ),
            ),
          ),
          const SizedBox(width: 8),
          Expanded(
            child: TextField(
              controller: _message,
              enabled: enabled,
              decoration: const InputDecoration(labelText: '提交说明'),
              onSubmitted: (_) => _commit(),
            ),
          ),
        ],
      ),
      const SizedBox(height: 8),
      MkButton(label: '提交当前画布为版本快照', onPressed: enabled ? _commit : null),
      const SizedBox(height: 20),
    ],
  );

  Widget _historyRow(
    VersionCommitEntry entry,
    VersioningState versions,
    bool enabled,
    bool draft,
  ) {
    final selected = entry.commitId == versions.selectedCompareCommitId;
    final comparison = versions.compareDocument;
    void toggle() => _run(
      () => ref
          .read(versioningProvider.notifier)
          .selectCompareCommit(selected ? null : entry.commitId),
    );
    return Padding(
      key: ValueKey(entry.commitId),
      padding: const EdgeInsets.only(bottom: 8),
      child: MkSurfaceCard(
        padding: const EdgeInsets.all(10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            InkWell(
              onTap: enabled ? toggle : null,
              child: _CommitSummary(
                entry: entry,
                head: entry.commitId == versions.index.headCommitId,
              ),
            ),
            if (selected && comparison != null) ...[
              const Divider(),
              _LiveComparison(base: comparison),
              CheckboxListTile(
                contentPadding: EdgeInsets.zero,
                value: _protect,
                title: const Text('回滚前先为当前工作区自动创建保护快照'),
                onChanged: enabled
                    ? (value) => setState(() => _protect = value ?? true)
                    : null,
              ),
              Wrap(
                spacing: 8,
                runSpacing: 4,
                children: [
                  MkButton(
                    label: '回滚到此版本',
                    icon: MkIcons.undo,
                    variant: MkButtonVariant.secondary,
                    onPressed: enabled ? _rollback : null,
                  ),
                  MkButton(
                    label: '导出 .mkui',
                    icon: MkIcons.exportFile,
                    variant: MkButtonVariant.secondary,
                    onPressed: enabled && !draft
                        ? () => _export(entry.commitId)
                        : null,
                  ),
                ],
              ),
              if (draft) const Text('请先保存 .mkui 工程，再导出历史版本'),
            ],
          ],
        ),
      ),
    );
  }
}

class _CommitSummary extends StatelessWidget {
  const _CommitSummary({required this.entry, required this.head});
  final VersionCommitEntry entry;
  final bool head;

  @override
  Widget build(BuildContext context) {
    final date = DateTime.tryParse(entry.createdAt)?.toLocal();
    final stamp = date == null
        ? entry.createdAt
        : date.toString().split('.').first;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Wrap(
          spacing: 6,
          runSpacing: 4,
          crossAxisAlignment: WrapCrossAlignment.center,
          children: [
            if (entry.versionTag != null) MkBadge(label: entry.versionTag!),
            if (head) const MkBadge(label: 'HEAD', tone: MkBadgeTone.primary),
            Text(
              entry.sha256.substring(0, math.min(7, entry.sha256.length)),
              style: MkTypography.mono(),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(entry.message, style: Theme.of(context).textTheme.titleSmall),
        Text(
          '${entry.author} · $stamp',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        Text('${entry.frameCount} 画面 / ${entry.graphicCount} 图元'),
      ],
    );
  }
}

class _LiveComparison extends ConsumerWidget {
  const _LiveComparison({required this.base});
  final MkuiDocument base;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.watch(documentProvider.select((s) => s.doc));
    return VersionDiff(diff: computeDocumentDiff(base, doc));
  }
}
