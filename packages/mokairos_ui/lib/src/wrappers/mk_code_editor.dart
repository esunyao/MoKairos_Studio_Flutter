import 'package:material_ui/material_ui.dart';
import 'package:re_editor/re_editor.dart';
import 'package:re_highlight/languages/c.dart';
import 'package:re_highlight/languages/cpp.dart';
import 'package:re_highlight/languages/ini.dart';
import 'package:re_highlight/styles/atom-one-dark.dart';
import 'package:re_highlight/styles/atom-one-light.dart';

import '../menu/mk_context_menu.dart';
import '../theme/mk_tokens.dart';

enum MkCodeLanguage { c, cpp, toml, plain }

/// 调用方持有控制器；仅文本更改通知订阅者，光标移动不产生更改事件。
class MkCodeEditorController implements Listenable {
  MkCodeEditorController({String text = ''})
    : _editor = CodeLineEditingController.fromText(text) {
    _editor.addListener(_handleEdit);
  }

  final CodeLineEditingController _editor;
  late final _changes = ValueNotifier(_editor.codeLines);

  String get text => _editor.text;
  set text(String value) {
    if (value != text) _editor.text = value;
  }

  void _handleEdit() {
    _changes.value = _editor.codeLines;
  }

  @override
  void addListener(VoidCallback listener) => _changes.addListener(listener);
  @override
  void removeListener(VoidCallback listener) =>
      _changes.removeListener(listener);

  void dispose() {
    _editor.removeListener(_handleEdit);
    _editor.dispose();
    _changes.dispose();
  }
}

/// 将高亮、编辑器背景和字体同步到工作台主题。
class MkCodeEditor extends StatefulWidget {
  const MkCodeEditor({
    super.key,
    required this.controller,
    required this.language,
    this.readOnly = false,
    this.onChanged,
  });

  final MkCodeEditorController controller;
  final MkCodeLanguage language;
  final bool readOnly;
  final ValueChanged<String>? onChanged;

  @override
  State<MkCodeEditor> createState() => _MkCodeEditorState();
}

class _MkCodeEditorState extends State<MkCodeEditor> {
  final _focus = FocusNode();

  @override
  void initState() {
    super.initState();
    widget.controller.addListener(_onTextChanged);
  }

  void _onTextChanged() => widget.onChanged?.call(widget.controller.text);

  @override
  void didUpdateWidget(MkCodeEditor oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      oldWidget.controller.removeListener(_onTextChanged);
      widget.controller.addListener(_onTextChanged);
    }
    if (!oldWidget.readOnly && widget.readOnly) _focus.unfocus();
  }

  @override
  void dispose() {
    widget.controller.removeListener(_onTextChanged);
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final dark = theme.brightness == Brightness.dark;
    final tokens =
        theme.extension<MkColorTokens>() ??
        (dark ? MkColorTokens.dark : MkColorTokens.light);
    final mode = switch (widget.language) {
      MkCodeLanguage.c => langC,
      MkCodeLanguage.cpp => langCpp,
      MkCodeLanguage.toml => langIni,
      MkCodeLanguage.plain => null,
    };
    final mono = MkTypography.mono();
    return MkWebContextMenuGuard.restore(
      child: CodeEditor(
        key: ObjectKey(widget.controller),
        autofocus: false,
        focusNode: _focus,
        controller: widget.controller._editor,
        readOnly: widget.readOnly,
        // 只读时显式消费修改类快捷键，仍允许复制、导航和选择。
        shortcutOverrideActions: widget.readOnly
            ? {
                for (final intent
                    in kCodeShortcutIntents.values
                        .whereType<CodeShortcutEditableIntent>())
                  intent.runtimeType: DoNothingAction(),
              }
            : null,
        padding: const EdgeInsets.all(8),
        style: CodeEditorStyle(
          fontFamily: mono.fontFamily,
          fontSize: mono.fontSize,
          textColor: theme.colorScheme.onSurface,
          backgroundColor: tokens.codeBg,
          codeTheme: mode == null
              ? null
              : CodeHighlightTheme(
                  languages: {
                    widget.language.name: CodeHighlightThemeMode(mode: mode),
                  },
                  theme: dark ? atomOneDarkTheme : atomOneLightTheme,
                ),
        ),
      ),
    );
  }
}
