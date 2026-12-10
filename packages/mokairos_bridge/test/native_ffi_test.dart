@TestOn('vm')
library;

import 'dart:convert';
import 'dart:io';
import 'dart:typed_data';

import 'package:archive/archive.dart';
import 'package:mokairos_bridge/mokairos_bridge.dart';
import 'package:test/test.dart';

const _name = 'status.mkui';

/// 两版工程只有文本内容不同，回读旧提交可以识别误用当前工作区的实现。
Map<String, dynamic> _document(String text) => {
  'schemaVersion': 1,
  'projectId': 'bridge-test',
  'name': '状态面板',
  'description': '',
  'robotRole': 'infantry_3',
  'activeFrameId': 'main',
  'createdAt': '2026-01-01T00:00:00Z',
  'updatedAt': '2026-01-01T00:00:00Z',
  'frames': [
    {
      'id': 'main',
      'name': 'Main',
      'groups': [
        {
          'id': 'status',
          'name': 'Status',
          'visible': true,
          'locked': false,
          'collapsed': false,
        },
      ],
      'graphics': [
        {
          'kind': 'text',
          'id': 'label',
          'figureName': 'TXT',
          'displayName': '状态',
          'groupId': 'status',
          'layer': 0,
          'color': 8,
          'lineWidth': 2,
          'dynamic': false,
          'visible': true,
          'locked': false,
          'x': 100,
          'y': 200,
          'fontSize': 16,
          'text': text,
        },
      ],
    },
  ],
};

Map<String, dynamic> _object(String json) =>
    jsonDecode(json) as Map<String, dynamic>;

Future<List<Map<String, dynamic>>> _presets() async =>
    (jsonDecode(await MokairosBridge.codegenLoadPresets()) as List)
        .cast<Map<String, dynamic>>();

/// 独立解压 Rust 返回的字节，同时检查各文件的 CRC。
Map<String, Uint8List> _unzip(Uint8List bytes) {
  final files = <String, Uint8List>{};
  for (final entry in ZipDecoder().decodeBytes(bytes).where((e) => e.isFile)) {
    expect(entry.compression, CompressionType.deflate, reason: entry.name);
    final content = entry.content;
    expect(getCrc32(content), entry.crc32, reason: entry.name);
    files[entry.name] = content;
  }
  return files;
}

