import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart' show RmProtocolLimits;

import '../theme/mk_shape.dart';
import '../theme/mk_tokens.dart';

/// 五列图层过滤器。每次操作交回完整的可见集合，由调用方应用。
class MkLayerChipBar extends StatelessWidget {
  const MkLayerChipBar({
    super.key,
    required this.visibleLayers,
    required this.onChanged,
    this.countsByLayer = const {},
  });

  final Set<int> visibleLayers;
  final ValueChanged<Set<int>> onChanged;
  final Map<int, int> countsByLayer;

  static final _layers = [
    for (int i = RmProtocolLimits.minLayer; i <= RmProtocolLimits.maxLayer; i++)
      i,
  ];

  @override
  Widget build(BuildContext context) {
    final visible = _layers.where(visibleLayers.contains).toSet();
    return Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        GridView.count(
          shrinkWrap: true,
          primary: false,
          physics: const NeverScrollableScrollPhysics(),
          padding: EdgeInsets.zero,
          crossAxisCount: 5,
          crossAxisSpacing: 4,
          mainAxisSpacing: 4,
          mainAxisExtent: 16 + MediaQuery.textScalerOf(context).scale(12) * 1.4,
          children: [
            for (final layer in _layers)
              _LayerChip(
                layer: layer,
                count: countsByLayer[layer] ?? 0,
                visible: visible.contains(layer),
                isolated: visible.length == 1 && visible.contains(layer),
                onToggle: () {
                  final next = {...visible};
                  if (!next.remove(layer)) next.add(layer);
                  onChanged(next);
                },
                onIsolate: () => onChanged({layer}),
              ),
          ],
        ),
        if (visible.length == 1)
          TextButton(
            onPressed: () => onChanged(_layers.toSet()),
            child: const Text('恢复全显'),
          ),
      ],
    );
  }
}

class _LayerChip extends StatefulWidget {
  const _LayerChip({
    required this.layer,
    required this.count,
    required this.visible,
    required this.isolated,
    required this.onToggle,
    required this.onIsolate,
  });

  final int layer;
  final int count;
  final bool visible;
  final bool isolated;
  final VoidCallback onToggle;
  final VoidCallback onIsolate;

  @override
  State<_LayerChip> createState() => _LayerChipState();
}

class _LayerChipState extends State<_LayerChip> {
  bool _altAtPress = false;

  @override
  Widget build(BuildContext context) {
    final scheme = Theme.of(context).colorScheme;
    final foreground = widget.isolated
        ? scheme.onPrimary
        : widget.visible
        ? scheme.onSurface
        : scheme.onSurfaceVariant;
    final label = '图层 ${widget.layer}（含 ${widget.count} 个图元）';
    return Semantics(
      button: true,
      selected: widget.visible,
      label: label,
      child: Tooltip(
        message: '$label\nAlt+点击或双击隔离',
        excludeFromSemantics: true,
        child: Material(
          color: widget.isolated
              ? scheme.primary
              : widget.visible
              ? scheme.surfaceContainerHighest
              : scheme.surface,
          shape: MkShape.xs,
          clipBehavior: Clip.antiAlias,
          child: Listener(
            // 双击识别会延后单击回调；用户可能已经松开 Alt。
            onPointerDown: (_) =>
                _altAtPress = HardwareKeyboard.instance.isAltPressed,
            onPointerCancel: (_) => _altAtPress = false,
            child: InkWell(
              onTap: () {
                final isolate = _altAtPress;
                _altAtPress = false;
                if (isolate) {
                  widget.onIsolate();
                } else {
                  widget.onToggle();
                }
              },
              onDoubleTap: () {
                _altAtPress = false;
                widget.onIsolate();
              },
              child: Stack(
                alignment: Alignment.center,
                children: [
                  ExcludeSemantics(
                    child: Text(
                      'L${widget.layer}',
                      style: MkTypography.mono(color: foreground),
                    ),
                  ),
                  if (widget.count > 0)
                    Positioned(
                      top: 3,
                      right: 3,
                      child: DecoratedBox(
                        decoration: BoxDecoration(
                          shape: BoxShape.circle,
                          color: widget.isolated
                              ? scheme.onPrimary
                              : scheme.primary,
                        ),
                        child: const SizedBox.square(dimension: 5),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
