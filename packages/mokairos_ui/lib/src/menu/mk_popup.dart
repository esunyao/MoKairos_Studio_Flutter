import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';

import '../glass/liquid_glass.dart';
import '../theme/mk_theme.dart';

enum MkPopupPlacement { overAnchorEnd, overAnchorStart, belowPoint }

sealed class MkPopupEntry {
  const MkPopupEntry();
}

class MkPopupMenuItem extends MkPopupEntry {
  const MkPopupMenuItem({
    required this.label,
    this.icon,
    this.shortcut,
    this.danger = false,
    this.disabled = false,
    this.checked,
    this.onPressed,
    this.subItems = const [],
  });

  final String label;
  final IconData? icon;
  final String? shortcut;
  final bool danger;
  final bool disabled;
  final bool? checked;
  final VoidCallback? onPressed;
  final List<MkPopupEntry> subItems;
}

class MkPopupDivider extends MkPopupEntry {
  const MkPopupDivider();
}

/// anchor 和 avoid 均采用当前 Navigator 的 Overlay 局部坐标。
/// sourceImage 由调用方持有，须保留到路由 completed。
class MkPopupRoute<T> extends PopupRoute<T> {
  MkPopupRoute({
    required this.anchor,
    required this.items,
    required this.barrierLabel,
    this.placement = MkPopupPlacement.overAnchorEnd,
    this.avoid,
    this.sourceImage,
    this.themes,
    this.reduceMotion = false,
  });

  final Rect anchor;
  final Rect? avoid;
  final MkPopupPlacement placement;
  final ui.Image? sourceImage;
  final List<MkPopupEntry> items;
  final CapturedThemes? themes;
  final bool reduceMotion;

  @override
  final String barrierLabel;
  @override
  bool get barrierDismissible => true;
  @override
  Color? get barrierColor => null;
  @override
  Duration get transitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 400);
  @override
  Duration get reverseTransitionDuration =>
      reduceMotion ? Duration.zero : const Duration(milliseconds: 240);

  @override
  Widget buildPage(
    BuildContext context,
    Animation<double> animation,
    Animation<double> secondaryAnimation,
  ) {
    final menu = ElevatedSurfaceTheme(child: MkPopupMenu(items: items));
    final padding = MediaQuery.paddingOf(context);
    final insets = MediaQuery.viewInsetsOf(context);
    final bounds = EdgeInsets.fromLTRB(
      math.max(padding.left, insets.left) + 8,
      math.max(padding.top, insets.top) + 8,
      math.max(padding.right, insets.right) + 8,
      math.max(padding.bottom, insets.bottom) + 8,
    );
    final page = AnimatedBuilder(
      animation: animation,
      child: LiquidGlassFade(opacity: animation, child: menu),
      builder: (context, child) => _PopupMorph(
        anchor: anchor,
        avoid: avoid,
        placement: placement,
        rtl: Directionality.of(context) == TextDirection.rtl,
        bounds: bounds,
        progress: _spring.transform(animation.value),
        snapshotOpacity: (1 - animation.value * 3).clamp(0, 1),
        source: sourceImage,
        child: child!,
      ),
    );
    return themes?.wrap(page) ?? page;
  }
}

final _spring = SpringCurve(
  SpringDescription.withDurationAndBounce(
    duration: const Duration(milliseconds: 320),
    bounce: 0.12,
  ),
  seconds: 0.4,
);

class _PopupMorph extends SingleChildRenderObjectWidget {
  const _PopupMorph({
    required this.anchor,
    required this.avoid,
    required this.placement,
    required this.bounds,
    required this.rtl,
    required this.progress,
    required this.snapshotOpacity,
    required this.source,
    required super.child,
  });

  final Rect anchor;
  final Rect? avoid;
  final MkPopupPlacement placement;
  final EdgeInsets bounds;
  final bool rtl;
  final double progress, snapshotOpacity;
  final ui.Image? source;

  @override
  _RenderPopupMorph createRenderObject(BuildContext context) =>
      _RenderPopupMorph(this);

  @override
  void updateRenderObject(
    BuildContext context,
    _RenderPopupMorph renderObject,
  ) {
    renderObject.update(this);
  }
}

/// 在同一坐标系内计算玻璃、按钮快照、命中测试和语义树的变换。
class _RenderPopupMorph extends RenderProxyBox {
  _RenderPopupMorph(this.config);
  _PopupMorph config;
  late Rect available;
  late Rect target;

