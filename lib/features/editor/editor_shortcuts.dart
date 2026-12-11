import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/canvas/protocol_canvas_viewport.dart';
import '../../core/state/editor_ui_provider.dart';
import 'editor_actions.dart';

class EditorShortcuts extends ConsumerWidget {
  const EditorShortcuts({
    super.key,
    required this.controller,
    required this.child,
  });
  final ProtocolCanvasViewportController controller;
  final Widget child;

  static final _tools = {
    LogicalKeyboardKey.keyV: CanvasTool.select,
    LogicalKeyboardKey.keyH: CanvasTool.pan,
    LogicalKeyboardKey.digit1: CanvasTool.line,
    LogicalKeyboardKey.digit2: CanvasTool.rect,
    LogicalKeyboardKey.digit3: CanvasTool.circle,
    LogicalKeyboardKey.digit4: CanvasTool.ellipse,
    LogicalKeyboardKey.digit5: CanvasTool.arc,
    LogicalKeyboardKey.digit6: CanvasTool.float,
    LogicalKeyboardKey.digit7: CanvasTool.intValue,
    LogicalKeyboardKey.digit8: CanvasTool.text,
  };
  static final _arrows = {
    LogicalKeyboardKey.arrowLeft: (-1, 0),
    LogicalKeyboardKey.arrowRight: (1, 0),
    LogicalKeyboardKey.arrowUp: (0, 1),
    LogicalKeyboardKey.arrowDown: (0, -1),
  };

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final actions = EditorActions(ref);
    return Focus(
      autofocus: true,
      onKeyEvent: (_, event) {
        final focus = FocusManager.instance.primaryFocus?.context;
        if (event is KeyUpEvent ||
            focus?.widget is EditableText ||
            focus?.findAncestorWidgetOfExactType<EditableText>() != null) {
          return KeyEventResult.ignored;
        }
        final keyboard = HardwareKeyboard.instance;
        final key = event.logicalKey;
        final arrow = _arrows[key];
        if (keyboard.isAltPressed ||
            (event is KeyRepeatEvent && arrow == null)) {
          return KeyEventResult.ignored;
        }
        if (keyboard.isControlPressed || keyboard.isMetaPressed) {
          if (keyboard.isShiftPressed) return KeyEventResult.ignored;
          switch (key) {
            case LogicalKeyboardKey.keyC:
              actions.copy(context);
            case LogicalKeyboardKey.keyV:
              actions.paste();
            case LogicalKeyboardKey.keyD:
              actions.duplicate();
            case LogicalKeyboardKey.keyA:
              actions.ui.setSelectedIds(actions.unlockedIds());
            case LogicalKeyboardKey.digit0:
              controller.fit();
            case LogicalKeyboardKey.digit1:
              controller.zoom100();
            default:
              return KeyEventResult.ignored;
          }
        } else if (arrow != null) {
          final ids = actions.unlockedIds(selectedOnly: true).toList();
          if (ids.isEmpty) return KeyEventResult.ignored;
          final step = keyboard.isShiftPressed ? 10 : 1;
          actions.document.moveGraphicsDelta(
            ids,
            arrow.$1 * step,
            arrow.$2 * step,
          );
        } else if (keyboard.isShiftPressed) {
          return KeyEventResult.ignored;
        } else if (_tools.containsKey(key)) {
          actions.ui.setActiveTool(_tools[key]!);
        } else {
          switch (key) {
            case LogicalKeyboardKey.keyG:
              actions.ui.toggleGrid();
            case LogicalKeyboardKey.keyB:
              actions.ui.toggleBackground();
            case LogicalKeyboardKey.escape:
              actions.returnToSelectionTool();
            case LogicalKeyboardKey.delete:
            case LogicalKeyboardKey.backspace:
              actions.delete();
            default:
              return KeyEventResult.ignored;
          }
        }
        return KeyEventResult.handled;
      },
      child: child,
    );
  }
}
