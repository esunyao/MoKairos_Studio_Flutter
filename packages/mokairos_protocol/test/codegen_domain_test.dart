// 分工要求测试直接引用模块文件，公共导出由维护者集成。
// ignore_for_file: avoid_relative_lib_imports

import 'dart:convert';

import 'package:test/test.dart';

import '../lib/src/codegen/codegen_models.dart';
import '../lib/src/codegen/node_registry.dart';
import '../lib/src/codegen/profile_serializer.dart';
import '../lib/src/protocol/models.dart';

void main() {
  test('默认配置的完整 TOML 文本与固定期望逐字符一致', () {
    // 空数组内部保留两个缩进空格；显式写出以免编辑器清理行尾空白。
    const expected = '''schema = 1
preset = "generic-c"
base = "official"
mode = "api"
prefix = "mk_hud"
cpp_wrapper = false
text_encoding = "utf8"
frames = []
custom_hooks = false

[transport]
kind = "payload"
max_frame = 128

[runtime]
min_interval_ms = 34
clear_layers_on_start = false

[flows.main]
nodes = [
\x20\x20
]
edges = [
\x20\x20
]
''';
    expect(serializeProfileToToml(createDefaultProfile()), equals(expected));
  });

  test('VM 与 Web 共用坐标和嵌套 JSON 数值的 TOML 字面量', () {
    const graph = FlowGraph(
      nodes: [
        FlowNode(
          id: 'n',
          kind: 'const',
          position: [-0.0, 2.0],
          params: {
            'values': [2, 2.0, -3.0, 0.125, 1e-7, 1e20, -0.0],
          },
        ),
      ],
      layout: {
        'n': [0.0, 1e-7],
      },
    );
    final toml = serializeProfileToToml(
      const CodegenProfile(flows: {'main': graph}),
    );
    expect(toml, contains('position = [-0.0, 2.0]'));
    expect(toml, contains('layout = { n = [0.0, 1e-7] }'));
    expect(
      toml,
      contains(
        'values = [2, 2, -3, 0.125, 1e-7, 100000000000000000000.0, -0.0]',
      ),
    );
  });

  test('不可表示的参数或坐标拒绝写出', () {
    for (final node in [
      const FlowNode(id: 'n', kind: 'const', params: [null]),
      const FlowNode(id: 'n', kind: 'const', params: double.nan),
      const FlowNode(id: 'n', kind: 'const', position: [0, double.infinity]),
      const FlowNode(id: 'n', kind: 'const', position: [1]),
    ]) {
      expect(
        () => serializeProfileToToml(
          CodegenProfile(
            flows: {
              'main': FlowGraph(nodes: [node]),
            },
          ),
        ),
        throwsFormatException,
      );
    }
  });

  test('配置保留 Serde 默认值、未标记联合及 snake_case 键', () {
    final p = CodegenProfile.fromJson({
      'cpp_wrapper': true,
      'text_encoding': 'utf16le',
      'start_frame': 'main',
      'transport': {
        'crc16': {
          'symbol': 'checksum',
          'lang': 'cpp',
          'decl': 'unsigned checksum();',
          'optional': true,
        },
      },
      'runtime': {
        'robot_id': {'expr': 'station.id'},
      },
      'bind': [
        {
          'target': 'level.value',
          'source': {'symbol': 'battery'},
          'period_ms': 0,
          'on_change': false,
        },
      ],
    });
    final raw = p.toJson();
    expect(raw['cpp_wrapper'], true);
    expect(raw.containsKey('preset'), false);
    expect(raw['transport'], {
      'kind': 'payload',
      'crc8': 'builtin',
      'crc16': {
        'symbol': 'checksum',
        'lang': 'cpp',
        'decl': 'unsigned checksum();',
        'optional': true,
      },
      'seq': 'own',
      'max_frame': 128,
    });
    expect(p.transport.crc16, isA<ModeRef>());
    expect(p.transport.seq, isA<ModeValue>());
    expect(p.runtime.minIntervalMs, 34);
    expect(CodegenProfile.fromJson(jsonDecode(jsonEncode(p))).toJson(), raw);
    expect(
      serializeProfileToToml(p),
      contains(
        'crc16 = { symbol = "checksum", lang = "cpp", decl = "unsigned checksum();", optional = true }',
      ),
    );
  });

  test('TOML 排序字典、保留数组顺序、布局与缺省 params', () {
    const source = FlowNode(id: 'input', kind: 'const', position: [1.5, 2.0]);
    final graph = FlowGraph(
      nodes: [
        source,
        const FlowNode(
          id: 'out',
          kind: 'graphic_sink',
          params: {'单位': '%', 'a': '"\n'},
        ),
      ],
      layout: {
        'input': [1.5, 2.0],
      },
      edges: const [FlowEdge(from: 'input.out', to: 'out.in')],
    );
    final a = createDefaultProfile().copyWith(
      flows: {'电量 "A"': graph, 'main': const FlowGraph()},
    );
    final b = a.copyWith(flows: {'main': const FlowGraph(), '电量 "A"': graph});
    final toml = serializeProfileToToml(a);
    expect(serializeProfileToToml(b), toml);
    expect(toml, contains(r'[flows."电量 \"A\""]'));
    expect(
      toml,
      contains('{ id = "input", kind = "const", position = [1.5, 2.0] }'),
    );
    expect(toml, contains('layout = { input = [1.5, 2.0] }'));
    expect(toml, contains(r'params = { a = "\"\n", "单位" = "%" }'));
    expect(toml, endsWith('\n'));
    expect(source.toJson()['params'], isNull);
    final copy = cloneFlowGraph(graph);
    copy.layout['input']![0] = -1;
    expect(graph.layout['input']!.first, 1.5);
  });

  test('代码块的三个标签及导出结果均保留 Rust camelCase 字段', () {
    final fn = {
      'name': 'level',
      'returnType': 'float',
      'portReturn': 'float',
      'params': [
        {'name': 'raw', 'cType': 'int32_t', 'portType': 'int32'},
      ],
      'wireable': true,
      'startByte': 5,
      'endByte': 30,
      'bodyStartByte': 22,
      'bodyEndByte': 30,
      'startLine': 2,
    };
    final raw = {
      'path': 'battery.c',
      'blocks': [
        {'kind': 'verbatim', 'startByte': 0, 'endByte': 2},
        {
          'kind': 'declaration',
          'startByte': 2,
          'endByte': 5,
          'preview': 'int a;',
        },
        {'kind': 'function', 'startByte': 5, 'endByte': 30, 'function': fn},
      ],
      'functions': [fn],
      'diagnostics': [],
    };
    final parsed = ParsedCodeFile.fromJson(raw);
    expect(parsed.toJson(), raw);
    expect(parsed.blocks.last, isA<FunctionCodeBlock>());
    expect(
      () => CodeBlock.fromJson({'kind': 'unknown'}),
      throwsFormatException,
    );
    final exported = {
      'targetDir': 'build',
      'writtenFiles': ['meter.c'],
      'customScaffoldPath': null,
      'customScaffoldCreated': false,
      'diagnostics': [],
    };
    expect(ExportSourcesResult.fromJson(exported).toJson(), exported);
  });

  test('按图元类型枚举目标，变量名为空时使用短名', () {
    final document = MkuiDocument.fromJson({
      'schemaVersion': 1,
      'projectId': 'p',
      'name': '监测',
      'description': '',
      'robotRole': 'custom',
      'activeFrameId': 'main',
      'createdAt': '',
      'updatedAt': '',
      'frames': [
        {
          'id': 'main',
          'name': '状态',
          'groups': [],
          'graphics': [
            for (final kind in [
              'line',
              'rect',
              'int',
              'float',
              'text',
              'circle',
            ])
              {
                'kind': kind,
                'id': kind,
                'figureName': kind.substring(0, 1),
                'displayName': kind,
                if (kind == 'line') 'varKey': 'battery',
                'groupId': 'g',
                'layer': 0,
                'color': 1,
                'lineWidth': 2,
                'visible': true,
                'locked': false,
                'dynamic': true,
                'startX': 1,
                'startY': 2,
                'endX': 3,
                'endY': 4,
                'x': 1,
                'y': 2,
                'fontSize': 12,
                'value': 1,
                'text': 'OK',
                'centerX': 1,
                'centerY': 1,
                'radius': 4,
              },
          ],
        },
      ],
    });
    final options = collectGraphicTargetOptions(document);
    expect(
      options
          .where((o) => o.field != 'color' && o.field != 'visible')
          .map((o) => (o.target, o.valueType)),
      [
        ('battery.percent', FlowValueType.float),
        ('r.percent', FlowValueType.float),
        ('i.value', FlowValueType.int32),
        ('f.value', FlowValueType.float),
        ('t.text', FlowValueType.text),
      ],
    );
    expect(options.where((o) => o.field == 'visible').length, 6);
    expect(options.first.label, '状态 / line (battery) · 比例(percent)');
  });

  test('目录列出十种变换，端口遵守类型、符号和函数参数', () {
    expect(transformNodeTemplates.map((t) => t.kind).toSet(), {
      'scale_offset',
      'clamp',
      'remap',
      'threshold_color',
      'round_int',
      'compare',
      'logic',
      'mux',
      'edge',
      'text_select',
    });
    for (final template in transformNodeTemplates) {
      final ports = getNodePorts(
        FlowNode(id: 'n', kind: template.kind, params: template.defaultParams),
      );
      expect(ports.inputs, isNotEmpty);
      expect(ports.outputs, isNotEmpty);
    }
    expect(
      getNodePorts(
        const FlowNode(id: 'n', kind: 'logic', params: {'op': 'not'}),
      ).inputs.length,
      1,
    );
    expect(
      getNodePorts(
        const FlowNode(id: 'n', kind: 'symbol_source', ref: 'symbol:level'),
        symbolTypes: {'level': FlowValueType.int32},
      ).outputs.single.type,
      'int32',
    );
    expect(
      getNodePorts(
        const FlowNode(
          id: 'n',
          kind: 'api_entry',
          params: {
            'args': [
              {'name': 'on', 'type': 'bool'},
            ],
          },
        ),
      ).outputs.single.id,
      'arg0',
    );
    expect(
      getNodePorts(
        const FlowNode(id: 'n', kind: 'code_fn', ref: 'get'),
        codeFunctions: {
          'get': const CodeFunctionInfo(
            name: 'get',
            returnType: 'float',
            portReturn: FlowValueType.float,
            params: [
              CodeParam(
                name: 'raw',
                cType: 'int',
                portType: FlowValueType.bool,
              ),
            ],
            wireable: true,
            startByte: 0,
            endByte: 0,
            bodyStartByte: 0,
            bodyEndByte: 0,
            startLine: 1,
          ),
        },
      ).inputs.single.type,
      'bool',
    );
  });

  test('候选边检查端口方向、数值拓宽、类型不匹配与间接环', () {
    const graph = FlowGraph(
      nodes: [
        FlowNode(id: 'a', kind: 'clamp'),
        FlowNode(id: 'b', kind: 'round_int'),
        FlowNode(id: 'c', kind: 'clamp'),
        FlowNode(id: 'd', kind: 'text_select'),
      ],
      edges: [
        FlowEdge(from: 'a.out', to: 'b.in'),
        FlowEdge(from: 'b.out', to: 'c.in'),
      ],
    );
    expect(
      validateFlowEdgeCandidate(
        graph,
        const FlowEdge(from: 'b', to: 'd'),
      ).valid,
      true,
    );
    expect(
      validateFlowEdgeCandidate(
        graph,
        const FlowEdge(from: 'b', to: 'c'),
      ).valid,
      true,
    );
    expect(
      validateFlowEdgeCandidate(
        graph,
        const FlowEdge(from: 'a', to: 'd'),
      ).reason,
      contains('类型不匹配'),
    );
    expect(
      validateFlowEdgeCandidate(
        graph,
        const FlowEdge(from: 'c', to: 'a'),
      ).reason,
      contains('环路'),
    );
    expect(
      validateFlowEdgeCandidate(
        graph,
        const FlowEdge(from: 'a.in', to: 'c'),
      ).reason,
      '端口不存在',
    );
    expect(
      validateFlowEdgeCandidate(
        graph,
        const FlowEdge(from: 'x', to: 'c'),
      ).valid,
      false,
    );
  });

  test('编辑符号、绑定与 API 时替换原槽位并保留原配置', () {
    const ref = SymbolRef(symbol: 'read_level');
    const sym = SymbolDecl(id: 'level', type: FlowValueType.float, ref: ref);
    final a = updateProfileSymbol(createDefaultProfile(), sym);
    final b = updateProfileSymbol(
      a,
      const SymbolDecl(id: 'voltage', type: FlowValueType.float, ref: ref),
      'level',
    );
    expect(a.symbols.single.id, 'level');
    expect(b.symbols.single.id, 'voltage');
    const rule = BindRule(target: 'battery.percent', source: ref);
    final c = upsertBindRule(upsertBindRule(b, rule), rule);
    const api = ApiEndpoint(
      target: 'battery.percent',
      name: 'set_level',
      type: FlowValueType.float,
    );
    final d = upsertApiEndpoint(upsertApiEndpoint(c, api), api);
    expect(d.bind, [rule]);
    expect(d.api, [api]);
    expect(normalizeSymbolRef().lang, SymbolLang.c);
  });

  test('UTF-8 偏移支持中文注释、拆字和越界输入', () {
    const source = '// 电量🔋\nfloat read();';
    final start = utf8.encode('// 电量🔋\n').length;
    expect(sliceUtf8Bytes(source, start, 999), 'float read();');
    expect(sliceUtf8Bytes(source, -10, 3), '// ');
    expect(sliceUtf8Bytes(source, 3, 4), '�');
    expect(sliceUtf8Bytes(source, 6, 3), '');
  });

  test('轻量校验给出前缀、传输与运行时字段的精确位置', () {
    expect(validateProfileLightweight(createDefaultProfile()), isEmpty);
    for (final kind in TransportKind.values) {
      final p = CodegenProfile(
        prefix: 'ui_private',
        mode: CodegenMode.mapping,
        transport: TransportConfig(kind: kind),
      );
      expect(validateProfileLightweight(p).map((d) => d.location), [
        'codegen/profile.toml',
        kind == TransportKind.frame ? 'transport.write' : 'transport.send',
        'runtime.robot_id',
      ]);
    }
    expect(
      validateProfileLightweight(
        const CodegenProfile(
          mode: CodegenMode.mapping,
          transport: TransportConfig(send: SymbolRef(expr: 'send()')),
          runtime: RuntimeConfig(robotId: SymbolRef(symbol: 'device_id')),
        ),
      ),
      isEmpty,
    );
  });
}
