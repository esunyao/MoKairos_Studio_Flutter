/// Shell 读 profile、builtinPresets、isDirty；bootstrapMetadata() 异步加载 Rust 元数据。
/// 工程切换 await loadFromArchive(CodegenBundle?)；保存 toBundle() 成功后 markSaved()。
library;

import 'dart:convert';

import 'package:flutter/foundation.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';

import '../services/mkui_engine_gateway.dart';

part 'codegen_snapshot.dart';

enum CodegenSubTab { wizard, nodes, code, exportFiles }

@immutable
class CodegenState {
  CodegenState({
    this.activeSubTab = CodegenSubTab.wizard,
    this.activeFlowId = 'main',
    required this.profile,
    required this.profileToml,
    Map<String, String> codeFiles = const {'nodes.c': '#include <stdint.h>\n'},
    Map<String, String> libOverrides = const {},
    Map<String, ParsedCodeFile> parsedFiles = const {},
    List<CodegenPresetInfo> builtinPresets = const [],
    Map<String, String> builtinBaseTemplates = const {},
    this.previewPrefix = 'mk_hud',
    Map<String, String> previewFiles = const {},
    List<CodegenDiagnostic> previewDiagnostics = const [],
    this.isDirty = false,
  }) : codeFiles = Map.unmodifiable(codeFiles),
       libOverrides = Map.unmodifiable(libOverrides),
       parsedFiles = Map.unmodifiable(parsedFiles),
       builtinPresets = List.unmodifiable(builtinPresets),
       builtinBaseTemplates = Map.unmodifiable(builtinBaseTemplates),
       previewFiles = Map.unmodifiable(previewFiles),
       previewDiagnostics = List.unmodifiable(previewDiagnostics);
  final CodegenSubTab activeSubTab;
  final String activeFlowId;
  final CodegenProfile profile;
  final String profileToml;
  final Map<String, String> codeFiles;
  final Map<String, String> libOverrides;
  final Map<String, ParsedCodeFile> parsedFiles;
  final List<CodegenPresetInfo> builtinPresets;
  final Map<String, String> builtinBaseTemplates;
  final String previewPrefix;
  final Map<String, String> previewFiles;
  final List<CodegenDiagnostic> previewDiagnostics;
  final bool isDirty;
  CodegenState copyWith({
    CodegenSubTab? activeSubTab,
    String? activeFlowId,
    CodegenProfile? profile,
    String? profileToml,
    Map<String, String>? codeFiles,
    Map<String, String>? libOverrides,
    Map<String, ParsedCodeFile>? parsedFiles,
    List<CodegenPresetInfo>? builtinPresets,
    Map<String, String>? builtinBaseTemplates,
    String? previewPrefix,
    Map<String, String>? previewFiles,
    List<CodegenDiagnostic>? previewDiagnostics,
    bool? isDirty,
  }) => CodegenState(
    activeSubTab: activeSubTab ?? this.activeSubTab,
    activeFlowId: activeFlowId ?? this.activeFlowId,
    profile: profile ?? this.profile,
    profileToml: profileToml ?? this.profileToml,
    codeFiles: codeFiles ?? this.codeFiles,
    libOverrides: libOverrides ?? this.libOverrides,
    parsedFiles: parsedFiles ?? this.parsedFiles,
    builtinPresets: builtinPresets ?? this.builtinPresets,
    builtinBaseTemplates: builtinBaseTemplates ?? this.builtinBaseTemplates,
    previewPrefix: previewPrefix ?? this.previewPrefix,
    previewFiles: previewFiles ?? this.previewFiles,
    previewDiagnostics: previewDiagnostics ?? this.previewDiagnostics,
    isDirty: isDirty ?? this.isDirty,
  );
}

final codegenProvider = NotifierProvider<CodegenNotifier, CodegenState>(
  CodegenNotifier.new,
);

