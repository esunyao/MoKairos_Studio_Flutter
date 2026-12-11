import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/state/document_provider.dart';
import '../../core/state/editor_ui_provider.dart';

/// 单击切换绘图工具，双击协议图元时直接创建并选中。
class ToolRail extends ConsumerWidget {
  const ToolRail({super.key});

  static const _icons = {
    CanvasTool.select: MkIcons.select,
    CanvasTool.pan: MkIcons.pan,
    CanvasTool.line: MkIcons.line,
    CanvasTool.rect: MkIcons.rect,
    CanvasTool.circle: MkIcons.circle,
    CanvasTool.ellipse: MkIcons.ellipse,
    CanvasTool.arc: MkIcons.arc,
    CanvasTool.float: MkIcons.floatNumber,
    CanvasTool.intValue: MkIcons.integer,
    CanvasTool.text: MkIcons.text,
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final active = ref.watch(editorUiProvider.select((s) => s.activeTool));
    final ui = ref.read(editorUiProvider.notifier);
    return ListView(
      padding: const EdgeInsets.all(4),
      children: [
        for (final tool in CanvasTool.values) ...[
          if (tool == CanvasTool.line) const Divider(),
          Builder(
            builder: (context) {
              final kind = tool.kind;
              final label =
                  kind?.meta.label ??
                  (tool == CanvasTool.pan ? '平移画布' : '选择 / 变换');
              final shortcut = kind != null
                  ? '${kind.protocolCode + 1}'
                  : tool == CanvasTool.pan
                  ? 'H'
                  : 'V';
              return Semantics(
                selected: active == tool,
                button: true,
                child: MkTooltip(
                  message: label,
                  shortcut: shortcut,
                  child: Material(
                    color: active == tool
                        ? context.colorScheme.primaryContainer
                        : Colors.transparent,
                    shape: MkShape.sm,
                    child: InkWell(
                      key: kind == null
                          ? ValueKey('tool-${tool.name}')
                          : ValueKey('tool-${kind.jsonValue}'),
                      onTap: () => ui.setActiveTool(tool),
                      onDoubleTap: kind == null
                          ? null
                          : () {
                              final graphic = ref
                                  .read(documentProvider.notifier)
                                  .addGraphic(kind, rmX: 960, rmY: 400);
                              ui.setSelectedIds([graphic.id]);
                              ui.setActiveTool(CanvasTool.select);
                            },
                      child: SizedBox(
                        height: 36,
                        child: Icon(_icons[tool], size: 17),
                      ),
                    ),
                  ),
                ),
              );
            },
          ),
        ],
      ],
    );
  }
}