  void update(_PopupMorph value) {
    final needsLayout =
        value.bounds != config.bounds ||
        value.anchor != config.anchor ||
        value.avoid != config.avoid ||
        value.placement != config.placement ||
        value.rtl != config.rtl;
    config = value;
    if (needsLayout) markNeedsLayout();
    markNeedsPaint();
    markNeedsSemanticsUpdate();
  }

  @override
  void performLayout() {
    size = constraints.biggest;
    final bounds = config.bounds;
    available = Rect.fromLTWH(
      bounds.left,
      bounds.top,
      math.max(0, size.width - bounds.horizontal),
      math.max(0, size.height - bounds.vertical),
    );
    child!.layout(BoxConstraints.loose(available.size), parentUsesSize: true);
    final extent = child!.size;
    final anchor = config.anchor;
    final alignEnd =
        (config.placement == MkPopupPlacement.overAnchorEnd) != config.rtl;
    final point = config.placement == MkPopupPlacement.belowPoint;
    final x = point || !alignEnd ? anchor.left : anchor.right - extent.width;
    final y = point ? anchor.bottom : anchor.top;
    Rect fitted(double left, double top) =>
        Offset(
          left.clamp(available.left, available.right - extent.width),
          top.clamp(available.top, available.bottom - extent.height),
        ) &
        extent;
    target = fitted(x, y);
    final avoid = config.avoid;
    if (avoid != null && target.overlaps(avoid)) {
      for (final candidate in [
        fitted(x, avoid.bottom + 4),
        fitted(x, avoid.top - extent.height - 4),
        fitted(avoid.right + 4, y),
        fitted(avoid.left - extent.width - 4, y),
      ]) {
        if (!candidate.overlaps(avoid)) {
          target = candidate;
          break;
        }
      }
    }
  }

  Rect get frame {
    final point = config.placement == MkPopupPlacement.belowPoint;
    final from = point
        ? Rect.fromCenter(
            center: config.anchor.center,
            width: target.width * 0.15,
            height: target.height * 0.15,
          )
        : config.anchor;
    return Rect.lerp(from, target, config.progress)!;
  }

  Matrix4 get transform {
    final rect = frame;
    return Matrix4.identity()
      ..translateByDouble(rect.left, rect.top, 0, 1)
      ..scaleByDouble(
        rect.width / target.width,
        rect.height / target.height,
        1,
        1,
      );
  }

  @override
  void applyPaintTransform(RenderBox child, Matrix4 transform) {
    if (!target.isEmpty) transform.multiply(this.transform);
  }

  @override
  bool hitTestChildren(BoxHitTestResult result, {required Offset position}) =>
      !target.isEmpty &&
      result.addWithPaintTransform(
        transform: transform,
        position: position,
        hitTest: (result, local) => child!.hitTest(result, position: local),
      );

  @override
  void paint(PaintingContext context, Offset offset) {
    if (target.isEmpty || frame.isEmpty) return;
    context.pushTransform(needsCompositing, offset, transform, super.paint);
    final image = config.source;
    if (image != null && config.snapshotOpacity > 0) {
      context.canvas.drawImageRect(
        image,
        Rect.fromLTWH(0, 0, image.width.toDouble(), image.height.toDouble()),
        frame.shift(offset),
        Paint()..color = Color.fromRGBO(255, 255, 255, config.snapshotOpacity),
      );
    }
  }
}

class MkPopupButton extends StatefulWidget {
  const MkPopupButton({
    super.key,
    required this.child,
    required this.items,
    this.placement = MkPopupPlacement.overAnchorEnd,
    this.avoid,
  });
  final Widget child;
  final List<MkPopupEntry> items;
  final MkPopupPlacement placement;
  final Rect? avoid;

  @override
  State<MkPopupButton> createState() => _MkPopupButtonState();
}

class _MkPopupButtonState extends State<MkPopupButton> {
  final _boundary = GlobalKey();
  bool _open = false;

  Future<void> _show() async {
    if (_open || widget.items.isEmpty) return;
    final nav = Navigator.of(context);
    final box =
        _boundary.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final anchor = MatrixUtils.transformRect(
      box.getTransformTo(nav.overlay!.context.findRenderObject()),
      Offset.zero & box.size,
    );
    if (anchor.isEmpty) return;
    final image = box.toImageSync(
      pixelRatio: MediaQuery.devicePixelRatioOf(context),
    );
    final route = MkPopupRoute<void>(
      anchor: anchor,
      items: widget.items,
      placement: widget.placement,
      avoid: widget.avoid,
      sourceImage: image,
      themes: InheritedTheme.capture(from: context, to: nav.context),
      barrierLabel: MaterialLocalizations.of(context).modalBarrierDismissLabel,
      reduceMotion: MediaQuery.disableAnimationsOf(context),
    );
    setState(() => _open = true);
    try {
      nav.push(route);
      await route.completed;
    } finally {
      image.dispose();
      if (mounted) setState(() => _open = false);
    }
  }

