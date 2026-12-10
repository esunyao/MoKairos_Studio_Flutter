import 'package:material_ui/material_ui.dart';

import '../glass/liquid_glass.dart';
import '../theme/mk_motion.dart';
import '../theme/mk_shape.dart';
import '../theme/mk_surface.dart';

const _duration = Duration(milliseconds: 404);
final _spring = SpringCurve(
  SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 275),
  ),
  seconds: _duration.inMilliseconds / 1000,
);

/// 主题、玻璃设置继承自调用处；返回值由弹窗内的 Navigator.pop 提供。
Future<T?> showMkDialog<T>(
  BuildContext context, {
  required WidgetBuilder builder,
  bool barrierDismissible = true,
}) {
  final navigator = Navigator.of(context);
  final themes = InheritedTheme.capture(from: context, to: navigator.context);
  final localGlass = context.getInheritedWidgetOfExactType<LiquidGlassScope>();
  final hasLocalGlass =
      localGlass != null &&
      localGlass !=
          navigator.context.getInheritedWidgetOfExactType<LiquidGlassScope>();
  return navigator.push<T>(
    RawDialogRoute<T>(
      barrierColor: context.mkTokens.alertScrim,
      barrierDismissible: barrierDismissible,
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      transitionDuration: context.motionDuration(_duration),
      traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop,
      pageBuilder: (_, _, _) {
        final content = ElevatedSurfaceTheme(
          child: Builder(
            builder: (context) => SurfaceScope(
              level: SurfaceLevel.floatingOf(context.colorScheme),
              child: SafeArea(
                child: Padding(
                  padding: EdgeInsets.fromLTRB(
                    20,
                    20,
                    20,
                    20 + MediaQuery.viewInsetsOf(context).bottom,
                  ),
                  child: Center(child: Builder(builder: builder)),
                ),
              ),
            ),
          ),
        );
        return themes.wrap(
          hasLocalGlass
              ? LiquidGlassScope(settings: localGlass.settings, child: content)
              : content,
        );
      },
      transitionBuilder: (_, animation, _, child) {
        final sprung = animation.drive(CurveTween(curve: _spring));
        return LiquidGlassFade(
          opacity: sprung,
          child: ScaleTransition(
            scale: sprung.drive(Tween<double>(begin: 1.2, end: 1)),
            child: child,
          ),
        );
      },
    ),
  );
}

/// 桌面弹窗外壳。窄窗时操作换行，小高度时正文和操作可以滚动。
class MkDialogFrame extends StatelessWidget {
  const MkDialogFrame({
    super.key,
    required this.title,
    this.description,
    this.child,
    this.actions = const [],
    this.maxWidth = 480,
  }) : assert(maxWidth > 0);

  final String title;
  final String? description;
  final Widget? child;
  final List<Widget> actions;
  final double maxWidth;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return SizedBox(
      width: maxWidth,
      child: MkGlassPanel(
        style: LiquidGlassStyle.alert(theme.colorScheme),
        radius: MkCorner.alert,
        child: Material(
          type: MaterialType.transparency,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    Expanded(
                      child: Semantics(
                        namesRoute: true,
                        header: true,
                        child: Text(title, style: theme.textTheme.titleMedium),
                      ),
                    ),
                    IconButton(
                      tooltip: '关闭',
                      icon: const Icon(Icons.close, size: 18),
                      onPressed: () => Navigator.of(context).maybePop(),
                    ),
                  ],
                ),
                if (description case final text?)
                  Text(text, style: theme.textTheme.bodyMedium),
                if (child case final body?)
                  Padding(padding: const EdgeInsets.only(top: 16), child: body),
                if (actions.isNotEmpty)
                  Padding(
                    padding: const EdgeInsets.only(top: 20),
                    child: Wrap(
                      alignment: WrapAlignment.end,
                      spacing: 8,
                      runSpacing: 8,
                      children: actions,
                    ),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

enum MkUnsavedChoice { saveAndContinue, discard, cancel }

/// 只返回离开意图，保存操作由调用方负责。关闭、返回和点击遮罩均视为取消。
Future<MkUnsavedChoice> showMkUnsavedChangesDialog(
  BuildContext context, {
  String title = '当前画布有未保存的修改',
  String? description,
  String saveLabel = '保存并继续',
  String discardLabel = '不保存直接离开',
  String cancelLabel = '取消',
}) async =>
    await showMkDialog<MkUnsavedChoice>(
      context,
      builder: (_) => MkUnsavedChangesDialog(
        title: title,
        description: description,
        saveLabel: saveLabel,
        discardLabel: discardLabel,
        cancelLabel: cancelLabel,
      ),
    ) ??
    MkUnsavedChoice.cancel;

class MkUnsavedChangesDialog extends StatelessWidget {
  const MkUnsavedChangesDialog({
    super.key,
    this.title = '当前画布有未保存的修改',
    this.description,
    this.saveLabel = '保存并继续',
    this.discardLabel = '不保存直接离开',
    this.cancelLabel = '取消',
  });
  final String title;
  final String? description;
  final String saveLabel;
  final String discardLabel;
  final String cancelLabel;

  @override
  Widget build(BuildContext context) {
    final tokens = context.mkTokens;
    void choose(MkUnsavedChoice choice) => Navigator.of(context).pop(choice);
    return MkDialogFrame(
      title: title,
      description: description,
      maxWidth: 460,
      actions: [
        TextButton(
          onPressed: () => choose(MkUnsavedChoice.cancel),
          child: Text(cancelLabel),
        ),
        TextButton(
          style: TextButton.styleFrom(foregroundColor: tokens.statusError),
          onPressed: () => choose(MkUnsavedChoice.discard),
          child: Text(discardLabel),
        ),
        FilledButton(
          onPressed: () => choose(MkUnsavedChoice.saveAndContinue),
          child: Text(saveLabel),
        ),
      ],
      child: DecoratedBox(
        decoration: BoxDecoration(
          color: tokens.statusWarnTint,
          borderRadius: BorderRadius.circular(MkCorner.sm),
        ),
        child: Padding(
          padding: const EdgeInsets.all(12),
          child: Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Icon(
                Icons.warning_amber_rounded,
                size: 18,
                color: tokens.statusWarn,
              ),
              const SizedBox(width: 8),
              const Expanded(child: Text('若不保存直接离开，本次在工作台内新建或修改的画布内容将会丢失。')),
            ],
          ),
        ),
      ),
    );
  }
}
