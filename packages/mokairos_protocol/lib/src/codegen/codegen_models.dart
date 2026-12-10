import '../protocol/models.dart'
    show
        MkuiDocument,
        LineGraphic,
        RectGraphic,
        IntGraphic,
        FloatGraphic,
        TextGraphic;

enum CodegenMode { mapping, api }

enum TransportKind { payload, frame }

enum SymbolLang { c, cpp }

enum ProfileTextEncoding { utf8, utf16le }

enum FlowValueType { int32, float, bool, color, text }

List<double> _position(Object? value) {
  if (value case [num x, num y]) return [x.toDouble(), y.toDouble()];
  throw FormatException('坐标需要两个数值', value);
}

/// Rust 未标记联合，兼容内置模式字符串与符号对象。
sealed class ModeOrRef {
  const ModeOrRef();
  const factory ModeOrRef.mode(String value) = ModeValue;
  const factory ModeOrRef.ref(SymbolRef value) = ModeRef;
  factory ModeOrRef.fromJson(Object? value) => switch (value) {
    String mode => ModeValue(mode),
    Map<String, dynamic> ref => ModeRef(SymbolRef.fromJson(ref)),
    _ => throw FormatException('无效的模式或符号引用', value),
  };
  Object toJson();
}

final class ModeValue extends ModeOrRef {
  const ModeValue(this.value);
  final String value;
  @override
  String toJson() => value;
}

final class ModeRef extends ModeOrRef {
  const ModeRef(this.value);
  final SymbolRef value;
  @override
  Map<String, dynamic> toJson() => value.toJson();
}

/// 源文件中左闭右开的 UTF-8 字节区间。
sealed class CodeBlock {
  const CodeBlock();
  int get startByte;
  int get endByte;
  factory CodeBlock.fromJson(Map<String, dynamic> json) =>
      switch (json['kind']) {
        'function' => FunctionCodeBlock.fromJson(json),
        'declaration' => DeclarationCodeBlock.fromJson(json),
        'verbatim' => VerbatimCodeBlock.fromJson(json),
        final kind => throw FormatException('未知代码块类型', kind),
      };
  Map<String, dynamic> toJson();
}

final class SymbolRef {
  const SymbolRef({
    this.symbol,
    this.expr,
    this.lang = SymbolLang.c,
    this.include,
    this.decl,
    this.optional = false,
  });
  final String? symbol;
  final String? expr;
  final SymbolLang lang;
  final String? include;
  final String? decl;
  final bool optional;
  factory SymbolRef.fromJson(Map<String, dynamic> json) => SymbolRef(
    symbol: json['symbol'] as String?,
    expr: json['expr'] as String?,
    lang: json['lang'] == null
        ? SymbolLang.c
        : SymbolLang.values.byName(json['lang'] as String),
    include: json['include'] as String?,
    decl: json['decl'] as String?,
    optional: json['optional'] == null ? false : json['optional'] as bool,
  );
  Map<String, dynamic> toJson() => {
    if (symbol != null) 'symbol': symbol,
    if (expr != null) 'expr': expr,
    'lang': lang.name,
    if (include != null) 'include': include,
    if (decl != null) 'decl': decl,
    'optional': optional,
  };
}

final class SymbolDecl {
  const SymbolDecl({
    required this.id,
    this.label = '',
    required this.type,
    required this.ref,
  });
  final String id;
  final String label;
  final FlowValueType type;
  final SymbolRef ref;
  factory SymbolDecl.fromJson(Map<String, dynamic> json) => SymbolDecl(
    id: json['id'] as String,
    label: json['label'] == null ? '' : json['label'] as String,
    type: FlowValueType.values.byName(json['type'] as String),
    ref: SymbolRef.fromJson(json['ref'] as Map<String, dynamic>),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'label': label,
    'type': type.name,
    'ref': ref.toJson(),
  };
}

