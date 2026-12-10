import 'package:material_ui/material_ui.dart';
import 'package:vyuh_node_flow/vyuh_node_flow.dart' as flow;

/// 节点 ID 在同一画布内唯一，位置和尺寸均为图坐标下的逻辑像素。
@immutable
class MkFlowNodeItem<T> {
  const MkFlowNodeItem({
    required this.id,
    required this.data,
    this.position = Offset.zero,
    this.size = const Size(144, 52),
  });
  final String id;
  final T data;
  final Offset position;
  final Size size;
}

class MkFlowCanvas<T> extends StatefulWidget {
  const MkFlowCanvas({
    super.key,
    required this.nodes,
    required this.nodeBuilder,
  });

  final List<MkFlowNodeItem<T>> nodes;
  final Widget Function(BuildContext, MkFlowNodeItem<T>) nodeBuilder;

  @override
  State<MkFlowCanvas<T>> createState() => _MkFlowCanvasState<T>();
}

class _MkFlowCanvasState<T> extends State<MkFlowCanvas<T>> {
  late Map<String, MkFlowNodeItem<T>> _items = _indexItems();
  late final _graph = flow.NodeFlowController<String, Object?>(
    nodes: _items.values.map(_node).toList(),
  );

  Map<String, MkFlowNodeItem<T>> _indexItems() {
    final items = {for (final item in widget.nodes) item.id: item};
    assert(items.length == widget.nodes.length, '节点 ID 必须唯一');
    return items;
  }

  flow.Node<String> _node(MkFlowNodeItem<T> item) => flow.Node(
    id: item.id,
    type: 'node',
    data: item.id,
    position: item.position,
    size: item.size,
  );

  @override
  void didUpdateWidget(MkFlowCanvas<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final previous = _items;
    _items = _indexItems();
    for (final id in previous.keys.where((id) => !_items.containsKey(id))) {
      _graph.removeNode(id);
    }
    for (final item in _items.values) {
      final old = previous[item.id];
      if (old == null) {
        _graph.addNode(_node(item));
        continue;
      }
      // 仅在调用方显式移动或调整尺寸时覆盖编辑器内的拖动结果。
      if (old.position != item.position) {
        _graph.setNodePosition(item.id, item.position);
      }
      if (old.size != item.size) _graph.setNodeSize(item.id, item.size);
      if (old.data != item.data ||
          oldWidget.nodeBuilder != widget.nodeBuilder) {
        _graph.getNode(item.id)?.invalidateRetainedVisual();
      }
    }
  }

  @override
  Widget build(BuildContext context) => flow.NodeFlowEditor<String, Object?>(
    controller: _graph,
    theme: Theme.of(context).brightness == Brightness.dark
        ? flow.NodeFlowTheme.dark
        : flow.NodeFlowTheme.light,
    nodeBuilder: (context, node) =>
        widget.nodeBuilder(context, _items[node.id]!),
  );

  @override
  void dispose() {
    _graph.dispose();
    super.dispose();
  }
}
