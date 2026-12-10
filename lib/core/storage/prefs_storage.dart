import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:shared_preferences/shared_preferences.dart';

final prefsStorageProvider = Provider<MkPrefsStorage>(
  (ref) => SharedPrefsStorage(),
);

/// 只暴露本里程碑使用的两种标量，测试可替换为内存实现。
abstract interface class MkPrefsStorage {
  Future<String?> getString(String key);
  Future<double?> getDouble(String key);
  Future<void> setString(String key, String value);
  Future<void> setDouble(String key, double value);
}

final class SharedPrefsStorage implements MkPrefsStorage {
  // 延迟创建以便没有注册原生插件的宿主也能启动。
  late final _prefs = SharedPreferencesAsync();

  @override
  Future<String?> getString(String key) async => _prefs.getString(key);
  @override
  Future<double?> getDouble(String key) async => _prefs.getDouble(key);
  @override
  Future<void> setString(String key, String value) async =>
      _prefs.setString(key, value);
  @override
  Future<void> setDouble(String key, double value) async =>
      _prefs.setDouble(key, value);
}

/// 损坏的键或不可用的存储只影响该项偏好。
Future<T?> readPreference<T>(Future<T?> Function() read) async {
  try {
    return await read();
  } catch (_) {
    return null;
  }
}

/// 按提交顺序持久化，慢写入不会覆盖用户的下一次调整。
class PreferenceWriteQueue {
  Future<void> _tail = Future.value();
  Future<void> enqueue(Future<void> Function() write) {
    return _tail = _tail.then((_) => write()).catchError((Object _) {
      // 配额不足或插件不可用时仍保留本次会话内的选择。
    });
  }
}