final class TransportConfig {
  const TransportConfig({
    this.kind = TransportKind.payload,
    this.send,
    this.sendOk,
    this.write,
    this.crc8 = const ModeOrRef.mode('builtin'),
    this.crc16 = const ModeOrRef.mode('builtin'),
    this.seq = const ModeOrRef.mode('own'),
    this.maxFrame = 128,
  });
  final TransportKind kind;
  final SymbolRef? send;
  final String? sendOk;
  final SymbolRef? write;
  final ModeOrRef crc8;
  final ModeOrRef crc16;
  final ModeOrRef seq;
  final int maxFrame;
  factory TransportConfig.fromJson(Map<String, dynamic> json) =>
      TransportConfig(
        kind: json['kind'] == null
            ? TransportKind.payload
            : TransportKind.values.byName(json['kind'] as String),
        send: json['send'] == null
            ? null
            : SymbolRef.fromJson(json['send'] as Map<String, dynamic>),
        sendOk: json['send_ok'] as String?,
        write: json['write'] == null
            ? null
            : SymbolRef.fromJson(json['write'] as Map<String, dynamic>),
        crc8: json['crc8'] == null
            ? const ModeOrRef.mode('builtin')
            : ModeOrRef.fromJson(json['crc8']),
        crc16: json['crc16'] == null
            ? const ModeOrRef.mode('builtin')
            : ModeOrRef.fromJson(json['crc16']),
        seq: json['seq'] == null
            ? const ModeOrRef.mode('own')
            : ModeOrRef.fromJson(json['seq']),
        maxFrame: json['max_frame'] == null ? 128 : json['max_frame'] as int,
      );
  Map<String, dynamic> toJson() => {
    'kind': kind.name,
    if (send != null) 'send': send!.toJson(),
    if (sendOk != null) 'send_ok': sendOk,
    if (write != null) 'write': write!.toJson(),
    'crc8': crc8.toJson(),
    'crc16': crc16.toJson(),
    'seq': seq.toJson(),
    'max_frame': maxFrame,
  };
}

final class RuntimeConfig {
  const RuntimeConfig({
    this.minIntervalMs = 34,
    this.clearLayersOnStart = false,
    this.robotId,
    this.online,
    this.nowMs,
    this.portReady,
    this.lock,
    this.unlock,
  });
  final int minIntervalMs;
  final bool clearLayersOnStart;
  final SymbolRef? robotId;
  final SymbolRef? online;
  final SymbolRef? nowMs;
  final SymbolRef? portReady;
  final SymbolRef? lock;
  final SymbolRef? unlock;
  factory RuntimeConfig.fromJson(Map<String, dynamic> json) => RuntimeConfig(
    minIntervalMs: json['min_interval_ms'] == null
        ? 34
        : json['min_interval_ms'] as int,
    clearLayersOnStart: json['clear_layers_on_start'] == null
        ? false
        : json['clear_layers_on_start'] as bool,
    robotId: json['robot_id'] == null
        ? null
        : SymbolRef.fromJson(json['robot_id'] as Map<String, dynamic>),
    online: json['online'] == null
        ? null
        : SymbolRef.fromJson(json['online'] as Map<String, dynamic>),
    nowMs: json['now_ms'] == null
        ? null
        : SymbolRef.fromJson(json['now_ms'] as Map<String, dynamic>),
    portReady: json['port_ready'] == null
        ? null
        : SymbolRef.fromJson(json['port_ready'] as Map<String, dynamic>),
    lock: json['lock'] == null
        ? null
        : SymbolRef.fromJson(json['lock'] as Map<String, dynamic>),
    unlock: json['unlock'] == null
        ? null
        : SymbolRef.fromJson(json['unlock'] as Map<String, dynamic>),
  );
  Map<String, dynamic> toJson() => {
    'min_interval_ms': minIntervalMs,
    'clear_layers_on_start': clearLayersOnStart,
    if (robotId != null) 'robot_id': robotId!.toJson(),
    if (online != null) 'online': online!.toJson(),
    if (nowMs != null) 'now_ms': nowMs!.toJson(),
    if (portReady != null) 'port_ready': portReady!.toJson(),
    if (lock != null) 'lock': lock!.toJson(),
    if (unlock != null) 'unlock': unlock!.toJson(),
  };
}

