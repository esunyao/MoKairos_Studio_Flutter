import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/state/document_provider.dart';
import '../../core/state/editor_ui_provider.dart';

/// 快捷键和菜单共用文档动作，剪贴板保存图元快照，可跨画面粘贴。
class EditorActions {
  EditorActions(this.ref);
  final WidgetRef ref;
  DocumentNotifier get document => ref.read(documentProvider.notifier);
  EditorUiNotifier get ui => ref.read(editorUiProvider.notifier);
  EditorUiState get state => ref.read(editorUiProvider);
  List<MkuiGraphic> get graphics =>
      ref.read(documentProvider).activeFrame?.graphics ?? const [];
  List<MkuiGraphic> get selection {
    final ids = state.selectedIds;
    return graphics.where((g) => ids.contains(g.id)).toList();
  }

  /// 快捷键在当前画面内同时尊重分组锁和图元锁。
  Iterable<String> unlockedIds({bool selectedOnly = false}) {
    final frame = ref.read(documentProvider).activeFrame;
    if (frame == null) return const [];
    final lockedGroups = {
      for (final group in frame.groups)
        if (group.locked) group.id,
    };
    final selected = state.selectedIds;
    return frame.graphics
        .where(
          (g) =>
              !g.locked &&
              !lockedGroups.contains(g.groupId) &&
              (!selectedOnly || selected.contains(g.id)),
        )
        .map((g) => g.id);
  }

  void returnToSelectionTool() {
    ui.setActiveTool(CanvasTool.select);
    ui.clearSelection();
  }

  void copy(BuildContext context) {
    final selected = selection;
    if (selected.isEmpty) return;
    ui.setClipboard(selected);
    MkToast.info(context, title: '已复制 ${selected.length} 个图元');
  }

  void paste() {
    final items = state.clipboard;
    if (items.isEmpty) return;
    ui.setSelectedIds(document.pasteGraphics(items).map((g) => g.id));
  }

  void duplicate() {
    final ids = selection.map((g) => g.id).toList();
    if (ids.isEmpty) return;
    ui.setSelectedIds(document.duplicateGraphics(ids).map((g) => g.id));
  }

  void delete() {
    final ids = selection.map((g) => g.id).toList();
    if (ids.isEmpty) return;
    document.deleteGraphics(ids);
    ui.clearSelection();
  }

  void insert(GraphicKind kind, RmPoint start, [RmPoint? end]) {
    final graphic = document.addGraphic(
      kind,
      rmX: start.x,
      rmY: start.y,
      endRmX: end?.x,
      endRmY: end?.y,
    );
    ui.setSelectedIds([graphic.id]);
    ui.setActiveTool(CanvasTool.select);
  }
}
