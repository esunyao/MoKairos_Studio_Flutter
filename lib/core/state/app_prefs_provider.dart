import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:mokairos_protocol/mokairos_protocol.dart' show TeamSide;
import 'package:mokairos_ui/mokairos_ui.dart' show MkGlassMode, MkGlassSettings;

import '../storage/prefs_storage.dart';

final appPrefsProvider = NotifierProvider<AppPrefsNotifier, AppPrefsState>(
  AppPrefsNotifier.new,
);

@immutable
final class AppPrefsState {
  const AppPrefsState({
    this.themeMode = ThemeMode.dark,
    this.glassSettings = const MkGlassSettings(),
    this.authorName = 'Designer',
    this.defaultPreviewTeam = TeamSide.red,
  });
  final ThemeMode themeMode;
  final MkGlassSettings glassSettings;
  final String authorName;
  final TeamSide defaultPreviewTeam;

  AppPrefsState copyWith({
    ThemeMode? themeMode,
    MkGlassSettings? glassSettings,
    String? authorName,
    TeamSide? defaultPreviewTeam,
  }) => AppPrefsState(
    themeMode: themeMode ?? this.themeMode,
    glassSettings: glassSettings ?? this.glassSettings,
    authorName: authorName ?? this.authorName,
    defaultPreviewTeam: defaultPreviewTeam ?? this.defaultPreviewTeam,
  );
}

/// 先展示默认值，读取期间的手动修改按键保留；写盘失败仍可继续编辑。
final class AppPrefsNotifier extends Notifier<AppPrefsState> {
  static const _theme = 'mokairos.themeMode';
  static const _glass = 'mokairos.glassMode';
  static const _refraction = 'mokairos.glassRefractionScale';
  static const _blur = 'mokairos.glassBlurScale';
  static const _tint = 'mokairos.glassTintOpacityScale';
  static const _author = 'mokairos.authorName';
  static const _team = 'mokairos.defaultPreviewTeam';

  final _edited = <String>{};
  final _writes = PreferenceWriteQueue();
  Future<void>? _hydration;
  @override
  AppPrefsState build() => const AppPrefsState();

  Future<void> hydrate() => _hydration ??= _load();
  Future<void> _load() async {
    final storage = ref.read(prefsStorageProvider);
    Future<String?> string(String key) =>
        readPreference(() => storage.getString(key));
    Future<double?> number(String key) =>
        readPreference(() => storage.getDouble(key));
    final (theme, mode, refraction, blur, tint, author, team) = await (
      string(_theme),
      string(_glass),
      number(_refraction),
      number(_blur),
      number(_tint),
      string(_author),
      string(_team),
    ).wait;
    if (!ref.mounted) return;
    final current = state.glassSettings;
    state = state.copyWith(
      themeMode: _edited.contains(_theme)
          ? state.themeMode
          : theme == 'light'
          ? ThemeMode.light
          : ThemeMode.dark,
      glassSettings: MkGlassSettings(
        mode: _edited.contains(_glass)
            ? current.mode
            : MkGlassMode.values.where((m) => m.name == mode).firstOrNull ??
                  MkGlassMode.ultra,
        refractionScale: _edited.contains(_refraction)
            ? current.refractionScale
            : _scale(refraction),
        blurScale: _edited.contains(_blur) ? current.blurScale : _scale(blur),
        tintOpacityScale: _edited.contains(_tint)
            ? current.tintOpacityScale
            : _scale(tint),
      ),
      authorName: _edited.contains(_author) ? state.authorName : _name(author),
      defaultPreviewTeam: _edited.contains(_team)
          ? state.defaultPreviewTeam
          : team == 'blue'
          ? TeamSide.blue
          : TeamSide.red,
    );
  }

  static double _scale(double? value) =>
      value != null && value.isFinite ? value.clamp(0.5, 1.5) : 1;
  static String _name(String? name) =>
      name == null || name.trim().isEmpty ? 'Designer' : name.trim();

  Future<void> _saveString(String key, String value) {
    _edited.add(key);
    final storage = ref.read(prefsStorageProvider);
    return _writes.enqueue(() => storage.setString(key, value));
  }

  Future<void> setThemeMode(ThemeMode mode) {
    final selected = mode == ThemeMode.light ? ThemeMode.light : ThemeMode.dark;
    state = state.copyWith(themeMode: selected);
    return _saveString(_theme, selected.name);
  }

  Future<void> toggleThemeMode() => setThemeMode(
    state.themeMode == ThemeMode.dark ? ThemeMode.light : ThemeMode.dark,
  );

  Future<void> cycleGlassMode() {
    final current = state.glassSettings;
    final next = switch (current.mode) {
      MkGlassMode.ultra => MkGlassMode.standard,
      MkGlassMode.standard => MkGlassMode.off,
      MkGlassMode.off => MkGlassMode.ultra,
    };
    state = state.copyWith(
      glassSettings: MkGlassSettings(
        mode: next,
        refractionScale: current.refractionScale,
        blurScale: current.blurScale,
        tintOpacityScale: current.tintOpacityScale,
      ),
    );
    return _saveString(_glass, next.name);
  }

  Future<void> updateGlassSettings(MkGlassSettings settings) async {
    final normalized = MkGlassSettings(
      mode: settings.mode,
      refractionScale: _scale(settings.refractionScale),
      blurScale: _scale(settings.blurScale),
      tintOpacityScale: _scale(settings.tintOpacityScale),
    );
    state = state.copyWith(glassSettings: normalized);
    _edited.addAll([_refraction, _blur, _tint]);
    final storage = ref.read(prefsStorageProvider);
    await Future.wait([
      _saveString(_glass, normalized.mode.name),
      for (final (key, value) in [
        (_refraction, normalized.refractionScale),
        (_blur, normalized.blurScale),
        (_tint, normalized.tintOpacityScale),
      ])
        _writes.enqueue(() => storage.setDouble(key, value)),
    ]);
  }

  Future<void> resetGlassSettings() =>
      updateGlassSettings(const MkGlassSettings());
  Future<void> setAuthorName(String value) {
    state = state.copyWith(authorName: _name(value));
    return _saveString(_author, state.authorName);
  }

  Future<void> setDefaultPreviewTeam(TeamSide value) {
    state = state.copyWith(defaultPreviewTeam: value);
    return _saveString(_team, value.name);
  }
}