final class BindRule {
  const BindRule({
    required this.target,
    required this.source,
    this.flow,
    this.periodMs,
    this.onChange = true,
  });
  final String target;
  final SymbolRef source;
  final String? flow;
  final int? periodMs;
  final bool onChange;
  factory BindRule.fromJson(Map<String, dynamic> json) => BindRule(
    target: json['target'] as String,
    source: SymbolRef.fromJson(json['source'] as Map<String, dynamic>),
    flow: json['flow'] as String?,
    periodMs: json['period_ms'] as int?,
    onChange: json['on_change'] == null ? true : json['on_change'] as bool,
  );
  Map<String, dynamic> toJson() => {
    'target': target,
    'source': source.toJson(),
    if (flow != null) 'flow': flow,
    if (periodMs != null) 'period_ms': periodMs,
    'on_change': onChange,
  };
}

final class ApiEndpoint {
  const ApiEndpoint({
    required this.target,
    required this.name,
    required this.type,
    this.group = '',
    this.public = true,
  });
  final String target;
  final String name;
  final FlowValueType type;
  final String group;
  final bool public;
  factory ApiEndpoint.fromJson(Map<String, dynamic> json) => ApiEndpoint(
    target: json['target'] as String,
    name: json['name'] as String,
    type: FlowValueType.values.byName(json['type'] as String),
    group: json['group'] == null ? '' : json['group'] as String,
    public: json['public'] == null ? true : json['public'] as bool,
  );
  Map<String, dynamic> toJson() => {
    'target': target,
    'name': name,
    'type': type.name,
    'group': group,
    'public': public,
  };
}

final class FlowNode {
  const FlowNode({
    required this.id,
    required this.kind,
    this.ref,
    this.label,
    this.params,
    this.position,
  });
  final String id;
  final String kind;
  final String? ref;
  final String? label;
  final Object? params;
  final List<double>? position;
  factory FlowNode.fromJson(Map<String, dynamic> json) => FlowNode(
    id: json['id'] as String,
    kind: json['kind'] as String,
    ref: json['ref'] as String?,
    label: json['label'] as String?,
    params: json['params'],
    position: json['position'] == null ? null : _position(json['position']),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'kind': kind,
    if (ref != null) 'ref': ref,
    if (label != null) 'label': label,
    'params': params,
    if (position != null) 'position': position,
  };
}

final class FlowEdge {
  const FlowEdge({this.id, required this.from, required this.to});
  final String? id;
  final String from;
  final String to;
  factory FlowEdge.fromJson(Map<String, dynamic> json) => FlowEdge(
    id: json['id'] as String?,
    from: json['from'] as String,
    to: json['to'] as String,
  );
  Map<String, dynamic> toJson() => {
    if (id != null) 'id': id,
    'from': from,
    'to': to,
  };
}

final class FlowGraph {
  const FlowGraph({
    this.nodes = const [],
    this.edges = const [],
    this.layout = const {},
  });
  final List<FlowNode> nodes;
  final List<FlowEdge> edges;
  final Map<String, List<double>> layout;
  factory FlowGraph.fromJson(Map<String, dynamic> json) => FlowGraph(
    nodes: json['nodes'] == null
        ? const []
        : (json['nodes'] as List)
              .map((item) => FlowNode.fromJson(item as Map<String, dynamic>))
              .toList(),
    edges: json['edges'] == null
        ? const []
        : (json['edges'] as List)
              .map((item) => FlowEdge.fromJson(item as Map<String, dynamic>))
              .toList(),
    layout: json['layout'] == null
        ? const {}
        : (json['layout'] as Map<String, dynamic>).map(
            (key, item) => MapEntry(key, _position(item)),
          ),
  );
  Map<String, dynamic> toJson() => {
    'nodes': nodes.map((item) => item.toJson()).toList(),
    'edges': edges.map((item) => item.toJson()).toList(),
    if (layout.isNotEmpty) 'layout': layout,
  };
}

