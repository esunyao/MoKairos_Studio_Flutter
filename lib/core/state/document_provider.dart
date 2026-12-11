/// 主线读取 documentProvider 的 doc、canUndo、canRedo。
/// 打开用 loadDocument(MkuiDocument)，回滚用 replaceDocumentFromVersion(MkuiDocument)。
/// 修改用 updateMeta({name, description, robotRole})、setActiveFrame(String)、addGraphic(GraphicKind)。
/// 编辑器阵营为 TeamSide。代码包接口为 loadFromArchive、toBundle、markSaved。
library;

import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';

import 'project_provider.dart';

part 'document_graphics.dart';

const maxHistorySteps = 80;

enum GroupProperty { visible, locked, collapsed }

@immutable
class DocumentState {
  DocumentState({
    required this.doc,
    List<MkuiDocument> past = const [],
    List<MkuiDocument> future = const [],
  }) : past = List.unmodifiable(past),
       future = List.unmodifiable(future);
  final MkuiDocument doc;
  final List<MkuiDocument> past, future;
  bool get canUndo => past.isNotEmpty;
  bool get canRedo => future.isNotEmpty;
  MkuiFrame? get activeFrame =>
      doc.frames.where((f) => f.id == doc.activeFrameId).firstOrNull ??
      doc.frames.firstOrNull;
  DocumentState copyWith({
    MkuiDocument? doc,
    List<MkuiDocument>? past,
    List<MkuiDocument>? future,
  }) => DocumentState(
    doc: doc ?? this.doc,
    past: past ?? this.past,
    future: future ?? this.future,
  );
}

final documentProvider = NotifierProvider<DocumentNotifier, DocumentState>(
  DocumentNotifier.new,
);

/// 每次持久化编辑记录一个可撤销步骤，替换工程时重新建立历史基线。
class DocumentNotifier extends Notifier<DocumentState> {
  @override
  DocumentState build() =>
      DocumentState(doc: createDocumentFromTemplate(StarterTemplateId.blank));
  MkuiDocument get _doc => state.doc;
  MkuiFrame get _frame => state.activeFrame ?? (throw StateError('当前文档没有画面'));

  void loadDocument(MkuiDocument doc) => state = DocumentState(doc: doc);
  void _publish(DocumentState next) {
    state = next;
    ref.read(projectProvider.notifier).markDirty();
  }

  void _commit(MkuiDocument doc, {bool touch = true}) {
    if (doc == _doc) return;
    final past = state.past;
    _publish(
      DocumentState(
        doc: touch
            ? doc.copyWith(updatedAt: DateTime.now().toUtc().toIso8601String())
            : doc,
        past: [...past.skip(past.length == maxHistorySteps ? 1 : 0), _doc],
      ),
    );
  }

  void replaceDocumentFromVersion(MkuiDocument doc) =>
      _commit(doc, touch: false);
  void updateMeta({
    String? name,
    String? description,
    RobotRole2027? robotRole,
  }) => _commit(
    _doc.copyWith(name: name, description: description, robotRole: robotRole),
  );
  void undo() {
    if (!state.canUndo) return;
    _publish(
      state.copyWith(
        doc: state.past.last,
        past: state.past.sublist(0, state.past.length - 1),
        future: [_doc, ...state.future],
      ),
    );
  }

  void redo() {
    if (!state.canRedo) return;
    _publish(
      state.copyWith(
        doc: state.future.first,
        past: [...state.past, _doc],
        future: state.future.sublist(1),
      ),
    );
  }

  void setActiveFrame(String frameId) {
    if (_doc.frames.any((frame) => frame.id == frameId)) {
      _commit(_doc.copyWith(activeFrameId: frameId));
    }
  }

  void _replaceFrame(MkuiFrame frame) => _commit(
    _doc.copyWith(
      frames: [for (final f in _doc.frames) f.id == frame.id ? frame : f],
    ),
  );
  String _appendFrame(MkuiFrame frame) {
    _commit(
      _doc.copyWith(activeFrameId: frame.id, frames: [..._doc.frames, frame]),
    );
    return frame.id;
  }

