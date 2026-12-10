import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import 'mk_popup.dart';

class MkContextMenuRegion extends StatefulWidget {
  const MkContextMenuRegion({
    super.key,
    required this.child,
    this.items,
    this.itemsBuilder,
    this.onBeforeOpen,
  }) : assert((items == null) != (itemsBuilder == null));

  final Widget child;
  final List<MkPopupEntry>? items;
  final List<MkPopupEntry> Function(BuildContext, Offset localPosition)?
  itemsBuilder;
  final ValueChanged<Offset>? onBeforeOpen;

  @override
  State<MkContextMenuRegion> createState() => _MkContextMenuRegionState();
}

class _MkContextMenuRegionState extends State<MkContextMenuRegion> {
  MkPopupRoute<void>? menu;

  void open(Offset global, {bool fromKeyboard = false}) {
    if (menu != null) return;
    final box = context.findRenderObject()! as RenderBox;
    final local = box.globalToLocal(global);
    final nav = Navigator.of(context);
    final overlay = nav.overlay!.context.findRenderObject()! as RenderBox;
    final anchor = overlay.globalToLocal(global) & Size.zero;
    final avoid = fromKeyboard
        ? MatrixUtils.transformRect(
            box.getTransformTo(overlay),
            Offset.zero & box.size,
          )
        : null;
    widget.onBeforeOpen?.call(local);
    if (!mounted) return;
    final items = widget.itemsBuilder?.call(context, local) ?? widget.items!;
    if (items.isEmpty) return;
    final route = MkPopupRoute<void>(
      anchor: anchor,
      avoid: avoid,
      items: items,
      placement: MkPopupPlacement.belowPoint,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
      themes: InheritedTheme.capture(from: context, to: nav.context),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
    );
    menu = route;
    nav.push(route);
    route.completed.whenComplete(() => menu = null);
  }

  @override
  void dispose() {
    final route = menu;
    if (route != null) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (route.isActive) route.navigator?.removeRoute(route);
      });
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Focus(
    onKeyEvent: (_, event) {
      if (event is! KeyDownEvent ||
          !(const SingleActivator(LogicalKeyboardKey.contextMenu)
                  .accepts(event, HardwareKeyboard.instance) ||
              const SingleActivator(
                LogicalKeyboardKey.f10,
                shift: true,
              ).accepts(event, HardwareKeyboard.instance))) {
        return KeyEventResult.ignored;
      }
      if (_WebMenuPolicy.focusRestores) return KeyEventResult.ignored;
      final box = context.findRenderObject()! as RenderBox;
      open(box.localToGlobal(box.size.center(Offset.zero)), fromKeyboard: true);
      return KeyEventResult.handled;
    },
    child: GestureDetector(
      behavior: HitTestBehavior.translucent,
      onSecondaryTapUp: (details) {
        if (_WebMenuPolicy.at(
              details.globalPosition,
              View.of(context).viewId,
            ) !=
            true) {
          open(details.globalPosition);
        }
      },
      child: widget.child,
    ),
  );
}

/// 默认应用壳抑制浏览器菜单；restore 可包住原生文本输入或代码编辑器。
class MkWebContextMenuGuard extends StatefulWidget {
  const MkWebContextMenuGuard({
    super.key,
    required this.child,
    this.enabled = true,
  });
  const MkWebContextMenuGuard.restore({super.key, required this.child})
    : enabled = false;
  final Widget child;
  final bool enabled;

  @override
  State<MkWebContextMenuGuard> createState() => _MkWebContextMenuGuardState();
}

class _MkWebContextMenuGuardState extends State<MkWebContextMenuGuard> {
  @override
  void initState() {
    super.initState();
    if (kIsWeb) _WebMenuPolicy.add(this);
  }

  @override
  void didUpdateWidget(MkWebContextMenuGuard oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (kIsWeb && oldWidget.enabled != widget.enabled) {
      _WebMenuPolicy.afterLayout();
    }
  }

