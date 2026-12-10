import 'dart:async';

import 'package:flutter/gestures.dart' show GestureBinding;
import 'package:material_ui/material_ui.dart';

import '../glass/liquid_glass.dart';
import '../theme/mk_surface.dart';

enum MkToastTone { info, success, warn, error }

class MkToastAction {
  const MkToastAction({required this.label, required this.onPressed});

  final String label;
  final VoidCallback onPressed;
}

class _Toast {
  _Toast(
    this.id,
    this.tone,
    this.title,
    this.description,
    this.duration,
    this.action,
  );

  final int id;
  final MkToastTone tone;
  final String title;
  final String? description;
  final Duration duration;
  final MkToastAction? action;
  final elapsed = GestureBinding.instance.samplingClock.stopwatch();
  Timer? timer;

  Duration get remaining => duration - elapsed.elapsed;
  double get progress =>
      (remaining.inMicroseconds / duration.inMicroseconds).clamp(0.0, 1.0);

  void stop() {
    elapsed.stop();
    timer?.cancel();
    timer = null;
  }
}

/// 持有通知队列与独立倒计时。时长为零的通知保留到手动关闭。
class MkToastController extends ChangeNotifier {
  final _items = <_Toast>[];
  int _nextId = 0;

  int show({
    required String title,
    MkToastTone tone = MkToastTone.info,
    String? description,
    Duration? duration,
    MkToastAction? action,
  }) {
    if (_items.length == 4) _items.removeAt(0).stop();
    final item = _Toast(
      _nextId++,
      tone,
      title,
      description,
      duration ??
          Duration(milliseconds: tone == MkToastTone.error ? 5200 : 3800),
      action,
    );
    _items.add(item);
    _start(item);
    notifyListeners();
    return item.id;
  }

  void _start(_Toast item) {
    if (item.duration <= Duration.zero) return;
    item.elapsed.start();
    item.timer = Timer(item.remaining, () => dismiss(item.id));
  }

  void _hover(_Toast item, bool paused) {
    if (!_items.contains(item) || item.duration <= Duration.zero) return;
    if (paused == item.elapsed.isRunning) {
      if (paused) {
        item.stop();
      } else {
        _start(item);
      }
      notifyListeners();
    }
  }

  void dismiss(int id) {
    final index = _items.indexWhere((item) => item.id == id);
    if (index < 0) return;
    _items.removeAt(index).stop();
    notifyListeners();
  }

  @override
  void dispose() {
    for (final item in _items) {
      item.stop();
    }
    super.dispose();
  }
}

/// 全局通知门面。使用最近的宿主，让不同窗口的通知互相独立。
abstract final class MkToast {
  static int show(
    BuildContext context, {
    required String title,
    MkToastTone tone = MkToastTone.info,
    String? description,
    Duration? duration,
    MkToastAction? action,
  }) => MkToastHost.of(context).show(
    tone: tone,
    title: title,
    description: description,
    duration: duration,
    action: action,
  );

  static int info(
    BuildContext context, {
    required String title,
    String? description,
    Duration? duration,
    MkToastAction? action,
  }) => show(
    context,
    title: title,
    description: description,
    duration: duration,
    action: action,
  );

  static int success(
    BuildContext context, {
    required String title,
    String? description,
    Duration? duration,
    MkToastAction? action,
  }) => show(
    context,
    tone: MkToastTone.success,
    title: title,
    description: description,
    duration: duration,
    action: action,
  );

  static int warn(
    BuildContext context, {
    required String title,
    String? description,
    Duration? duration,
    MkToastAction? action,
  }) => show(
    context,
    tone: MkToastTone.warn,
    title: title,
    description: description,
    duration: duration,
    action: action,
  );

  static int error(
    BuildContext context, {
    required String title,
    String? description,
    Duration? duration,
    MkToastAction? action,
  }) => show(
    context,
    tone: MkToastTone.error,
    title: title,
    description: description,
    duration: duration,
    action: action,
  );
}

/// 在应用内容之上、右下安全区内展示最多四条通知。
class MkToastHost extends StatefulWidget {
  const MkToastHost({super.key, required this.child, this.controller});
  final Widget child;
  final MkToastController? controller;