/// 已解析且尚未应用的归档，绑定发起解析的工作区和编辑版本。
@immutable
final class PreparedCodegenArchive {
  const PreparedCodegenArchive._(this._owner, this._revision, this._next);
  final CodegenNotifier _owner;
  final int _revision;
  final CodegenState _next;
}

/// 归档全部解析成功后才切换，丢弃过期请求。
class CodegenNotifier extends Notifier<CodegenState> {
  int _revision = 0;
  int _session = 0;
  @override
  CodegenState build() => _defaults();
  CodegenState _defaults() {
    final profile = createDefaultProfile();
    return CodegenState(
      profile: profile,
      profileToml: serializeProfileToToml(profile),
    );
  }

  MkuiEngineGateway get _engine => ref.read(engineGatewayProvider);
  void resetToDefault() {
    _revision++;
    _session++;
    state = _defaults().copyWith(
      builtinPresets: state.builtinPresets,
      builtinBaseTemplates: state.builtinBaseTemplates,
    );
  }

  Future<ParsedCodeFile> _parse(
    String path,
    String content,
    String prefix, [
    MkuiEngineGateway? engine,
  ]) async => _freezeParsed(
    ParsedCodeFile.fromJson(
      jsonDecode(
        await (engine ?? _engine).codegenParseCodefile(
          path: path,
          content: content,
          prefix: prefix,
        ),
      ) as Map<String, dynamic>,
    ),
  );
  Future<Map<String, ParsedCodeFile>> _parseAll(
    Map<String, String> files,
    String prefix, [
    MkuiEngineGateway? engine,
  ]) async => Map.fromEntries(
    await Future.wait(
      files.entries.map(
        (file) async => MapEntry(
          file.key,
          await _parse(file.key, file.value, prefix, engine),
        ),
      ),
    ),
  );

  Future<void> bootstrapMetadata() async {
    final revision = _revision;
    final (presets, templates, parsed) = await (
      _engine.codegenLoadPresets(),
      _engine.codegenLoadBuiltinBaseLib(),
      _parseAll(state.codeFiles, state.profile.prefix),
    ).wait;
    if (!ref.mounted) return;
    state = state.copyWith(
      builtinPresets: [
        for (final item in jsonDecode(presets) as List)
          _freezePreset(
            CodegenPresetInfo.fromJson(item as Map<String, dynamic>),
          ),
      ],
      builtinBaseTemplates: Map<String, String>.from(
        jsonDecode(templates) as Map,
      ),
      parsedFiles: revision == _revision ? parsed : state.parsedFiles,
    );
  }

  Future<PreparedCodegenArchive> prepareArchive(CodegenBundle? bundle) async {
    final revision = ++_revision;
    if (bundle == null) {
      return PreparedCodegenArchive._(this, revision, _defaults());
    }
    final engine = _engine;
    final profile = bundle.profileToml.trim().isEmpty
        ? createDefaultProfile()
        : CodegenProfile.fromJson(
            jsonDecode(
              await _engine.codegenParseProfile(
                profileToml: bundle.profileToml,
              ),
            ) as Map<String, dynamic>,
          );
    final parsed = await _parseAll(bundle.codeFiles, profile.prefix, engine);
    return PreparedCodegenArchive._(
      this,
      revision,
      CodegenState(
        profile: _freezeProfile(profile),
        profileToml: bundle.profileToml,
        codeFiles: bundle.codeFiles,
        libOverrides: bundle.libOverrides,
        parsedFiles: parsed,
        activeFlowId: profile.flows.keys.firstOrNull ?? 'main',
      ),
    );
  }

  /// 过期时抛出异常，避免协调器继续安装与代码包不匹配的文档。
  void applyArchive(PreparedCodegenArchive prepared) {
    if (!ref.mounted ||
        !identical(prepared._owner, this) ||
        prepared._revision != _revision) {
      throw StateError('工作区已变更，归档需要重新加载');
    }
    _session++;
    _revision++;
    state = prepared._next.copyWith(
      builtinPresets: state.builtinPresets,
      builtinBaseTemplates: state.builtinBaseTemplates,
    );
  }