  @override
  void dispose() {
    if (kIsWeb) _WebMenuPolicy.remove(this);
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      _PolicyMarker(restore: !widget.enabled, child: widget.child);
}

class _PolicyMarker extends SingleChildRenderObjectWidget {
  const _PolicyMarker({required this.restore, required super.child});
  final bool restore;
  @override
  _RenderPolicyMarker createRenderObject(BuildContext context) =>
      _RenderPolicyMarker(restore);
  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPolicyMarker renderObject,
  ) {
    renderObject.restore = restore;
  }
}

class _RenderPolicyMarker extends RenderProxyBoxWithHitTestBehavior {
  _RenderPolicyMarker(this.restore)
    : super(behavior: HitTestBehavior.translucent);
  bool restore;
}

/// 浏览器开关属于整个 Flutter View；以最深命中区域决定指针策略，
/// 键盘菜单则取当前焦点。串行提交平台调用以防快速跨区留下旧状态。
abstract final class _WebMenuPolicy {
  static final guards = <_MkWebContextMenuGuardState>{};
  static Offset? pointer;
  static int viewId = 0;
  static bool original = true;
  static bool desired = true;
  static bool busy = false;

  static bool? at(Offset position, int viewId) {
    final hit = HitTestResult();
    WidgetsBinding.instance.hitTestInView(hit, position, viewId);
    for (final entry in hit.path) {
      final target = entry.target;
      if (target is _RenderPolicyMarker) return target.restore;
      if (target is RenderEditable) return true;
    }
    return null;
  }

  static bool get focusRestores {
    final ctx = FocusManager.instance.primaryFocus?.context;
    return ctx?.findAncestorWidgetOfExactType<EditableText>() != null ||
        ctx?.findAncestorWidgetOfExactType<MkWebContextMenuGuard>()?.enabled ==
            false;
  }

  static void add(_MkWebContextMenuGuardState guard) {
    if (guards.isEmpty) {
      if (!busy) original = BrowserContextMenu.enabled;
      GestureBinding.instance.pointerRouter.addGlobalRoute(onPointer);
      FocusManager.instance.addEarlyKeyEventHandler(onKey);
      FocusManager.instance.addListener(onFocus);
    }
    guards.add(guard);
    refresh();
    afterLayout();
  }

  static void remove(_MkWebContextMenuGuardState guard) {
    guards.remove(guard);
    if (guards.isEmpty) {
      GestureBinding.instance.pointerRouter.removeGlobalRoute(onPointer);
      FocusManager.instance.removeEarlyKeyEventHandler(onKey);
      FocusManager.instance.removeListener(onFocus);
      pointer = null;
      setEnabled(original);
    } else {
      afterLayout();
    }
  }

  static void afterLayout() =>
      WidgetsBinding.instance.addPostFrameCallback((_) => refresh());

  static void refresh() {
    if (guards.isEmpty) return;
    final position = pointer;
    if (position != null) {
      setEnabled(at(position, viewId) ?? original);
    } else {
      setEnabled(focusRestores || !guards.any((guard) => guard.widget.enabled));
    }
  }

  static void onPointer(PointerEvent event) {
    if (event is PointerRemovedEvent) {
      pointer = null;
    } else if (event is PointerHoverEvent ||
        event is PointerDownEvent ||
        event is PointerMoveEvent) {
      pointer = event.position;
      viewId = event.viewId;
    } else {
      return;
    }
    refresh();
  }

  static KeyEventResult onKey(KeyEvent event) {
    pointer = null;
    refresh();
    return KeyEventResult.ignored;
  }

  static void onFocus() {
    if (pointer == null) refresh();
  }

  static Future<void> setEnabled(bool enabled) async {
    desired = enabled;
    if (busy) return;
    busy = true;
    try {
      while (BrowserContextMenu.enabled != desired) {
        if (desired) {
          await BrowserContextMenu.enableContextMenu();
        } else {
          await BrowserContextMenu.disableContextMenu();
        }
      }
    } finally {
      busy = false;
    }
  }
}
