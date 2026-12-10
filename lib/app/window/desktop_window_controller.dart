import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:window_manager/window_manager.dart' as native;

/// 原生请求只在事件回调期间有效，异步确认持有 defer 返回的决策对象。
class DesktopWindowController extends ChangeNotifier {
  native.Window? _window;
  native.ListenerId? _listener;
  bool _closing = false;
  bool _allowNextClose = false;
  String? _title;

  void attach({
    required bool Function() hasUnsaved,
    required Future<bool> Function() confirmClose,
  }) {
    if (kIsWeb) return;
    try {
      final window = native.WindowManager.instance.getCurrent();
      if (window == null) return;
      _window = window;
      _listener = window.addListener((event) {
        if (event case native.WindowCloseRequestedEvent(:final request)) {
          // 系统强制结束会话只通知监听者，此时已无法推迟关闭。
          if (!request.isCancelable) return;
          if (_allowNextClose) {
            _allowNextClose = false;
            return;
          }
          if (_closing) {
            request.cancel();
            return;
          }
          if (!hasUnsaved()) return;
          final decision = request.defer();
          if (decision == null) request.cancel();
          _closing = true;
          unawaited(_resolveClose(window, decision, confirmClose));
        } else if (event is native.WindowRestoredEvent ||
            event is native.WindowMaximizedEvent) {
          notifyListeners();
        }
      });
      window.titleBarStyle = native.TitleBarStyle.hidden;
      window.minimumSize = native.SizeToNative(const Size(1024, 720))
          .toNative();
    } catch (error) {
      debugPrint('原生窗口初始化：$error');
    }
  }

  Future<void> _resolveClose(
    native.Window window,
    native.EventDecision? decision,
    Future<bool> Function() confirm,
  ) async {
    try {
      if (!await confirm() || _window == null) {
        decision?.cancel();
      } else if (decision != null) {
        decision.accept();
      } else {
        _allowNextClose = true;
        if (!window.close()) _allowNextClose = false;
      }
    } catch (error) {
      decision?.cancel();
      debugPrint('原生关闭确认：$error');
    } finally {
      _closing = false;
    }
  }

  void setTitle(String title) {
    if (_window == null || title == _title) return;
    try {
      _window!.title = title;
      _title = title;
    } catch (error) {
      debugPrint('更新窗口标题：$error');
    }
  }

  Widget dragArea(Widget child) => _window == null
      ? child
      : native.DragToMoveArea(window: _window, child: child);

  Widget captionButtons(Brightness brightness) {
    final window = _window;
    if (window == null || defaultTargetPlatform == TargetPlatform.macOS) {
      return const SizedBox.shrink();
    }
    return ListenableBuilder(
      listenable: this,
      builder: (_, _) {
        try {
          return Row(
            mainAxisSize: MainAxisSize.min,
            children: [
              native.WindowCaptionButton.minimize(
                brightness: brightness,
                onPressed: () => _action(window.minimize),
              ),
              native.MaximizeButtonArea(
                window: window,
                child: window.isMaximized
                    ? native.WindowCaptionButton.unmaximize(
                        brightness: brightness,
                        onPressed: () => _action(window.unmaximize),
                      )
                    : native.WindowCaptionButton.maximize(
                        brightness: brightness,
                        onPressed: () => _action(window.maximize),
                      ),
              ),
              native.WindowCaptionButton.close(
                brightness: brightness,
                onPressed: () => _action(window.close),
              ),
            ],
          );
        } catch (error) {
          debugPrint('读取窗口按钮状态：$error');
          return const SizedBox.shrink();
        }
      },
    );
  }

  void _action(void Function() operation) {
    try {
      operation();
    } catch (error) {
      debugPrint('窗口控制：$error');
    }
  }

  @override
  void dispose() {
    final id = _listener;
    if (id != null) _action(() => _window?.removeListener(id));
    _window = null;
    super.dispose();
  }
}