final class CodegenProfile {
  const CodegenProfile({
    this.schema = 1,
    this.preset,
    this.base = 'official',
    this.mode = CodegenMode.api,
    this.prefix = 'mk_hud',
    this.cppWrapper = false,
    this.textEncoding = ProfileTextEncoding.utf8,
    this.frames = const [],
    this.startFrame,
    this.customHooks = false,
    this.symbols = const [],
    this.transport = const TransportConfig(),
    this.runtime = const RuntimeConfig(),
    this.bind = const [],
    this.api = const [],
    this.flows = const {},
  });
  final int schema;
  final String? preset;
  final String base;
  final CodegenMode mode;
  final String prefix;
  final bool cppWrapper;
  final ProfileTextEncoding textEncoding;
  final List<String> frames;
  final String? startFrame;
  final bool customHooks;
  final List<SymbolDecl> symbols;
  final TransportConfig transport;
  final RuntimeConfig runtime;
  final List<BindRule> bind;
  final List<ApiEndpoint> api;
  final Map<String, FlowGraph> flows;
  factory CodegenProfile.fromJson(Map<String, dynamic> json) => CodegenProfile(
    schema: json['schema'] == null ? 1 : json['schema'] as int,
    preset: json['preset'] as String?,
    base: json['base'] == null ? 'official' : json['base'] as String,
    mode: json['mode'] == null
        ? CodegenMode.api
        : CodegenMode.values.byName(json['mode'] as String),
    prefix: json['prefix'] == null ? 'mk_hud' : json['prefix'] as String,
    cppWrapper: json['cpp_wrapper'] == null
        ? false
        : json['cpp_wrapper'] as bool,
    textEncoding: json['text_encoding'] == null
        ? ProfileTextEncoding.utf8
        : ProfileTextEncoding.values.byName(json['text_encoding'] as String),
    frames: json['frames'] == null
        ? const []
        : List<String>.from(json['frames'] as List),
    startFrame: json['start_frame'] as String?,
    customHooks: json['custom_hooks'] == null
        ? false
        : json['custom_hooks'] as bool,
    symbols: json['symbols'] == null
        ? const []
        : (json['symbols'] as List)
              .map((item) => SymbolDecl.fromJson(item as Map<String, dynamic>))
              .toList(),
    transport: json['transport'] == null
        ? const TransportConfig()
        : TransportConfig.fromJson(json['transport'] as Map<String, dynamic>),
    runtime: json['runtime'] == null
        ? const RuntimeConfig()
        : RuntimeConfig.fromJson(json['runtime'] as Map<String, dynamic>),
    bind: json['bind'] == null
        ? const []
        : (json['bind'] as List)
              .map((item) => BindRule.fromJson(item as Map<String, dynamic>))
              .toList(),
    api: json['api'] == null
        ? const []
        : (json['api'] as List)
              .map((item) => ApiEndpoint.fromJson(item as Map<String, dynamic>))
              .toList(),
    flows: json['flows'] == null
        ? const {}
        : (json['flows'] as Map<String, dynamic>).map(
            (key, item) =>
                MapEntry(key, FlowGraph.fromJson(item as Map<String, dynamic>)),
          ),
  );
  Map<String, dynamic> toJson() => {
    'schema': schema,
    if (preset != null) 'preset': preset,
    'base': base,
    'mode': mode.name,
    'prefix': prefix,
    'cpp_wrapper': cppWrapper,
    'text_encoding': textEncoding.name,
    'frames': frames,
    if (startFrame != null) 'start_frame': startFrame,
    'custom_hooks': customHooks,
    'symbols': symbols.map((item) => item.toJson()).toList(),
    'transport': transport.toJson(),
    'runtime': runtime.toJson(),
    'bind': bind.map((item) => item.toJson()).toList(),
    'api': api.map((item) => item.toJson()).toList(),
    'flows': flows.map((key, item) => MapEntry(key, item.toJson())),
  };
  CodegenProfile copyWith({
    int? schema,
    String? preset,
    String? base,
    CodegenMode? mode,
    String? prefix,
    bool? cppWrapper,
    ProfileTextEncoding? textEncoding,
    List<String>? frames,
    String? startFrame,
    bool? customHooks,
    List<SymbolDecl>? symbols,
    TransportConfig? transport,
    RuntimeConfig? runtime,
    List<BindRule>? bind,
    List<ApiEndpoint>? api,
    Map<String, FlowGraph>? flows,
    bool clearPreset = false,
    bool clearStartFrame = false,
  }) => CodegenProfile(
    schema: schema ?? this.schema,
    preset: clearPreset ? null : preset ?? this.preset,
    base: base ?? this.base,
    mode: mode ?? this.mode,
    prefix: prefix ?? this.prefix,
    cppWrapper: cppWrapper ?? this.cppWrapper,
    textEncoding: textEncoding ?? this.textEncoding,
    frames: frames ?? this.frames,
    startFrame: clearStartFrame ? null : startFrame ?? this.startFrame,
    customHooks: customHooks ?? this.customHooks,
    symbols: symbols ?? this.symbols,
    transport: transport ?? this.transport,
    runtime: runtime ?? this.runtime,
    bind: bind ?? this.bind,
    api: api ?? this.api,
    flows: flows ?? this.flows,
  );
}

