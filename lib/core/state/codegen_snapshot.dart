part of 'codegen_provider.dart';

/// 协议模型可接收调用方提供的集合。进入状态前复制并冻结嵌套数据，
/// 避免修改节点参数或解析树时绕开 notifier、TOML 序列化与脏态标记。
Object? _freezeParam(Object? value) => switch (value) {
  Map<String, dynamic> map => Map<String, dynamic>.unmodifiable(
    map.map((k, v) => MapEntry(k, _freezeParam(v))),
  ),
  List list => List<Object?>.unmodifiable(list.map(_freezeParam)),
  _ => value,
};

CodegenProfile _freezeProfile(CodegenProfile p) => p.copyWith(
  frames: List.unmodifiable(p.frames),
  symbols: List.unmodifiable(p.symbols),
  bind: List.unmodifiable(p.bind),
  api: List.unmodifiable(p.api),
  flows: Map.unmodifiable(
    p.flows.map(
      (key, graph) => MapEntry(
        key,
        FlowGraph(
          edges: List.unmodifiable(graph.edges),
          nodes: List.unmodifiable(
            graph.nodes.map(
              (n) => FlowNode(
                id: n.id,
                kind: n.kind,
                ref: n.ref,
                label: n.label,
                params: _freezeParam(n.params),
                position: n.position == null
                    ? null
                    : List.unmodifiable(n.position!),
              ),
            ),
          ),
          layout: Map.unmodifiable(
            graph.layout.map(
              (id, position) =>
                  MapEntry(id, List<double>.unmodifiable(position)),
            ),
          ),
        ),
      ),
    ),
  ),
);

CodegenPresetInfo _freezePreset(CodegenPresetInfo p) => CodegenPresetInfo(
  id: p.id,
  name: p.name,
  description: p.description,
  mode: p.mode,
  transportKind: p.transportKind,
  profileToml: p.profileToml,
  profile: _freezeProfile(p.profile),
);
CodeFunctionInfo _freezeFunction(CodeFunctionInfo f) => CodeFunctionInfo(
  name: f.name,
  returnType: f.returnType,
  portReturn: f.portReturn,
  params: List.unmodifiable(f.params),
  docComment: f.docComment,
  wireable: f.wireable,
  unsupportedReason: f.unsupportedReason,
  startByte: f.startByte,
  endByte: f.endByte,
  bodyStartByte: f.bodyStartByte,
  bodyEndByte: f.bodyEndByte,
  startLine: f.startLine,
);
ParsedCodeFile _freezeParsed(ParsedCodeFile f) => ParsedCodeFile(
  path: f.path,
  diagnostics: List.unmodifiable(f.diagnostics),
  functions: List.unmodifiable(f.functions.map(_freezeFunction)),
  blocks: List.unmodifiable(
    f.blocks.map(
      (b) => b is FunctionCodeBlock
          ? FunctionCodeBlock(
              startByte: b.startByte,
              endByte: b.endByte,
              function: _freezeFunction(b.function),
            )
          : b,
    ),
  ),
);
