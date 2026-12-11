/// Shell 用 previewTeam 读预览阵营，用 setPreviewTeam(TeamSide) 切换。
library;

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';

enum CanvasTool {
  select,
  pan,
  line(GraphicKind.line),
  rect(GraphicKind.rect),
  circle(GraphicKind.circle),
  ellipse(GraphicKind.ellipse),
  arc(GraphicKind.arc),
  float(GraphicKind.float),
  intValue(GraphicKind.intValue),
  text(GraphicKind.text);

  const CanvasTool([this.kind]);
  final GraphicKind? kind;
}

const _allLayers = {0, 1, 2, 3, 4, 5, 6, 7, 8, 9};

@immutable
class EditorUiState {
  EditorUiState({
    this.activeTool = CanvasTool.select,
    Set<String> selectedIds = const {},
    List<MkuiGraphic> clipboard = const [],
    Set<int> visibleLayers = _allLayers,
    this.isolatedLayer,
    this.previewTeam = TeamSide.red,
    this.showGrid = true,
    this.showBackground = true,
    this.backgroundOpacity = 0.9,
    this.customBackgroundBytes,
    this.scale = 0.55,
    this.offsetX = 60,
    this.offsetY = 40,
    this.cursorRm,
  }) : selectedIds = Set.unmodifiable(selectedIds),
       clipboard = List.unmodifiable(clipboard),
       visibleLayers = Set.unmodifiable(visibleLayers);
  final CanvasTool activeTool;
  final Set<String> selectedIds;
  final List<MkuiGraphic> clipboard;
  final Set<int> visibleLayers;
  final int? isolatedLayer;
  final TeamSide previewTeam;
  final bool showGrid;
  final bool showBackground;
  final double backgroundOpacity;
  final Uint8List? customBackgroundBytes;
  final double scale;
  final double offsetX;
  final double offsetY;
  final RmPoint? cursorRm;
  EditorUiState copyWith({
    CanvasTool? activeTool,
    Set<String>? selectedIds,
    List<MkuiGraphic>? clipboard,
    Set<int>? visibleLayers,
    int? isolatedLayer,
    bool clearIsolatedLayer = false,
    TeamSide? previewTeam,
    bool? showGrid,
    bool? showBackground,
    double? backgroundOpacity,
    Uint8List? customBackgroundBytes,
    bool clearCustomBackground = false,
    double? scale,
    double? offsetX,
    double? offsetY,
    RmPoint? cursorRm,
    bool clearCursorRm = false,
  }) => EditorUiState(
    activeTool: activeTool ?? this.activeTool,
    selectedIds: selectedIds ?? this.selectedIds,
    clipboard: clipboard ?? this.clipboard,
    visibleLayers: visibleLayers ?? this.visibleLayers,
    isolatedLayer: clearIsolatedLayer
        ? null
        : isolatedLayer ?? this.isolatedLayer,
    previewTeam: previewTeam ?? this.previewTeam,
    showGrid: showGrid ?? this.showGrid,
    showBackground: showBackground ?? this.showBackground,
    backgroundOpacity: backgroundOpacity ?? this.backgroundOpacity,
    customBackgroundBytes: clearCustomBackground
        ? null
        : customBackgroundBytes ?? this.customBackgroundBytes,
    scale: scale ?? this.scale,
    offsetX: offsetX ?? this.offsetX,
    offsetY: offsetY ?? this.offsetY,
    cursorRm: clearCursorRm ? null : cursorRm ?? this.cursorRm,
  );
}

final editorUiProvider = NotifierProvider<EditorUiNotifier, EditorUiState>(
  EditorUiNotifier.new,
);

/// 视口、图层和选择均为编辑会话状态。
class EditorUiNotifier extends Notifier<EditorUiState> {
  @override
  EditorUiState build() => EditorUiState();
  void setActiveTool(CanvasTool tool) =>
      state = state.copyWith(activeTool: tool);
  void setSelectedIds(Iterable<String> ids) =>
      state = state.copyWith(selectedIds: ids.toSet());
  void toggleSelection(String id) {
    final selected = {...state.selectedIds};
    if (!selected.remove(id)) selected.add(id);
    setSelectedIds(selected);
  }

  void clearSelection() => setSelectedIds([]);
  void setClipboard(List<MkuiGraphic> items) =>
      state = state.copyWith(clipboard: items);

  void setVisibleLayers(Set<int> layers) {
    for (final layer in layers) {
      RangeError.checkValueInInterval(layer, 0, 9, 'layer');
    }
    state = state.copyWith(
      visibleLayers: layers,
      isolatedLayer: layers.length == 1 ? layers.single : null,
      clearIsolatedLayer: layers.length != 1,
    );
  }

  /// 导入时保留一份只读快照，平移、缩放等后续更新复用同一缓冲区。
  void setCustomBackgroundBytes(Uint8List? bytes) {
    state = state.copyWith(
      customBackgroundBytes: bytes == null
          ? null
          : Uint8List.fromList(bytes).asUnmodifiableView(),
      clearCustomBackground: bytes == null,
    );
  }

  void toggleLayerVisible(int layer) {
    RangeError.checkValueInInterval(layer, 0, 9, 'layer');
    final visible = {...state.visibleLayers};
    if (!visible.remove(layer)) visible.add(layer);
    state = state.copyWith(visibleLayers: visible, clearIsolatedLayer: true);
  }

  void isolateLayer(int? layer) {
    if (layer == null || layer == state.isolatedLayer) {
      state = state.copyWith(
        clearIsolatedLayer: true,
        visibleLayers: _allLayers,
      );
      return;
    }
    RangeError.checkValueInInterval(layer, 0, 9, 'layer');
    state = state.copyWith(isolatedLayer: layer, visibleLayers: {layer});
  }

  void setPreviewTeam(TeamSide team) =>
      state = state.copyWith(previewTeam: team);
  void toggleGrid() => state = state.copyWith(showGrid: !state.showGrid);
  void toggleBackground() =>
      state = state.copyWith(showBackground: !state.showBackground);
  void setBackgroundOpacity(double opacity) {
    if (!opacity.isFinite) throw ArgumentError.value(opacity, 'opacity');
    state = state.copyWith(backgroundOpacity: opacity.clamp(0, 1));
  }

  void setViewport(double scale, double offsetX, double offsetY) {
    if (!scale.isFinite ||
        scale <= 0 ||
        !offsetX.isFinite ||
        !offsetY.isFinite) {
      throw ArgumentError('视口需要有限坐标和正缩放');
    }
    state = state.copyWith(scale: scale, offsetX: offsetX, offsetY: offsetY);
  }

  void setCursorRm(RmPoint? cursor) =>
      state = state.copyWith(cursorRm: cursor, clearCursorRm: cursor == null);
}