final class CodegenPresetInfo {
  const CodegenPresetInfo({
    required this.id,
    required this.name,
    required this.description,
    required this.mode,
    required this.transportKind,
    required this.profileToml,
    required this.profile,
  });
  final String id;
  final String name;
  final String description;
  final CodegenMode mode;
  final TransportKind transportKind;
  final String profileToml;
  final CodegenProfile profile;
  factory CodegenPresetInfo.fromJson(
    Map<String, dynamic> json,
  ) => CodegenPresetInfo(
    id: json['id'] as String,
    name: json['name'] as String,
    description: json['description'] as String,
    mode: CodegenMode.values.byName(json['mode'] as String),
    transportKind: TransportKind.values.byName(json['transportKind'] as String),
    profileToml: json['profileToml'] as String,
    profile: CodegenProfile.fromJson(json['profile'] as Map<String, dynamic>),
  );
  Map<String, dynamic> toJson() => {
    'id': id,
    'name': name,
    'description': description,
    'mode': mode.name,
    'transportKind': transportKind.name,
    'profileToml': profileToml,
    'profile': profile.toJson(),
  };
}

final class CodegenDiagnostic {
  const CodegenDiagnostic({
    required this.severity,
    required this.code,
    required this.location,
    required this.message,
    this.detail,
    this.frameId,
    this.graphicId,
    this.flowId,
    this.nodeId,
    this.file,
    this.line,
  });
  final String severity;
  final String code;
  final String location;
  final String message;
  final String? detail;
  final String? frameId;
  final String? graphicId;
  final String? flowId;
  final String? nodeId;
  final String? file;
  final int? line;
  factory CodegenDiagnostic.fromJson(Map<String, dynamic> json) =>
      CodegenDiagnostic(
        severity: json['severity'] as String,
        code: json['code'] as String,
        location: json['location'] as String,
        message: json['message'] as String,
        detail: json['detail'] as String?,
        frameId: json['frameId'] as String?,
        graphicId: json['graphicId'] as String?,
        flowId: json['flowId'] as String?,
        nodeId: json['nodeId'] as String?,
        file: json['file'] as String?,
        line: json['line'] as int?,
      );
  Map<String, dynamic> toJson() => {
    'severity': severity,
    'code': code,
    'location': location,
    'message': message,
    if (detail != null) 'detail': detail,
    if (frameId != null) 'frameId': frameId,
    if (graphicId != null) 'graphicId': graphicId,
    if (flowId != null) 'flowId': flowId,
    if (nodeId != null) 'nodeId': nodeId,
    if (file != null) 'file': file,
    if (line != null) 'line': line,
  };
}

final class CodeParam {
  const CodeParam({required this.name, required this.cType, this.portType});
  final String name;
  final String cType;
  final FlowValueType? portType;
  factory CodeParam.fromJson(Map<String, dynamic> json) => CodeParam(
    name: json['name'] as String,
    cType: json['cType'] as String,
    portType: json['portType'] == null
        ? null
        : FlowValueType.values.byName(json['portType'] as String),
  );
  Map<String, dynamic> toJson() => {
    'name': name,
    'cType': cType,
    if (portType != null) 'portType': portType!.name,
  };
}

