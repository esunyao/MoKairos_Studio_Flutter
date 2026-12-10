@TestOn('vm')
library;

import 'dart:convert';

import 'package:mokairos_bridge/mokairos_bridge.dart';
import 'package:mokairos_protocol/mokairos_protocol.dart';
import 'package:test/test.dart';

Map<String, dynamic> _object(String source) =>
    jsonDecode(source) as Map<String, dynamic>;

void main() {
  setUpAll(MokairosBridge.ensureInitialized);

  for (final template in starterTemplates) {
    test('真实 Rust 预检通过 ${template.name}', () async {
      final document = createDocumentFromTemplate(template.id);
      final rust = PreflightReport.fromJson(
        _object(
          await MokairosBridge.protocolPreflight(
            documentJson: jsonEncode(document),
          ),
        ),
      );
      expect(rust.passed, isTrue, reason: jsonEncode(rust.issues));
      expect(rust.errorCount, 0);
      expect(preflightDocument(document).passed, rust.passed);
    });
  }

  test('文本溢出、重复短名和越界色号产生同一组权威错误', () async {
    final raw = _object(
      jsonEncode(createDocumentFromTemplate(StarterTemplateId.batteryGauge)),
    );
    final graphics = raw['frames'][0]['graphics'] as List;
    graphics[0]['text'] = '界' * 11;
    graphics[1]['figureName'] = graphics[0]['figureName'];
    graphics[1]['color'] = 9;
    final document = MkuiDocument.fromJson(raw);
    final rust = PreflightReport.fromJson(
      _object(
        await MokairosBridge.protocolPreflight(
          documentJson: jsonEncode(document),
        ),
      ),
    );
    Set<String> errors(PreflightReport report) => report.issues
        .where((issue) => issue.severity == PreflightSeverity.error)
        .map((issue) => issue.code)
        .toSet();
    expect(errors(rust), {
      'TEXT_UTF8_OVERFLOW',
      'DUPLICATE_FIGURE_NAME',
      'COLOR_OUT_OF_RANGE',
    });
    final dart = preflightDocument(document);
    expect(errors(dart), errors(rust));
    expect(
      dart.issues.where((i) => i.severity == PreflightSeverity.error),
      orderedEquals(rust.issues),
    );
  });

  test('历史三字节短名保留 Rust 查重语义并提示编辑器约束', () async {
    final base = createDocumentFromTemplate(StarterTemplateId.batteryGauge);
    final frame = base.frames.single;
    final document = base.copyWith(
      frames: [
        frame.copyWith(
          graphics: [
            for (final g in frame.graphics) g.copyWith(figureName: '甲'),
          ],
        ),
      ],
    );
    final rust = PreflightReport.fromJson(
      _object(
        await MokairosBridge.protocolPreflight(
          documentJson: jsonEncode(document),
        ),
      ),
    );
    final dart = preflightDocument(document);
    expect(rust.issues.single.code, 'DUPLICATE_FIGURE_NAME');
    expect(
      dart.issues.where((i) => i.code == 'DUPLICATE_FIGURE_NAME'),
      orderedEquals(rust.issues),
    );
    expect(
      dart.issues.where((i) => i.code == 'FIGURE_NAME_NOT_VISIBLE_ASCII'),
      hasLength(2),
    );
  });

  test('Dart 完整配置经 TOML 和 Rust 解析逐字段往返', () async {
    const flow = '电量 换算';
    final profile = CodegenProfile.fromJson({
      'schema': 1,
      'prefix': 'meter',
      'mode': 'mapping',
      'symbols': [
        {
          'id': 'level',
          'label': '电量',
          'type': 'float',
          'ref': {'symbol': 'read_level'},
        },
      ],
      'transport': {
        'kind': 'frame',
        'write': {'symbol': 'write_bytes'},
        'crc8': 'builtin',
        'crc16': {'symbol': 'calc_crc16'},
        'seq': 'own',
        'max_frame': 128,
      },
      'runtime': {
        'min_interval_ms': 50,
        'clear_layers_on_start': true,
        'now_ms': {'symbol': 'clock_ms'},
      },
      'bind': [
        {
          'target': 'battery.percent',
          'source': {'symbol': 'read_level'},
          'flow': flow,
          'period_ms': 50,
          'on_change': false,
        },
      ],
      'api': [
        {
          'target': 'battery.percent',
          'name': 'set_level',
          'type': 'float',
          'group': 'Battery',
          'public': true,
        },
      ],
      'flows': {
        flow: {
          'nodes': [
            {
              'id': 'input',
              'kind': 'symbol',
              'ref': 'level',
              'position': [10.5, 20.0],
            },
            {
              'id': 'output',
              'kind': 'target',
              'params': {'unit': '百分比'},
            },
          ],
          'edges': [
            {'id': 'edge', 'from': 'input.out', 'to': 'output.in'},
          ],
          'layout': {
            'input': [10.5, 20.0],
          },
        },
      },
    });
    final toml = serializeProfileToToml(profile);
    final raw = _object(
      await MokairosBridge.codegenParseProfile(profileToml: toml),
    );
    expect(raw, profile.toJson());
    expect(CodegenProfile.fromJson(raw).toJson(), raw);
  });

  test('三套 Rust 预设可无损反序列化', () async {
    final raw = (jsonDecode(await MokairosBridge.codegenLoadPresets()) as List)
        .cast<Map<String, dynamic>>();
    final presets = raw.map(CodegenPresetInfo.fromJson).toList();
    expect(
      presets.map((p) => p.id),
      unorderedEquals(['generic-c', 'uicrm-new', 'uicrm-legacy']),
    );
    expect(presets.map((p) => p.toJson()).toList(), raw);
  });

  test('内存 MKUI 归档经真实动态库保存、打开后文档深值相等', () async {
    final document = createDocumentFromTemplate(
      StarterTemplateId.attitudeDisplay,
    );
    const file = 'attitude.mkui';
    final saved = await MokairosBridge.projectSaveMkuiBytes(
      virtualName: file,
      documentJson: jsonEncode(document),
    );
    final opened = OpenedMkuiProject.fromJson(
      _object(
        await MokairosBridge.projectOpenMkuiBytes(
          mkuiBytes: saved.bytes,
          virtualName: file,
        ),
      ),
    );
    expect(opened.document, document);
    expect(opened.document.toJson(), document.toJson());
  });
}