void main() {
  setUpAll(() async {
    await Future.wait([
      MokairosBridge.ensureInitialized(),
      MokairosBridge.ensureInitialized(),
    ]);
  });

  test('健康探针读取原生 Rust 引擎版本、文档版本和宿主平台', () async {
    final health = await MokairosBridge.bridgeHealthCheck();
    expect(health.engineVersion, matches(RegExp(r'^\d+\.\d+\.\d+')));
    expect(health.schemaVersion, 1);
    expect(health.targetOs, Platform.operatingSystem);
    expect(health.isWasm, isFalse);
  });

  test('Rust 返回三套内置预设及各自的配置', () async {
    final presets = await _presets();
    expect(
      presets.map((p) => p['id']),
      unorderedEquals(['generic-c', 'uicrm-new', 'uicrm-legacy']),
    );
    for (final preset in presets) {
      expect(preset['profileToml'], contains('preset = "${preset['id']}"'));
    }
  });

  test('权威预检接受 30 字节文本，定位多出一个字节的图元', () async {
    final text = '界' * 10;
    Future<Map<String, dynamic>> preflight(String value) async => _object(
      await MokairosBridge.protocolPreflight(
        documentJson: jsonEncode(_document(value)),
      ),
    );
    final valid = await preflight(text);
    expect(valid['passed'], isTrue);
    expect(valid['errorCount'], 0);
    expect(valid['issues'], isEmpty);

    final invalid = await preflight('$text!');
    expect(invalid['passed'], isFalse);
    expect(invalid['errorCount'], 1);
    final issue = (invalid['issues'] as List).single;
    expect(issue['code'], 'TEXT_UTF8_OVERFLOW');
    expect(issue['severity'], 'error');
    expect(issue['frameId'], 'main');
    expect(issue['graphicId'], 'label');
  });

  test('内存工程保留两次提交、可单独导出旧版及其代码配置', () async {
    final v1 = _document('待机');
    final v2 = _document('就绪');
    final generic = (await _presets()).singleWhere(
      (p) => p['id'] == 'generic-c',
    );
    const code = '/* 保存用户代码 */\n';
    final bundle = {
      'profileToml': generic['profileToml'],
      'codeFiles': {'status.c': code},
      'libOverrides': <String, String>{},
    };
    final saved = await MokairosBridge.projectSaveMkuiBytes(
      virtualName: _name,
      documentJson: jsonEncode(v1),
      codegenJson: jsonEncode(bundle),
    );
    final receipt = _object(saved.json);
    expect(receipt['archiveSizeBytes'], saved.bytes.length);
    expect(receipt['manifest']['commitCount'], 0);
    Future<Map<String, dynamic>> open(Uint8List bytes) async => _object(
      await MokairosBridge.projectOpenMkuiBytes(
        mkuiBytes: bytes,
        virtualName: _name,
      ),
    );
    final initial = await open(saved.bytes);
    expect(initial['document'], v1);
    expect(initial['codegen'], bundle);
    expect(initial['history']['commits'], isEmpty);

    final first = await MokairosBridge.versionCommitBytes(
      existingMkuiBytes: saved.bytes,
      documentJson: jsonEncode(v1),
      message: '保存待机文本',
      versionTag: 'v1',
      author: 'Tester',
    );
    final firstId = _object(first.json)['headCommitId'] as String;
    final second = await MokairosBridge.versionCommitBytes(
      existingMkuiBytes: first.bytes,
      documentJson: jsonEncode(v2),
      message: '更新就绪文本',
      versionTag: 'v2',
      author: 'Tester',
    );
    final index = _object(
      await MokairosBridge.versionListBytes(mkuiBytes: second.bytes),
    );
    expect(index, _object(second.json));
    final secondId = index['headCommitId'] as String;
    expect(firstId, isNotEmpty);
    expect(secondId, isNot(equals(firstId)));
    final commits = (index['commits'] as List).cast<Map<String, dynamic>>();
    expect(commits.map((c) => c['commitId']), [firstId, secondId]);
    expect(commits.map((c) => c['parentId']), [null, firstId]);
    expect(commits.map((c) => c['versionTag']), ['v1', 'v2']);
    expect(commits.map((c) => c['message']), ['保存待机文本', '更新就绪文本']);
    expect((await open(second.bytes))['document'], v2);

    for (final (id, expected) in [(firstId, v1), (secondId, v2)]) {
      final snapshot = await MokairosBridge.versionLoadSnapshotBytes(
        mkuiBytes: second.bytes,
        commitId: id,
      );
      expect(_object(snapshot), expected, reason: id);
    }
    final exported = await MokairosBridge.versionExportCommitBytes(
      sourceMkuiBytes: second.bytes,
      commitId: firstId,
    );
    final standalone = await open(exported);
    expect(standalone['document'], v1);
    expect(standalone['codegen'], bundle);
    expect(standalone['history']['headCommitId'], firstId);
    expect(
      (standalone['history']['commits'] as List).single['commitId'],
      firstId,
    );

    final history = _unzip(second.bytes);
    final files = _unzip(exported);
    final firstPath = 'history/commits/$firstId.msgpack';
    final secondPath = 'history/commits/$secondId.msgpack';
    expect(history[firstPath], isNotEmpty);
    expect(history[secondPath], history['design.msgpack']);
    expect(history[secondPath], isNot(equals(history[firstPath])));
    expect(files.containsKey(secondPath), isFalse);
    expect(files[firstPath], history[firstPath]);
    expect(files['design.msgpack'], history[firstPath]);
    expect(files['history/index.msgpack'], isNotEmpty);
    final manifest = _object(utf8.decode(files['manifest.json']!));
    expect(manifest['headCommitId'], firstId);
    expect(manifest['commitCount'], 1);
    expect(utf8.decode(files['codegen/code/status.c']!), code);
    expect(utf8.decode(files['codegen/profile.toml']!), generic['profileToml']);
  });

  test('源码 ZIP 与预览逐文件相符，自定义骨架随导出选项切换', () async {
    final document = jsonEncode(_document('READY'));
    final generic = (await _presets()).singleWhere(
      (p) => p['id'] == 'generic-c',
    );
    final bundle = jsonEncode({'profileToml': generic['profileToml']});
    final preview = _object(
      await MokairosBridge.codegenPreview(
        documentJson: document,
        codegenJson: bundle,
        mkuiName: _name,
      ),
    );
    final sources = (preview['files'] as Map).cast<String, String>();
    expect(preview['outputList'], unorderedEquals(sources.keys));
    final prefix = preview['prefix'] as String;
    expect(sources['include/$prefix.h'], contains('${prefix}_frame_t'));
    expect(sources['${prefix}_layout.c'], contains('TXT'));
    for (final includeCustom in [false, true]) {
      final zip = await MokairosBridge.codegenExportSourcesZipBytes(
        documentJson: document,
        codegenJson: bundle,
        mkuiName: _name,
        includeCustomScaffold: includeCustom,
      );
      final files = _unzip(zip.bytes);
      final receipt = _object(zip.json);
      expect(receipt['writtenFiles'], unorderedEquals(files.keys));
      expect(receipt['diagnostics'], preview['diagnostics']);
      final customPath = 'custom/${prefix}_custom.c';
      expect(
        files.keys,
        unorderedEquals([
          for (final name in sources.keys) 'generated/$name',
          if (includeCustom) customPath,
        ]),
      );
      for (final source in sources.entries) {
        final path = 'generated/${source.key}';
        // ZIP 写入器按源码文件约定补齐末尾 LF。
        final text = source.value;
        final expected = text.endsWith('\n') ? text : '$text\n';
        expect(files[path], utf8.encode(expected), reason: path);
      }
      if (includeCustom) {
        expect(
          utf8.decode(files[customPath]!),
          contains('${prefix}_custom_on_tick'),
        );
      }
    }
  });
}
