import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../services/project_coordinator.dart';
import '../state/codegen_provider.dart';
import '../state/project_provider.dart';

export 'web_beforeunload_stub.dart'
    if (dart.library.js_interop) 'web_beforeunload_web.dart';

/// 供窗口事件、Web 刷新和 Riverpod 服务同步读取当前工程的离开条件。
bool hasUnsavedChanges(Object ref) {
  final read = switch (ref) {
    Ref() => ref.read,
    WidgetRef() => ref.read,
    ProviderContainer() => ref.read,
    _ => throw ArgumentError.value(ref, 'ref'),
  };
  return read(projectProvider).hasOpenProject &&
      (read(projectProvider).isDirty || read(codegenProvider).isDirty);
}

/// 导航与工程替换共用同一个协调器锁。取消、保存失败或已有操作时返回 false。
Future<bool> guardUnsavedAction(
  BuildContext context, {
  required String actionLabel,
  required FutureOr<void> Function() onContinue,
  bool clearProjectOnDiscard = false,
}) => ProviderScope.containerOf(context, listen: false)
    .read(projectCoordinatorProvider)
    .guardUnsavedAction(
      context,
      actionLabel: actionLabel,
      onContinue: onContinue,
      clearProjectOnDiscard: clearProjectOnDiscard,
    );

/// 原生关闭请求根据回执 accept 或 cancel。
Future<bool> confirmWindowCloseWithGuard(BuildContext context) =>
    guardUnsavedAction(context, actionLabel: '退出', onContinue: () {});

/// Shell 持有路由；仅在用户选择丢弃后关闭当前工程。
Future<bool> navigateToLaunchpadWithGuard(
  BuildContext context, {
  required FutureOr<void> Function() onContinue,
}) => guardUnsavedAction(
  context,
  actionLabel: '返回大厅',
  clearProjectOnDiscard: true,
  onContinue: onContinue,
);
