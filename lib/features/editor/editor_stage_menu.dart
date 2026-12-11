import 'package:flutter/widgets.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/canvas/protocol_canvas_viewport.dart';
import 'editor_actions.dart';

/// 菜单打开前舞台已经更新选区；操作作用于右键命中的选区。
List<MkPopupEntry> editorStageMenu({
  required BuildContext context,
  required EditorActions actions,
  required ProtocolCanvasViewportController controller,
  required RmPoint point,
  required bool hitGraphic,
}) {
  final state = actions.state;
  if (!hitGraphic) {
    return [
      MkPopupMenuItem(
        label: '在此处插入图元 (${point.x}, ${point.y})',
        icon: MkIcons.add,
        subItems: [
          for (final kind in GraphicKind.values)
            MkPopupMenuItem(
              label: kind.meta.label,
              shortcut: '${kind.protocolCode + 1}',
              onPressed: () => actions.insert(kind, point),
            ),
        ],
      ),
      MkPopupMenuItem(
        label: '粘贴图元',
        shortcut: 'Ctrl+V',
        disabled: state.clipboard.isEmpty,
        onPressed: actions.paste,
      ),
      const MkPopupDivider(),
      MkPopupMenuItem(
        label: '适应视口',
        shortcut: 'Ctrl+0',
        onPressed: controller.fit,
      ),
      MkPopupMenuItem(
        label: '缩放到 100%',
        shortcut: 'Ctrl+1',
        onPressed: controller.zoom100,
      ),
      const MkPopupDivider(),
      MkPopupMenuItem(
        label: state.showGrid ? '隐藏点阵网格' : '显示点阵网格',
        shortcut: 'G',
        onPressed: actions.ui.toggleGrid,
      ),
      MkPopupMenuItem(
        label: state.showBackground ? '隐藏官方底图' : '显示官方底图',
        shortcut: 'B',
        onPressed: actions.ui.toggleBackground,
      ),
    ];
  }

  final selected = actions.selection;
  final ids = selected.map((g) => g.id).toList();
  final allLocked = selected.every((g) => g.locked);
  final doc = actions.document;
  MkPopupMenuItem layer(String label, int Function(int) next) =>
      MkPopupMenuItem(
        label: label,
        disabled: selected.every((g) => next(g.layer) == g.layer),
        onPressed: () => doc.updateGraphicsBatch(
          ids,
          (g) => g.copyWith(layer: next(g.layer)),
        ),
      );
  return [
    MkPopupMenuItem(
      label: '复制',
      shortcut: 'Ctrl+C',
      onPressed: () => actions.copy(context),
    ),
    MkPopupMenuItem(
      label: '再制图元',
      shortcut: 'Ctrl+D',
      onPressed: actions.duplicate,
    ),
    const MkPopupDivider(),
    layer('图层上移一层', (n) => (n + 1).clamp(0, 9)),
    layer('图层下移一层', (n) => (n - 1).clamp(0, 9)),
    layer('置顶到 L9', (_) => 9),
    layer('置底到 L0', (_) => 0),
    MkPopupMenuItem(
      label: '对齐到画布中心',
      onPressed: () => doc.alignGraphicsToCanvasCenter(ids),
    ),
    const MkPopupDivider(),
    MkPopupMenuItem(
      label: allLocked ? '解锁图元' : '锁定图元',
      onPressed: () =>
          doc.updateGraphicsBatch(ids, (g) => g.copyWith(locked: !allLocked)),
    ),
    MkPopupMenuItem(
      label: '隐藏图元',
      onPressed: () {
        doc.updateGraphicsBatch(ids, (g) => g.copyWith(visible: false));
        actions.ui.clearSelection();
      },
    ),
    const MkPopupDivider(),
    MkPopupMenuItem(
      label: '删除',
      shortcut: 'Delete',
      danger: true,
      onPressed: actions.delete,
    ),
  ];
}
