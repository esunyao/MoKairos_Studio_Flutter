import 'dart:convert';

import 'codegen_models.dart';

/// 与编辑器一致，从通用 C 预设和空的 main 流程开始。
CodegenProfile createDefaultProfile() =>
    const CodegenProfile(preset: 'generic-c', flows: {'main': FlowGraph()});

final _bareKey = RegExp(r'^[A-Za-z0-9_-]+$');
String _quote(String value) => jsonEncode(value).replaceAll('\x7f', r'\u007f');
String _key(String key) => _bareKey.hasMatch(key) ? key : _quote(key);

// Web 上 2 和 2.0 共用同一数值表示。任意 JSON 参数用规范十进制，
// 只有 schema 声明为 f64 的坐标需要显式保留浮点形式。
String _number(num value, {bool coordinate = false}) {
  if (!value.isFinite) throw FormatException('TOML 需要有限数值', value);
  if (value == 0 && value.isNegative) return '-0.0';
  final text = value.toString();
  final digits = text.endsWith('.0')
      ? text.substring(0, text.length - 2)
      : text;
  if (digits.contains('.') || digits.contains('e')) return digits;
  // TOML 的整数范围为 i64。更大的浮点整数值仍写为浮点字面量。
  final integer = BigInt.parse(digits);
  if (coordinate || integer < _minTomlInt || integer > _maxTomlInt) {
    return '$digits.0';
  }
  return digits;
}

final _minTomlInt = -(BigInt.one << 63);
final _maxTomlInt = (BigInt.one << 63) - BigInt.one;

String _position(List<double> position) {
  if (position.length != 2) throw FormatException('坐标需要两个数值', position);
  return '[${position.map((v) => _number(v, coordinate: true)).join(', ')}]';
}

/// TOML 没有 null；可省略的节点 params 由调用方省略，嵌套的 null 明确报错。
String _value(Object? value) {
  switch (value) {
    case String():
      return _quote(value);
    case bool():
      return value.toString();
    case num():
      return _number(value);
    case List():
      return '[${value.map(_value).join(', ')}]';
    case Map<String, dynamic>():
      return _inline(value, sort: true);
    default:
      throw FormatException('该参数无法无损写入 TOML', value);
  }
}

String _inline(Map<String, dynamic> fields, {bool sort = false}) {
  final keys = fields.keys.toList();
  if (sort) keys.sort();
  return '{ ${keys.map((k) => '${_key(k)} = ${_value(fields[k])}').join(', ')} }';
}

String _reference(Map<String, dynamic> ref) =>
    _inline({...ref}..removeWhere((k, v) => k == 'optional' && v == false));

/// 固定字段顺序与换行，字典按键排序，数组保留编辑顺序。
String serializeProfileToToml(CodegenProfile profile) {
  final lines = <String>[];
  void fields(Map<String, dynamic> fields, {bool references = false}) {
    for (final entry in fields.entries) {
      final value = entry.value;
      final encoded = references && value is Map<String, dynamic>
          ? _reference(value)
          : _value(value);
      lines.add('${entry.key} = $encoded');
    }
  }

  void table(String header, Map<String, dynamic> values) {
    lines.add('');
    lines.add(header);
    fields(values, references: true);
  }

  fields({
    'schema': profile.schema,
    if (profile.preset != null) 'preset': profile.preset,
    'base': profile.base,
    'mode': profile.mode.name,
    'prefix': profile.prefix,
    'cpp_wrapper': profile.cppWrapper,
    'text_encoding': profile.textEncoding.name,
    'frames': profile.frames,
    if (profile.startFrame != null) 'start_frame': profile.startFrame,
    'custom_hooks': profile.customHooks,
  });
  for (final symbol in profile.symbols) {
    table('[[symbols]]', symbol.toJson());
  }
  final transport = profile.transport.toJson();
  if (profile.transport.kind == TransportKind.payload) {
    // 默认模式由 Rust 恢复；保留未激活分支里的自定义设置以支持切换模式。
    transport.removeWhere(
      (k, v) =>
          (k == 'crc8' || k == 'crc16') && v == 'builtin' ||
          k == 'seq' && v == 'own',
    );
  }
  table('[transport]', transport);
  table('[runtime]', profile.runtime.toJson());
  for (final rule in profile.bind) {
    table('[[bind]]', rule.toJson());
  }
  for (final endpoint in profile.api) {
    table('[[api]]', endpoint.toJson());
  }
  for (final id in profile.flows.keys.toList()..sort()) {
    final graph = profile.flows[id]!;
    lines.add('');
    lines.add('[flows.${_key(id)}]');
    void array(String name, Iterable<String> rows) {
      lines.add('$name = [\n  ${rows.join(',\n  ')}\n]');
    }

    array(
      'nodes',
      graph.nodes.map((node) {
        final fields = [
          'id = ${_quote(node.id)}',
          'kind = ${_quote(node.kind)}',
          if (node.ref != null) 'ref = ${_quote(node.ref!)}',
          if (node.label != null) 'label = ${_quote(node.label!)}',
          if (node.params != null) 'params = ${_value(node.params)}',
          if (node.position != null) 'position = ${_position(node.position!)}',
        ];
        return '{ ${fields.join(', ')} }';
      }),
    );
    array('edges', graph.edges.map((e) => _inline(e.toJson())));
    if (graph.layout.isNotEmpty) {
      final entries = [
        for (final key in graph.layout.keys.toList()..sort())
          '${_key(key)} = ${_position(graph.layout[key]!)}',
      ];
      lines.add('layout = { ${entries.join(', ')} }');
    }
  }
  return '${lines.join('\n')}\n';
}

