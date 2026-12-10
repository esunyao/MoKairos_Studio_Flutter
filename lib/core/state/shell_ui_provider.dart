import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

final shellUiProvider = NotifierProvider<ShellUiNotifier, ShellUiState>(
  ShellUiNotifier.new,
);

/// 只记录外壳面板的可见状态。
@immutable
final class ShellUiState {
  const ShellUiState({this.versionDrawerOpen = false});
  final bool versionDrawerOpen;
  ShellUiState copyWith({bool? versionDrawerOpen}) => ShellUiState(
    versionDrawerOpen: versionDrawerOpen ?? this.versionDrawerOpen,
  );
}

final class ShellUiNotifier extends Notifier<ShellUiState> {
  @override
  ShellUiState build() => const ShellUiState();

  void setVersionDrawerOpen(bool open) =>
      state = state.copyWith(versionDrawerOpen: open);
  void toggleVersionDrawer() => setVersionDrawerOpen(!state.versionDrawerOpen);
}
