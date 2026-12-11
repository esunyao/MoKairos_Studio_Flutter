part of 'left_sidebar.dart';

class _Frames extends ConsumerWidget {
  const _Frames({required this.doc});
  final MkuiDocument doc;

  Future<void> rename(BuildContext context, WidgetRef ref) async {
    var name = doc.name;
    final result = await showMkDialog<String>(
      context,
      builder: (dialog) {
        void save() {
          if (name.trim().isNotEmpty) Navigator.pop(dialog, name.trim());
        }

        return MkDialogFrame(
          title: '修改工程名称',
          actions: [
            MkButton(
              label: '取消',
              variant: MkButtonVariant.ghost,
              onPressed: () => Navigator.pop(dialog),
            ),
            MkButton(label: '确定', onPressed: save),
          ],
          child: TextFormField(
            initialValue: name,
            autofocus: true,
            decoration: const InputDecoration(labelText: '工程名'),
            onChanged: (v) => name = v,
            onFieldSubmitted: (_) => save(),
          ),
        );
      },
    );
    if (context.mounted && result != null && result != doc.name) {
      ref.read(documentProvider.notifier).updateMeta(name: result);
    }
  }

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = ref.read(documentProvider.notifier);
    final ui = ref.read(editorUiProvider.notifier);
    return ListView(
      children: [
        _CreateRow('新建画面', MkIcons.newFile, (name) {
          actions.addFrame(name);
          ui.clearSelection();
        }),
        for (final frame in doc.frames)
          Material(
            color: frame.id == doc.activeFrameId
                ? context.colorScheme.secondaryContainer
                : Colors.transparent,
            child: Row(
              children: [
                Expanded(
                  child: InkWell(
                    onTap: () {
                      if (frame.id != doc.activeFrameId) {
                        actions.setActiveFrame(frame.id);
                        ui.clearSelection();
                      }
                    },
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          frame.name,
                          maxLines: 1,
                          overflow: TextOverflow.ellipsis,
                        ),
                        Text(
                          '${frame.graphics.length} 个图元 · ${frame.groups.length} 个分组',
                          style: Theme.of(context).textTheme.bodySmall,
                        ),
                      ],
                    ),
                  ),
                ),
                _ActionIcon('复制画面', MkIcons.duplicate, () {
                  actions.duplicateFrame(frame.id);
                  ui.clearSelection();
                }),
                _ActionIcon(
                  '删除画面',
                  MkIcons.delete,
                  doc.frames.length == 1
                      ? null
                      : () {
                          actions.deleteFrame(frame.id);
                          if (frame.id == doc.activeFrameId) {
                            ui.clearSelection();
                          }
                        },
                ),
              ],
            ),
          ),
        const Divider(),
        Row(
          children: [
            Expanded(child: Text(doc.name, overflow: TextOverflow.ellipsis)),
            _ActionIcon('修改工程名称', MkIcons.editor, () => rename(context, ref)),
          ],
        ),
        MkButton(
          label: '导出 .rmui',
          variant: MkButtonVariant.ghost,
          onPressed: () =>
              ref.read(projectCoordinatorProvider).exportCurrentAsRmui(context),
        ),
        MkButton(
          label: '导出 JSON',
          variant: MkButtonVariant.ghost,
          onPressed: () =>
              ref.read(projectCoordinatorProvider).exportCurrentAsJson(context),
        ),
      ],
    );
  }
}
