import 'package:material_ui/material_ui.dart';
import 'package:mokairos_ui/mokairos_ui.dart';

import '../../core/canvas/protocol_canvas_viewport.dart';
import 'editor_canvas_stage.dart';
import 'editor_shortcuts.dart';
import 'left_sidebar.dart';
import 'right_inspector.dart';
import 'tool_rail.dart';

/// 每个编辑工作区独立持有视口，所有编辑快捷键作用于同一舞台。
class EditorWorkspace extends StatefulWidget {
  const EditorWorkspace({super.key});
  @override
  State<EditorWorkspace> createState() => _EditorWorkspaceState();
}

class _EditorWorkspaceState extends State<EditorWorkspace> {
  final controller = ProtocolCanvasViewportController();

  @override
  Widget build(BuildContext context) => EditorShortcuts(
    controller: controller,
    child: SurfaceScope(
      level: SurfaceLevel.card,
      child: Material(
        color: SurfaceLevel.card.colorOf(context.colorScheme),
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            const SizedBox(
              width: MkLayoutMetrics.toolRailWidth,
              child: ToolRail(),
            ),
            const SizedBox(
              width: MkLayoutMetrics.sidebarWidth,
              child: LeftSidebar(),
            ),
            Expanded(child: EditorCanvasStage(controller: controller)),
            const SizedBox(
              width: MkLayoutMetrics.inspectorWidth,
              child: RightInspector(),
            ),
          ],
        ),
      ),
    ),
  );
}