final class CodeFunctionInfo {
  const CodeFunctionInfo({
    required this.name,
    required this.returnType,
    this.portReturn,
    required this.params,
    this.docComment,
    required this.wireable,
    this.unsupportedReason,
    required this.startByte,
    required this.endByte,
    required this.bodyStartByte,
    required this.bodyEndByte,
    required this.startLine,
  });
  final String name;
  final String returnType;
  final FlowValueType? portReturn;
  final List<CodeParam> params;
  final String? docComment;
  final bool wireable;
  final String? unsupportedReason;
  final int startByte;
  final int endByte;
  final int bodyStartByte;
  final int bodyEndByte;
  final int startLine;
  factory CodeFunctionInfo.fromJson(Map<String, dynamic> json) =>
      CodeFunctionInfo(
        name: json['name'] as String,
        returnType: json['returnType'] as String,
        portReturn: json['portReturn'] == null
            ? null
            : FlowValueType.values.byName(json['portReturn'] as String),
        params: (json['params'] as List)
            .map((item) => CodeParam.fromJson(item as Map<String, dynamic>))
            .toList(),
        docComment: json['docComment'] as String?,
        wireable: json['wireable'] as bool,
        unsupportedReason: json['unsupportedReason'] as String?,
        startByte: json['startByte'] as int,
        endByte: json['endByte'] as int,
        bodyStartByte: json['bodyStartByte'] as int,
        bodyEndByte: json['bodyEndByte'] as int,
        startLine: json['startLine'] as int,
      );
  Map<String, dynamic> toJson() => {
    'name': name,
    'returnType': returnType,
    if (portReturn != null) 'portReturn': portReturn!.name,
    'params': params.map((item) => item.toJson()).toList(),
    if (docComment != null) 'docComment': docComment,
    'wireable': wireable,
    if (unsupportedReason != null) 'unsupportedReason': unsupportedReason,
    'startByte': startByte,
    'endByte': endByte,
    'bodyStartByte': bodyStartByte,
    'bodyEndByte': bodyEndByte,
    'startLine': startLine,
  };
}

final class ParsedCodeFile {
  const ParsedCodeFile({
    required this.path,
    required this.blocks,
    required this.functions,
    required this.diagnostics,
  });
  final String path;
  final List<CodeBlock> blocks;
  final List<CodeFunctionInfo> functions;
  final List<CodegenDiagnostic> diagnostics;
  factory ParsedCodeFile.fromJson(Map<String, dynamic> json) => ParsedCodeFile(
    path: json['path'] as String,
    blocks: (json['blocks'] as List)
        .map((item) => CodeBlock.fromJson(item as Map<String, dynamic>))
        .toList(),
    functions: (json['functions'] as List)
        .map((item) => CodeFunctionInfo.fromJson(item as Map<String, dynamic>))
        .toList(),
    diagnostics: (json['diagnostics'] as List)
        .map((item) => CodegenDiagnostic.fromJson(item as Map<String, dynamic>))
        .toList(),
  );
  Map<String, dynamic> toJson() => {
    'path': path,
    'blocks': blocks.map((item) => item.toJson()).toList(),
    'functions': functions.map((item) => item.toJson()).toList(),
    'diagnostics': diagnostics.map((item) => item.toJson()).toList(),
  };
}

final class CodeNodeParamSpec {
  const CodeNodeParamSpec({required this.name, required this.type});
  final String name;
  final FlowValueType type;
  factory CodeNodeParamSpec.fromJson(Map<String, dynamic> json) =>
      CodeNodeParamSpec(
        name: json['name'] as String,
        type: FlowValueType.values.byName(json['type'] as String),
      );
  Map<String, dynamic> toJson() => {'name': name, 'type': type.name};
}