  MkuiGroup _newGroup(String name) =>
      MkuiGroup(id: createStableId('grp'), name: name);
  String addFrame(String name) => _appendFrame(
    MkuiFrame(
      id: createStableId('frm'),
      name: name.trim().isEmpty
          ? 'Frame_${_doc.frames.length + 1}'
          : name.trim(),
      groups: [_newGroup('Default')],
    ),
  );
  String? duplicateFrame(String frameId, [String newName = '']) {
    final source = _doc.frames.where((f) => f.id == frameId).firstOrNull;
    if (source == null) return null;
    final groups = {
      for (final g in source.groups)
        g.id: g.copyWith(id: createStableId('grp')),
    };
    final fallback = groups.values.firstOrNull ?? _newGroup('Default');
    return _appendFrame(
      source.copyWith(
        id: createStableId('frm'),
        name: newName.trim().isEmpty ? '${source.name}_copy' : newName.trim(),
        groups: groups.isEmpty ? [fallback] : groups.values.toList(),
        graphics: [
          for (final g in source.graphics)
            g.copyWith(
              id: createStableId('g'),
              groupId: (groups[g.groupId] ?? fallback).id,
            ),
        ],
      ),
    );
  }

  void renameFrame(String frameId, String name) {
    final frame = _doc.frames.where((f) => f.id == frameId).firstOrNull;
    if (frame != null && name.trim().isNotEmpty) {
      _replaceFrame(frame.copyWith(name: name.trim()));
    }
  }

  void deleteFrame(String frameId) {
    if (_doc.frames.length <= 1) return;
    final remaining = _doc.frames
        .where((frame) => frame.id != frameId)
        .toList();
    _commit(
      _doc.copyWith(
        frames: remaining,
        activeFrameId: _doc.activeFrameId == frameId
            ? remaining.first.id
            : _doc.activeFrameId,
      ),
    );
  }

  String addGroup(String name) {
    final group = _newGroup(name.trim().isEmpty ? 'New_Group' : name.trim());
    _replaceFrame(_frame.copyWith(groups: [..._frame.groups, group]));
    return group.id;
  }

  void _editGroup(String id, MkuiGroup Function(MkuiGroup) edit) =>
      _replaceFrame(
        _frame.copyWith(
          groups: [for (final g in _frame.groups) g.id == id ? edit(g) : g],
        ),
      );
  void renameGroup(String groupId, String name) {
    if (name.trim().isNotEmpty) {
      _editGroup(groupId, (g) => g.copyWith(name: name.trim()));
    }
  }

  void toggleGroupProp(String groupId, GroupProperty property) => _editGroup(
    groupId,
    (g) => switch (property) {
      GroupProperty.visible => g.copyWith(visible: !g.visible),
      GroupProperty.locked => g.copyWith(locked: !g.locked),
      GroupProperty.collapsed => g.copyWith(collapsed: !g.collapsed),
    },
  );
  void deleteGroup(String groupId) {
    final groups = _frame.groups.where((g) => g.id != groupId).toList();
    if (groups.isEmpty || groups.length == _frame.groups.length) return;
    _replaceFrame(
      _frame.copyWith(
        groups: groups,
        graphics: [
          for (final g in _frame.graphics)
            g.groupId == groupId ? g.copyWith(groupId: groups.first.id) : g,
        ],
      ),
    );
  }

  MkuiGraphic addGraphic(
    GraphicKind kind, {
    int? rmX,
    int? rmY,
    int? endRmX,
    int? endRmY,
    String? groupId,
  }) {
    final frame = _frame;
    final groups = frame.groups.isEmpty ? [_newGroup('Default')] : frame.groups;
    if (groupId != null && !groups.any((g) => g.id == groupId)) {
      throw ArgumentError.value(groupId, 'groupId');
    }
    final graphic = _createGraphic(
      kind,
      allocateFigureName(frame.graphics.map((g) => g.figureName)),
      groupId ?? groups.first.id,
      rmX ?? 960,
      rmY ?? 540,
      endRmX,
      endRmY,
    );
    _replaceFrame(
      frame.copyWith(groups: groups, graphics: [...frame.graphics, graphic]),
    );
    return graphic;
  }

  void updateGraphic(String id, MkuiGraphic Function(MkuiGraphic) edit) =>
      updateGraphicsBatch([id], edit);
  void updateGraphicsBatch(
    Iterable<String> graphicIds,
    MkuiGraphic Function(MkuiGraphic) edit,
  ) {
    final ids = graphicIds.toSet();
    if (!_frame.graphics.any((g) => ids.contains(g.id))) return;
    final names = _frame.graphics
        .where((g) => !ids.contains(g.id))
        .map((g) => g.figureName)
        .toSet();
    MkuiGraphic apply(MkuiGraphic previous) {
      if (!ids.contains(previous.id)) return previous;
      final g = normalizeGraphic(edit(previous)).copyWith(id: previous.id);
      if (!isValidFigureName(g.figureName) || !names.add(g.figureName)) {
        throw ArgumentError.value(g.figureName, 'figureName');
      }
      if (!_frame.groups.any((group) => group.id == g.groupId)) {
        throw ArgumentError.value(g.groupId, 'groupId');
      }
      if (g is TextGraphic &&
          getUtf8ByteLength(g.text) > RmProtocolLimits.maxTextUtf8Bytes) {
        throw ArgumentError('协议文本最多 30 个 UTF-8 字节');
      }
      return g;
    }

    _replaceFrame(
      _frame.copyWith(graphics: _frame.graphics.map(apply).toList()),
    );
  }