  @override
  Widget build(BuildContext context) => Semantics(
    button: true,
    enabled: widget.items.isNotEmpty,
    child: InkWell(
      onTap: widget.items.isEmpty ? null : _show,
      child: Opacity(
        opacity: _open ? 0 : 1,
        child: RepaintBoundary(key: _boundary, child: widget.child),
      ),
    ),
  );
}

/// 二级菜单在父行下方原地展开，整张菜单共享一块玻璃和一个滚动区。
class MkPopupMenu extends StatefulWidget {
  const MkPopupMenu({super.key, required this.items});
  final List<MkPopupEntry> items;

  @override
  State<MkPopupMenu> createState() => _MkPopupMenuState();
}

class _MkPopupMenuState extends State<MkPopupMenu> {
  MkPopupMenuItem? expanded;

  Widget _row(MkPopupEntry entry, {bool nested = false}) {
    if (entry is MkPopupDivider) return const Divider(height: 9);
    final item = entry as MkPopupMenuItem;
    final hasChildren = item.subItems.isNotEmpty && !nested;
    final active = item == expanded;
    final color = item.disabled
        ? Theme.of(context).disabledColor
        : item.danger
        ? context.mkTokens.statusError
        : context.colorScheme.onSurface;
    void select() {
      if (hasChildren) {
        setState(() => expanded = active ? null : item);
      } else {
        final route = ModalRoute.of(context);
        if (route is MkPopupRoute && route.isCurrent) {
          Navigator.of(context).pop();
        }
        item.onPressed?.call();
      }
    }

    final row = Semantics(
      button: true,
      enabled: !item.disabled,
      checked: item.checked,
      expanded: hasChildren ? active : null,
      child: InkWell(
        onTap: item.disabled ? null : select,
        canRequestFocus: !item.disabled,
        borderRadius: BorderRadius.circular(6),
        child: ConstrainedBox(
          constraints: const BoxConstraints(minHeight: 32),
          child: Padding(
            padding: EdgeInsetsDirectional.fromSTEB(nested ? 22 : 8, 4, 8, 4),
            child: Row(
              children: [
                if (item.checked != null)
                  SizedBox(
                    width: 20,
                    child: item.checked!
                        ? Icon(Icons.check, size: 15, color: color)
                        : null,
                  ),
                if (item.icon != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(end: 6),
                    child: Icon(item.icon, size: 15, color: color),
                  ),
                Expanded(
                  child: Text(
                    item.label,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(fontSize: 13, color: color),
                  ),
                ),
                if (item.shortcut != null)
                  Flexible(
                    flex: 1,
                    fit: FlexFit.loose,
                    child: Text(
                      item.shortcut!,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: MkTypography.mono(
                        fontSize: 11,
                        color: context.mkTokens.textMuted,
                      ),
                    ),
                  ),
                if (hasChildren)
                  Icon(
                    active ? Icons.expand_less : Icons.chevron_right,
                    size: 16,
                    color: color,
                  ),
              ],
            ),
          ),
        ),
      ),
    );
    if (!hasChildren) return row;
    final submenu = active
        ? Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              for (final sub in item.subItems) _row(sub, nested: true),
            ],
          )
        : const SizedBox(width: double.infinity);
    return Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        row,
        if (context.disableAnimations)
          submenu
        else
          AnimatedSize(
            duration: const Duration(milliseconds: 260),
            curve: _spring,
            alignment: Alignment.topCenter,
            child: submenu,
          ),
      ],
    );
  }

  @override
  Widget build(BuildContext context) => CallbackShortcuts(
    bindings: {
      if (expanded != null)
        const SingleActivator(LogicalKeyboardKey.escape): () =>
            setState(() => expanded = null),
    },
    child: MkGlassPanel(
      style: LiquidGlassStyle.menu(context.colorScheme),
      rim: LiquidGlassRim.menu(context.colorScheme),
      child: Material(
        type: MaterialType.transparency,
        child: SizedBox(
          width: 244,
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(6),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [for (final item in widget.items) _row(item)],
            ),
          ),
        ),
      ),
    ),
  );
}
