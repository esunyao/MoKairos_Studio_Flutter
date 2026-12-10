import 'dart:js_interop';

@JS('window.addEventListener')
external void _addEventListener(JSString name, JSFunction listener);

@JS('window.removeEventListener')
external void _removeEventListener(JSString name, JSFunction listener);

extension type _BeforeUnloadEvent(JSObject _) implements JSObject {
  external void preventDefault();
  external set returnValue(JSString value);
}

/// 每次刷新或关闭时读取当前脏状态，返回注销同一监听器的回调。
void Function() registerWebBeforeUnload(bool Function() hasUnsavedChanges) {
  final name = 'beforeunload'.toJS;
  final listener = ((_BeforeUnloadEvent event) {
    if (hasUnsavedChanges()) {
      event.preventDefault();
      event.returnValue = ''.toJS;
    }
  }).toJS;
  _addEventListener(name, listener);
  return () => _removeEventListener(name, listener);
}