/// 包括任意层级的 params 与 layout，供编辑操作独立修改。
FlowGraph cloneFlowGraph(FlowGraph? graph) => graph == null
    ? const FlowGraph()
    : FlowGraph.fromJson(jsonDecode(jsonEncode(graph)) as Map<String, dynamic>);

SymbolRef normalizeSymbolRef([SymbolRef? raw]) => raw ?? const SymbolRef();

List<T> _upsert<T>(List<T> items, T value, bool Function(T) matches) {
  final result = [...items];
  final index = result.indexWhere(matches);
  if (index < 0) {
    result.add(value);
  } else {
    result[index] = value;
  }
  return result;
}

CodegenProfile updateProfileSymbol(
  CodegenProfile profile,
  SymbolDecl symbol, [
  String? originalId,
]) => profile.copyWith(
  symbols: _upsert(
    profile.symbols,
    symbol,
    (s) => s.id == (originalId ?? symbol.id),
  ),
);
CodegenProfile upsertBindRule(CodegenProfile profile, BindRule rule) =>
    profile.copyWith(
      bind: _upsert(profile.bind, rule, (r) => r.target == rule.target),
    );
CodegenProfile upsertApiEndpoint(
  CodegenProfile profile,
  ApiEndpoint endpoint,
) => profile.copyWith(
  api: _upsert(profile.api, endpoint, (e) => e.name == endpoint.name),
);

/// 使用 Rust 源文件字节偏移，而非 Dart 的 UTF-16 字符索引。
String sliceUtf8Bytes(String text, int startByte, int endByte) {
  final bytes = utf8.encode(text);
  final start = startByte.clamp(0, bytes.length);
  final end = endByte.clamp(start, bytes.length);
  return utf8.decode(bytes.sublist(start, end), allowMalformed: true);
}

/// 在编辑时报告前缀和 mapping 模式必填引用的问题。
List<CodegenDiagnostic> validateProfileLightweight(CodegenProfile profile) {
  final result = <CodegenDiagnostic>[];
  void error(String code, String location, String message) => result.add(
    CodegenDiagnostic(
      severity: 'error',
      code: code,
      location: location,
      message: message,
    ),
  );
  final prefix = profile.prefix.trim();
  const reserved = {'ui', 'crc', 'protocol', 'frame', 'referee'};
  if (!RegExp(r'^[a-z][a-z0-9_]{0,23}$').hasMatch(prefix) ||
      prefix.startsWith('ui_') ||
      reserved.contains(prefix)) {
    error(
      'PROFILE_INVALID_PREFIX',
      'codegen/profile.toml',
      prefix.isEmpty ? '全局符号前缀 prefix 不能为空' : '非法符号前缀 "$prefix"',
    );
  }
  bool missing(SymbolRef? ref) =>
      (ref?.expr ?? '').trim().isEmpty && (ref?.symbol ?? '').trim().isEmpty;
  if (profile.mode == CodegenMode.mapping) {
    final payload = profile.transport.kind == TransportKind.payload;
    final field = payload ? 'transport.send' : 'transport.write';
    if (missing(payload ? profile.transport.send : profile.transport.write)) {
      error('PROFILE_MISSING_TRANSPORT', field, 'Mapping 模式必须填写 $field');
    }
    if (missing(profile.runtime.robotId)) {
      error(
        'PROFILE_MISSING_ROBOT_ID',
        'runtime.robot_id',
        'Mapping 模式必须填写 runtime.robot_id',
      );
    }
  }
  return result;
}