final class CodeNodeUpsertSpec {
  const CodeNodeUpsertSpec({
    required this.name,
    this.originalName,
    required this.returnType,
    required this.params,
    this.docComment,
    required this.body,
  });
  final String name;
  final String? originalName;
  final FlowValueType returnType;
  final List<CodeNodeParamSpec> params;
  final String? docComment;
  final String body;
  factory CodeNodeUpsertSpec.fromJson(Map<String, dynamic> json) =>
      CodeNodeUpsertSpec(
        name: json['name'] as String,
        originalName: json['originalName'] as String?,
        returnType: FlowValueType.values.byName(json['returnType'] as String),
        params: (json['params'] as List)
            .map(
              (item) =>
                  CodeNodeParamSpec.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
        docComment: json['docComment'] as String?,
        body: json['body'] as String,
      );
  Map<String, dynamic> toJson() => {
    'name': name,
    if (originalName != null) 'originalName': originalName,
    'returnType': returnType.name,
    'params': params.map((item) => item.toJson()).toList(),
    if (docComment != null) 'docComment': docComment,
    'body': body,
  };
}

final class CodeNodeUpsertResult {
  const CodeNodeUpsertResult({required this.content, required this.parsed});
  final String content;
  final ParsedCodeFile parsed;
  factory CodeNodeUpsertResult.fromJson(Map<String, dynamic> json) =>
      CodeNodeUpsertResult(
        content: json['content'] as String,
        parsed: ParsedCodeFile.fromJson(json['parsed'] as Map<String, dynamic>),
      );
  Map<String, dynamic> toJson() => {
    'content': content,
    'parsed': parsed.toJson(),
  };
}

final class CodegenPreviewResult {
  const CodegenPreviewResult({
    required this.prefix,
    required this.files,
    required this.outputList,
    required this.diagnostics,
  });
  final String prefix;
  final Map<String, String> files;
  final List<String> outputList;
  final List<CodegenDiagnostic> diagnostics;
  factory CodegenPreviewResult.fromJson(Map<String, dynamic> json) =>
      CodegenPreviewResult(
        prefix: json['prefix'] as String,
        files: (json['files'] as Map<String, dynamic>).map(
          (key, item) => MapEntry(key, item as String),
        ),
        outputList: List<String>.from(json['outputList'] as List),
        diagnostics: (json['diagnostics'] as List)
            .map(
              (item) =>
                  CodegenDiagnostic.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
      );
  Map<String, dynamic> toJson() => {
    'prefix': prefix,
    'files': files,
    'outputList': outputList,
    'diagnostics': diagnostics.map((item) => item.toJson()).toList(),
  };
}

final class ExportCmakeResult {
  const ExportCmakeResult({required this.cmakePath, required this.snippet});
  final String cmakePath;
  final String snippet;
  factory ExportCmakeResult.fromJson(Map<String, dynamic> json) =>
      ExportCmakeResult(
        cmakePath: json['cmakePath'] as String,
        snippet: json['snippet'] as String,
      );
  Map<String, dynamic> toJson() => {'cmakePath': cmakePath, 'snippet': snippet};
}

final class ExportSourcesResult {
  const ExportSourcesResult({
    required this.targetDir,
    required this.writtenFiles,
    this.customScaffoldPath,
    required this.customScaffoldCreated,
    required this.diagnostics,
  });
  final String targetDir;
  final List<String> writtenFiles;
  final String? customScaffoldPath;
  final bool customScaffoldCreated;
  final List<CodegenDiagnostic> diagnostics;
  factory ExportSourcesResult.fromJson(Map<String, dynamic> json) =>
      ExportSourcesResult(
        targetDir: json['targetDir'] as String,
        writtenFiles: List<String>.from(json['writtenFiles'] as List),
        customScaffoldPath: json['customScaffoldPath'] as String?,
        customScaffoldCreated: json['customScaffoldCreated'] as bool,
        diagnostics: (json['diagnostics'] as List)
            .map(
              (item) =>
                  CodegenDiagnostic.fromJson(item as Map<String, dynamic>),
            )
            .toList(),
      );
  Map<String, dynamic> toJson() => {
    'targetDir': targetDir,
    'writtenFiles': writtenFiles,
    'customScaffoldPath': customScaffoldPath,
    'customScaffoldCreated': customScaffoldCreated,
    'diagnostics': diagnostics.map((item) => item.toJson()).toList(),
  };
}

final class FunctionCodeBlock extends CodeBlock {
  const FunctionCodeBlock({
    required this.startByte,
    required this.endByte,
    required this.function,
  });
  @override
  final int startByte;
  @override
  final int endByte;
  final CodeFunctionInfo function;
  factory FunctionCodeBlock.fromJson(Map<String, dynamic> json) =>
      FunctionCodeBlock(
        startByte: json['startByte'] as int,
        endByte: json['endByte'] as int,
        function: CodeFunctionInfo.fromJson(
          json['function'] as Map<String, dynamic>,
        ),
      );
  @override
  Map<String, dynamic> toJson() => {
    'kind': 'function',
    'startByte': startByte,
    'endByte': endByte,
    'function': function.toJson(),
  };
}

final class DeclarationCodeBlock extends CodeBlock {
  const DeclarationCodeBlock({
    required this.startByte,
    required this.endByte,
    required this.preview,
  });
  @override
  final int startByte;
  @override
  final int endByte;
  final String preview;
  factory DeclarationCodeBlock.fromJson(Map<String, dynamic> json) =>
      DeclarationCodeBlock(
        startByte: json['startByte'] as int,
        endByte: json['endByte'] as int,
        preview: json['preview'] as String,
      );
  @override
  Map<String, dynamic> toJson() => {
    'kind': 'declaration',
    'startByte': startByte,
    'endByte': endByte,
    'preview': preview,
  };
}

final class VerbatimCodeBlock extends CodeBlock {
  const VerbatimCodeBlock({required this.startByte, required this.endByte});
  @override
  final int startByte;
  @override
  final int endByte;
  factory VerbatimCodeBlock.fromJson(Map<String, dynamic> json) =>
      VerbatimCodeBlock(
        startByte: json['startByte'] as int,
        endByte: json['endByte'] as int,
      );
  @override
  Map<String, dynamic> toJson() => {
    'kind': 'verbatim',
    'startByte': startByte,
    'endByte': endByte,
  };
}

final class DynamicTargetOption {
  const DynamicTargetOption({
    required this.target,
    required this.label,
    required this.frameName,
    required this.graphicId,
    required this.frameId,
    required this.field,
    required this.valueType,
  });
  final String target;
  final String label;
  final String frameName;
  final String graphicId;
  final String frameId;
  final String field;
  final FlowValueType valueType;
  factory DynamicTargetOption.fromJson(Map<String, dynamic> json) =>
      DynamicTargetOption(
        target: json['target'] as String,
        label: json['label'] as String,
        frameName: json['frameName'] as String,
        graphicId: json['graphicId'] as String,
        frameId: json['frameId'] as String,
        field: json['field'] as String,
        valueType: FlowValueType.values.byName(json['valueType'] as String),
      );
  Map<String, dynamic> toJson() => {
    'target': target,
    'label': label,
    'frameName': frameName,
    'graphicId': graphicId,
    'frameId': frameId,
    'field': field,
    'valueType': valueType.name,
  };
}

/// 按画面和图元顺序列出绑定字段；无变量名时使用协议短名。
List<DynamicTargetOption> collectGraphicTargetOptions(MkuiDocument document) {
  final result = <DynamicTargetOption>[];
  for (final frame in document.frames) {
    for (final graphic in frame.graphics) {
      final key = (graphic.varKey ?? '').isEmpty
          ? graphic.figureName
          : graphic.varKey!;
      void add(String field, String label, FlowValueType type) {
        result.add(
          DynamicTargetOption(
            target: '$key.$field',
            label:
                '${frame.name} / ${graphic.displayName} ($key) · $label($field)',
            frameName: frame.name,
            graphicId: graphic.id,
            frameId: frame.id,
            field: field,
            valueType: type,
          ),
        );
      }

      switch (graphic) {
        case LineGraphic() || RectGraphic():
          add('percent', '比例', FlowValueType.float);
        case FloatGraphic():
          add('value', '浮点值', FlowValueType.float);
        case IntGraphic():
          add('value', '整数值', FlowValueType.int32);
        case TextGraphic():
          add('text', '文本', FlowValueType.text);
        default:
          break;
      }
      add('color', '颜色', FlowValueType.color);
      add('visible', '显隐', FlowValueType.bool);
    }
  }
  return result;
}
