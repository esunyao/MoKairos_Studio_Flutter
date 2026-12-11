part of 'left_sidebar.dart';

class _Layers extends ConsumerWidget {
  const _Layers({required this.frame});
  final MkuiFrame frame;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final doc = ref.read(documentProvider.notifier);
    final team = ref.watch(editorUiProvider.select((s) => s.previewTeam));
    final members = <String, List<MkuiGraphic>>{};
    for (final g in frame.graphics) {
      (members[g.groupId] ??= []).add(g);
    }
    return ListView(
      children: [
        _CreateRow('新建分组', MkIcons.folderPlus, doc.addGroup),
        for (final group in frame.groups) ...[
          Builder(
            builder: (context) {
              void fold() =>
                  doc.toggleGroupProp(group.id, GroupProperty.collapsed);
              void toggle() =>
                  doc.toggleGroupProp(group.id, GroupProperty.visible);
              final remove = frame.groups.length > 1
                  ? () => doc.deleteGroup(group.id)
                  : null;
              final visibility = group.visible ? '隐藏整组' : '显示整组';
              return MkContextMenuRegion(
                items: [
                  MkPopupMenuItem(
                    label: group.collapsed ? '展开分组' : '折叠分组',
                    onPressed: fold,
                  ),
                  MkPopupMenuItem(label: visibility, onPressed: toggle),
                  MkPopupMenuItem(
                    label: '删除分组',
                    danger: true,
                    disabled: remove == null,
                    onPressed: remove,
                  ),
                ],
                child: Row(
                  children: [
                    Expanded(
                      child: InkWell(
                        onTap: fold,
                        child: Row(
                          children: [
                            Icon(
                              group.collapsed
                                  ? MkIcons.chevronRight
                                  : MkIcons.chevronDown,
                              size: 16,
                            ),
                            Expanded(
                              child: Text(
                                group.name,
                                maxLines: 1,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ],
                        ),
                      ),
                    ),
                    _ActionIcon(
                      visibility,
                      group.visible ? MkIcons.visible : MkIcons.hidden,
                      toggle,
                    ),
                    _ActionIcon('删除分组', MkIcons.delete, remove),
                  ],
                ),
              );
            },
          ),
          if (!group.collapsed)
            for (final graphic in members[group.id] ?? const <MkuiGraphic>[])
              _GraphicRow(
                key: ValueKey(graphic.id),
                graphic: graphic,
                team: team,
              ),
        ],
      ],
    );
  }
}

class _GraphicRow extends ConsumerWidget {
  const _GraphicRow({super.key, required this.graphic, required this.team});
  final MkuiGraphic graphic;
  final TeamSide team;
  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final g = graphic;
    final selected = ref.watch(
      editorUiProvider.select((s) => s.selectedIds.contains(g.id)),
    );
    final actions = EditorActions(ref);
    final ui = actions.ui;
    void visibility() => actions.document.updateGraphic(
      g.id,
      (v) => v.copyWith(visible: !v.visible),
    );
    void lock() => actions.document.updateGraphic(
      g.id,
      (v) => v.copyWith(locked: !v.locked),
    );
    final showLabel = g.visible ? '隐藏图元' : '显示图元';
    final lockLabel = g.locked ? '解锁图元' : '锁定图元';
    final color = Color(
      0xff000000 |
          int.parse(getProtocolColorHex(g.color, team).substring(1), radix: 16),
    );
    return MkContextMenuRegion(
      onBeforeOpen: (_) => ui.setSelectedIds([g.id]),
      items: [
        MkPopupMenuItem(label: '复制图元', onPressed: () => actions.copy(context)),
        MkPopupMenuItem(label: '再制图元', onPressed: actions.duplicate),
        MkPopupMenuItem(label: showLabel, onPressed: visibility),
        MkPopupMenuItem(label: lockLabel, onPressed: lock),
        MkPopupMenuItem(label: '删除图元', danger: true, onPressed: actions.delete),
      ],
      child: Material(
        color: selected
            ? context.colorScheme.secondaryContainer
            : Colors.transparent,
        child: InkWell(
          onTap: () {
            if (HardwareKeyboard.instance.isShiftPressed) {
              ui.toggleSelection(g.id);
            } else {
              ui.setSelectedIds([g.id]);
            }
          },
          child: Padding(
            padding: const EdgeInsets.only(left: 12),
            child: Row(
              children: [
                DecoratedBox(
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    color: color,
                  ),
                  child: const SizedBox.square(dimension: 8),
                ),
                const SizedBox(width: 6),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        g.displayName,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                      Text(
                        '${g.figureName}·L${g.layer}',
                        style: MkTypography.mono(fontSize: 11),
                      ),
                    ],
                  ),
                ),
                _ActionIcon(
                  showLabel,
                  g.visible ? MkIcons.visible : MkIcons.hidden,
                  visibility,
                ),
                _ActionIcon(
                  lockLabel,
                  g.locked ? MkIcons.lock : MkIcons.unlock,
                  lock,
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