  static MkToastController of(BuildContext context) {
    final host = context.findAncestorStateOfType<_MkToastHostState>();
    if (host == null) throw FlutterError('请在应用内容外包裹 MkToastHost。');
    return host.controller;
  }

  @override
  State<MkToastHost> createState() => _MkToastHostState();
}

class _MkToastHostState extends State<MkToastHost> {
  MkToastController? _owned;
  MkToastController get controller =>
      widget.controller ?? (_owned ??= MkToastController());

  @override
  void didUpdateWidget(MkToastHost oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.controller != widget.controller) {
      _owned?.dispose();
      _owned = null;
    }
  }

  @override
  void dispose() {
    _owned?.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Stack(
    fit: StackFit.expand,
    children: [
      widget.child,
      Overlay.wrap(
        child: SafeArea(
          minimum: const EdgeInsets.all(16),
          child: Align(
            alignment: Alignment.bottomRight,
            child: ElevatedSurfaceTheme(
              child: ListenableBuilder(
                listenable: controller,
                builder: (context, _) => SingleChildScrollView(
                  reverse: true,
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    spacing: 8,
                    children: [
                      for (final item in controller._items)
                        _ToastCard(
                          key: ObjectKey(item),
                          item: item,
                          controller: controller,
                        ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    ],
  );
}

class _ToastCard extends StatelessWidget {
  const _ToastCard({super.key, required this.item, required this.controller});
  final _Toast item;
  final MkToastController controller;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final tokens = context.mkTokens;
    final (color, icon) = switch (item.tone) {
      MkToastTone.info => (theme.colorScheme.primary, Icons.info_outline),
      MkToastTone.success => (tokens.statusOk, Icons.check_circle_outline),
      MkToastTone.warn => (tokens.statusWarn, Icons.warning_amber_rounded),
      MkToastTone.error => (tokens.statusError, Icons.error_outline),
    };
    final action = item.action;
    return MouseRegion(
      onEnter: (_) => controller._hover(item, true),
      onExit: (_) => controller._hover(item, false),
      child: SizedBox(
        width: 356,
        child: MkGlassPanel(
          child: Material(
            type: MaterialType.transparency,
            child: Stack(
              children: [
                Positioned(
                  left: 4,
                  top: 8,
                  bottom: 8,
                  width: 3,
                  child: ColoredBox(color: color),
                ),
                Padding(
                  padding: const EdgeInsets.fromLTRB(14, 10, 8, 10),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Icon(
                        icon,
                        size: 18,
                        color: color,
                        semanticLabel: switch (item.tone) {
                          MkToastTone.info => '提示',
                          MkToastTone.success => '成功',
                          MkToastTone.warn => '警告',
                          MkToastTone.error => '错误',
                        },
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Semantics(
                          liveRegion: true,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                item.title,
                                style: theme.textTheme.titleSmall,
                              ),
                              if (item.description case final description?)
                                Text(
                                  description,
                                  style: theme.textTheme.bodySmall,
                                ),
                              if (action != null)
                                TextButton(
                                  onPressed: () {
                                    controller.dismiss(item.id);
                                    action.onPressed();
                                  },
                                  child: Text(action.label),
                                ),
                            ],
                          ),
                        ),
                      ),
                      IconButton(
                        tooltip: '关闭提示',
                        iconSize: 16,
                        visualDensity: VisualDensity.compact,
                        onPressed: () => controller.dismiss(item.id),
                        icon: const Icon(Icons.close),
                      ),
                    ],
                  ),
                ),
                if (item.duration > Duration.zero)
                  Positioned(
                    left: 10,
                    right: 10,
                    bottom: 0,
                    child: item.elapsed.isRunning
                        ? TweenAnimationBuilder<double>(
                            tween: Tween(begin: item.progress, end: 0),
                            duration: item.remaining.isNegative
                                ? Duration.zero
                                : item.remaining,
                            builder: (_, value, _) => _progress(value, color),
                          )
                        : _progress(item.progress, color),
                  ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  Widget _progress(double value, Color color) => LinearProgressIndicator(
    value: value,
    minHeight: 2,
    color: color,
    backgroundColor: const Color(0x00000000),
  );
}