  void deleteGraphics(Iterable<String> graphicIds) {
    final ids = graphicIds.toSet();
    _replaceFrame(
      _frame.copyWith(
        graphics: _frame.graphics.where((g) => !ids.contains(g.id)).toList(),
      ),
    );
  }

  List<MkuiGraphic> duplicateGraphics(Iterable<String> graphicIds) {
    final ids = graphicIds.toSet();
    final names = _frame.graphics.map((g) => g.figureName).toSet();
    final copies = <MkuiGraphic>[];
    for (final g in _frame.graphics.where((g) => ids.contains(g.id))) {
      final name = allocateFigureName(names);
      names.add(name);
      copies.add(
        translateGraphicRm(g, 24, -24).copyWith(
          id: createStableId('g'),
          figureName: name,
          displayName: '${g.displayName}_副本',
        ),
      );
    }
    _replaceFrame(_frame.copyWith(graphics: [..._frame.graphics, ...copies]));
    return copies;
  }

  void moveGraphicsDelta(Iterable<String> ids, int dxRm, int dyRm) =>
      updateGraphicsBatch(ids, (g) => translateGraphicRm(g, dxRm, dyRm));
  void alignGraphics(Iterable<String> graphicIds, AlignOperation operation) {
    final ids = graphicIds.toSet();
    final aligned = alignGraphicsRm(
      _frame.graphics.where((g) => ids.contains(g.id)).toList(),
      operation,
    );
    final byId = {for (final g in aligned) g.id: g};
    _replaceFrame(
      _frame.copyWith(
        graphics: [for (final g in _frame.graphics) byId[g.id] ?? g],
      ),
    );
  }

  /// 按联合包围盒整体居中，保留选中图元之间的相对位置。
  void alignGraphicsToCanvasCenter(Iterable<String> graphicIds) {
    final ids = graphicIds.toSet();
    final boxes = _frame.graphics
        .where((g) => ids.contains(g.id))
        .map(getGraphicRmBoundingBox)
        .toList();
    if (boxes.isEmpty) return;
    final left = boxes.map((box) => box.minX).reduce(math.min);
    final right = boxes.map((box) => box.maxX).reduce(math.max);
    final bottom = boxes.map((box) => box.minY).reduce(math.min);
    final top = boxes.map((box) => box.maxY).reduce(math.max);
    final dx = rmCanvasWidth ~/ 2 - ((left + right) / 2).round();
    final dy = rmCanvasHeight ~/ 2 - ((bottom + top) / 2).round();
    if (dx == 0 && dy == 0) return;
    _replaceFrame(
      _frame.copyWith(
        graphics: [
          for (final g in _frame.graphics)
            ids.contains(g.id) ? translateGraphicRm(g, dx, dy) : g,
        ],
      ),
    );
  }

  /// 剪贴板保存图元快照；原件删除或切换画面后仍可整批粘贴。
  List<MkuiGraphic> pasteGraphics(List<MkuiGraphic> items) {
    if (items.isEmpty) return const [];
    final frame = _frame;
    final groups = frame.groups.isEmpty ? [_newGroup('Default')] : frame.groups;
    final groupIds = groups.map((group) => group.id).toSet();
    final names = frame.graphics.map((g) => g.figureName).toSet();
    final ids = {
      for (final f in _doc.frames)
        for (final g in f.graphics) g.id,
      for (final item in items) item.id,
    };
    final copies = <MkuiGraphic>[];
    for (final item in items) {
      var id = createStableId('g');
      while (!ids.add(id)) {
        id = createStableId('g');
      }
      final name = allocateFigureName(names);
      names.add(name);
      copies.add(
        translateGraphicRm(item, 24, -24).copyWith(
          id: id,
          figureName: name,
          groupId: groupIds.contains(item.groupId)
              ? item.groupId
              : groups.first.id,
          displayName: '${item.displayName}_副本',
        ),
      );
    }
    _replaceFrame(
      frame.copyWith(groups: groups, graphics: [...frame.graphics, ...copies]),
    );
    return copies;
  }
}