  Future<void> loadFromArchive(CodegenBundle? bundle) async {
    final prepared = await prepareArchive(bundle);
    if (ref.mounted && prepared._revision == _revision) applyArchive(prepared);
  }

  CodegenBundle toBundle() => CodegenBundle(
    profileToml: state.profileToml,
    codeFiles: state.codeFiles,
    libOverrides: state.libOverrides,
  );
  void markSaved() => state = state.copyWith(isDirty: false);
  void setActiveSubTab(CodegenSubTab tab) =>
      state = state.copyWith(activeSubTab: tab);
  void setActiveFlowId(String id) {
    if (state.profile.flows.containsKey(id)) {
      state = state.copyWith(activeFlowId: id);
    }
  }

  void applyPreset(CodegenPresetInfo preset) =>
      updateProfile((_) => preset.profile);
  void updateProfile(CodegenProfile Function(CodegenProfile) edit) {
    final profile = _freezeProfile(edit(state.profile));
    final toml = serializeProfileToToml(profile);
    final prefixChanged = state.profile.prefix != profile.prefix;
    _revision++;
    state = state.copyWith(
      profile: profile,
      profileToml: toml,
      isDirty: true,
      parsedFiles: prefixChanged ? {} : state.parsedFiles,
      activeFlowId: profile.flows.containsKey(state.activeFlowId)
          ? state.activeFlowId
          : profile.flows.keys.firstOrNull ?? 'main',
    );
  }

  void ensureFlowExists(String id) {
    if (!state.profile.flows.containsKey(id)) {
      updateFlowGraph(id, const FlowGraph());
    }
    setActiveFlowId(id);
  }

  void updateFlowGraph(String id, FlowGraph graph) =>
      updateProfile((p) => p.copyWith(flows: {...p.flows, id: graph}));
  void mutateFlowGraph(String id, FlowGraph Function(FlowGraph) edit) =>
      updateFlowGraph(id, edit(state.profile.flows[id] ?? const FlowGraph()));
  void deleteFlowGraph(String id) {
    if (!state.profile.flows.containsKey(id) ||
        state.profile.flows.length <= 1) {
      return;
    }
    updateProfile((p) => p.copyWith(flows: {...p.flows}..remove(id)));
  }

  Future<void> updateCodeFile(
    String path,
    String content, {
    bool syncAst = true,
  }) async {
    _revision++;
    final session = _session, prefix = state.profile.prefix;
    state = state.copyWith(
      codeFiles: {...state.codeFiles, path: content},
      parsedFiles: {...state.parsedFiles}..remove(path),
      isDirty: true,
    );
    if (!syncAst) return;
    final parsed = await _parse(path, content, prefix);
    if (!ref.mounted ||
        session != _session ||
        state.codeFiles[path] != content ||
        state.profile.prefix != prefix) {
      return;
    }
    state = state.copyWith(parsedFiles: {...state.parsedFiles, path: parsed});
  }

  void deleteCodeFile(String path) {
    if (!state.codeFiles.containsKey(path)) return;
    _revision++;
    state = state.copyWith(
      codeFiles: {...state.codeFiles}..remove(path),
      parsedFiles: {...state.parsedFiles}..remove(path),
      isDirty: true,
    );
  }

  void overrideBaseTemplate(String name, String content) {
    _revision++;
    state = state.copyWith(
      libOverrides: {...state.libOverrides, name: content},
      isDirty: true,
    );
  }

  void resetBaseTemplate(String name) {
    if (!state.libOverrides.containsKey(name)) return;
    _revision++;
    state = state.copyWith(
      libOverrides: {...state.libOverrides}..remove(name),
      isDirty: true,
    );
  }

  void setPreviewResult(
    String prefix,
    Map<String, String> files,
    List<CodegenDiagnostic> diagnostics,
  ) => state = state.copyWith(
    previewPrefix: prefix,
    previewFiles: files,
    previewDiagnostics: diagnostics,
  );
}
