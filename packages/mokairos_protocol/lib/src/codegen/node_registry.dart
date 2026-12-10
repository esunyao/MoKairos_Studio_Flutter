import 'codegen_models.dart';

/// 编辑器端口，type 为协议值类型名或通配符 any。
final class FlowPortMeta {
  const FlowPortMeta(this.id, this.label, this.type);
  final String id;
  final String label;
  final String type;
}

final class FlowNodeTemplate {
  const FlowNodeTemplate(
    this.kind,
    this.title,
    this.subtitle,
    this.defaultParams,
  );
  final String kind;
  String get category => 'transform';
  final String title;
  final String subtitle;
  final Map<String, Object?> defaultParams;
}

/// 外部流程编辑器的端口配色。
const portTypeHexColors = {
  'int32': '#38bdf8',
  'float': '#22c55e',
  'bool': '#f59e0b',
  'color': '#c084fc',
  'text': '#f472b6',
  'any': '#94a3b8',
};

const transformNodeTemplates = [
  FlowNodeTemplate('scale_offset', '缩放偏移', 'x * k + b', {'k': 1.0, 'b': 0.0}),
  FlowNodeTemplate('clamp', '范围限幅', 'clamp(x, lo, hi)', {'lo': 0.0, 'hi': 1.0}),
  FlowNodeTemplate('remap', '区间线性映射', '[in_min..in_max] → [out_min..out_max]', {
    'in_min': 0,
    'in_max': 100,
    'out_min': 0,
    'out_max': 1,
  }),
  FlowNodeTemplate('threshold_color', '阈值变色', '按分段阈值输出协议 9 色', {
    'steps': [
      [0.8, 'green'],
      [0.2, 'orange'],
    ],
    'else': 'pink',
  }),
  FlowNodeTemplate('round_int', '浮点取整', 'float → int32', {}),
  FlowNodeTemplate('compare', '数值比较', 'a > b → bool', {'op': 'gt'}),
  FlowNodeTemplate('logic', '布尔逻辑', 'and / or / not', {'op': 'and'}),
  FlowNodeTemplate('mux', '条件选择 (Mux)', 'cond ? a : b', {}),
  FlowNodeTemplate('edge', '边沿检测', 'rising / falling', {'mode': 'rising'}),
  FlowNodeTemplate('text_select', '状态查表文本', 'int → text', {
    'cases': ['STOP', 'READY', 'ACTIVE'],
    'default': 'UNKNOWN',
  }),
];

bool isPortTypeCompatible(String source, String target) =>
    source == 'any' ||
    target == 'any' ||
    source == target ||
    source == 'int32' && target == 'float';

typedef FlowNodePorts = ({
  List<FlowPortMeta> inputs,
  List<FlowPortMeta> outputs,
});

/// 结合当前符号表、函数签名和目标字段生成端口。
FlowNodePorts getNodePorts(
  FlowNode node, {
  Map<String, FlowValueType> symbolTypes = const {},
  Map<String, CodeFunctionInfo> codeFunctions = const {},
  Map<String, FlowValueType> targetTypes = const {},
}) {
  final params = node.params is Map ? node.params as Map : const {};
  final ref = node.ref ?? '';
  FlowPortMeta out(String label, String type) =>
      FlowPortMeta('out', label, type);
  FlowNodePorts unary(
    String input,
    String inputLabel,
    String output,
    String outputLabel,
  ) => (
    inputs: [FlowPortMeta('in', inputLabel, input)],
    outputs: [out(outputLabel, output)],
  );
  switch (node.kind) {
    case 'symbol_source':
      final id = ref.replaceFirst(RegExp(r'^symbol:'), '');
      return (
        inputs: [],
        outputs: [
          out(id.isEmpty ? '符号值' : id, symbolTypes[id]?.name ?? 'float'),
        ],
      );
    case 'api_entry':
      final args = params['args'];
      final ports = <FlowPortMeta>[];
      if (args is List) {
        for (final (i, arg) in args.indexed) {
          final id = 'arg$i';
          final type = arg is Map ? arg['type'] as String? ?? 'float' : 'float';
          final name = arg is Map ? arg['name'] as String? : null;
          ports.add(
            FlowPortMeta(
              id,
              '${(name ?? '').isEmpty ? id : name} ($type)',
              type,
            ),
          );
        }
      }
      return (inputs: [], outputs: ports);
    case 'const':
      return (
        inputs: [],
        outputs: [out('常量', params['type'] as String? ?? 'float')],
      );
    case 'session_state':
      return (
        inputs: [],
        outputs: [
          ref == 'robot_id'
              ? out('robot_id', 'int32')
              : out('is_ready', 'bool'),
        ],
      );
    case 'scale_offset':
    case 'clamp':
    case 'remap':
      return unary('float', 'in', 'float', 'out');
    case 'threshold_color':
      return unary('float', '数值', 'color', '颜色');
    case 'round_int':
      return unary('float', 'float', 'int32', 'int32');
    case 'compare':
      return (
        inputs: const [
          FlowPortMeta('a', 'a', 'float'),
          FlowPortMeta('b', 'b', 'float'),
        ],
        outputs: [out('bool', 'bool')],
      );
    case 'logic':
      return (
        inputs: [
          const FlowPortMeta('a', 'a', 'bool'),
          if (params['op'] != 'not') const FlowPortMeta('b', 'b', 'bool'),
        ],
        outputs: [out('bool', 'bool')],
      );
    case 'mux':
      return (
        inputs: const [
          FlowPortMeta('cond', 'cond', 'bool'),
          FlowPortMeta('a', '真分支 a', 'any'),
          FlowPortMeta('b', '假分支 b', 'any'),
        ],
        outputs: [out('out', 'any')],
      );
    case 'edge':
      return unary('bool', 'bool', 'bool', '脉冲');
    case 'text_select':
      return unary('int32', '索引', 'text', '文本');
    case 'code_fn':
      final fn = codeFunctions[ref];
      if (fn == null) {
        return (
          inputs: const [FlowPortMeta('p0', '缺失函数', 'any')],
          outputs: [out('out', 'any')],
        );
      }
      return (
        inputs: [
          for (final (i, p) in fn.params.indexed)
            FlowPortMeta(
              p.name.isEmpty ? 'p$i' : p.name,
              p.name,
              p.portType?.name ?? 'any',
            ),
        ],
        outputs: [out(fn.returnType, fn.portReturn?.name ?? 'any')],
      );
    case 'graphic_sink':
      return (
        inputs: [
          FlowPortMeta(
            'in',
            ref.isEmpty ? '目标字段' : ref,
            targetTypes[ref]?.name ?? 'any',
          ),
        ],
        outputs: [],
      );
    default:
      return unary('any', 'in', 'any', 'out');
  }
}

(String, String) _endpoint(String value, String fallback) {
  final dot = value.indexOf('.');
  return dot == -1
      ? (value, fallback)
      : (value.substring(0, dot), value.substring(dot + 1));
}

/// 从终点查找起点，可达即表示新增边会闭环。
bool wouldCreateCycle(FlowGraph graph, String fromNode, String toNode) {
  final next = <String, List<String>>{};
  for (final edge in graph.edges) {
    (next[_endpoint(edge.from, 'out').$1] ??= []).add(
      _endpoint(edge.to, 'in').$1,
    );
  }
  final pending = [toNode];
  final seen = <String>{};
  while (pending.isNotEmpty) {
    final id = pending.removeLast();
    if (id == fromNode) return true;
    if (seen.add(id)) pending.addAll(next[id] ?? const []);
  }
  return false;
}

({bool valid, String? reason}) validateFlowEdgeCandidate(
  FlowGraph graph,
  FlowEdge edge, {
  Map<String, FlowValueType> symbolTypes = const {},
  Map<String, CodeFunctionInfo> codeFunctions = const {},
  Map<String, FlowValueType> targetTypes = const {},
}) {
  final (from, output) = _endpoint(edge.from, 'out');
  final (to, input) = _endpoint(edge.to, 'in');
  final source = graph.nodes.where((n) => n.id == from).firstOrNull;
  final target = graph.nodes.where((n) => n.id == to).firstOrNull;
  if (source == null || target == null) {
    return (valid: false, reason: '找不到起止节点');
  }
  if (wouldCreateCycle(graph, from, to)) {
    return (valid: false, reason: '连线会形成环路（节点图必须为 DAG）');
  }
  FlowNodePorts ports(FlowNode n) => getNodePorts(
    n,
    symbolTypes: symbolTypes,
    codeFunctions: codeFunctions,
    targetTypes: targetTypes,
  );
  final src = ports(source).outputs.where((p) => p.id == output).firstOrNull;
  final dst = ports(target).inputs.where((p) => p.id == input).firstOrNull;
  if (src == null || dst == null) return (valid: false, reason: '端口不存在');
  if (!isPortTypeCompatible(src.type, dst.type)) {
    return (valid: false, reason: '类型不匹配：${src.type} 不能直接连接到 ${dst.type}');
  }
  return (valid: true, reason: null);
}
