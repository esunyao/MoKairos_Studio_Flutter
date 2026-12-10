import 'dart:io';
import 'dart:isolate';

import 'package:analyzer/dart/analysis/utilities.dart';
import 'package:analyzer/dart/ast/ast.dart';
import 'package:test/test.dart';
import 'package:yaml/yaml.dart';

const _outerPackages = {
  'flutter',
  'flutter_test',
  'flutter_riverpod',
  'flutter_rust_bridge',
  'riverpod',
  'mokairos',
  'mokairos_ui',
  'mokairos_bridge',
  'ffi',
};
const _platformLibraries = {'dart:ui', 'dart:ui_web', 'dart:io', 'dart:ffi'};
const _dependencySections = [
  'dependencies',
  'dev_dependencies',
  'dependency_overrides',
];

// 从已解析的工作区定位协议包，支持包内与仓库根两种启动方式。
Future<Directory> _packageRoot(String name) async {
  final entry = await Isolate.resolvePackageUri(Uri.parse('package:$name/'));
  if (entry == null) throw StateError('无法定位依赖包 $name');
  return Directory.fromUri(entry).parent;
}

/// 读取语法树，逐个检查默认 URI 和每一个条件分支的 URI。
Iterable<String> _sourceViolations(
  String source,
  Uri file,
  Uri lib, {
  Set<String> packages = const {'mokairos_protocol'},
}) sync* {
  final parsed = parseString(content: source, path: file.toFilePath());
  for (final directive in parsed.unit.directives) {
    final literals = [
      if (directive is UriBasedDirective) directive.uri,
      if (directive is PartOfDirective && directive.uri != null) directive.uri!,
      if (directive is NamespaceDirective)
        for (final branch in directive.configurations) branch.uri,
    ];
    for (final literal in literals) {
      final uri = Uri.parse(literal.stringValue!);
      final forbidden = switch (uri.scheme) {
        'dart' => _platformLibraries.contains(uri.toString()),
        'package' =>
          !packages.contains(uri.pathSegments.first) ||
              _outerPackages.contains(uri.pathSegments.first),
        '' => !file.resolveUri(uri).toString().startsWith(lib.toString()),
        _ => true,
      };
      if (forbidden) {
        final line = parsed.lineInfo.getLocation(literal.offset).lineNumber;
        yield '${file.toFilePath()}:$line → $uri';
      }
    }
  }
}

Iterable<String> _manifestViolations(
  Map manifest,
  Iterable<String> sections,
) sync* {
  for (final section in sections) {
    final dependencies = manifest[section] as Map?;
    if (dependencies == null) continue;
    for (final entry in dependencies.entries) {
      final spec = entry.value;
      if (_outerPackages.contains(entry.key) ||
          _platformLibraries.contains(entry.key) ||
          (spec is Map && spec['sdk'] == 'flutter')) {
        yield '$section.${entry.key}';
      }
    }
  }
  if (manifest['flutter'] case {'plugin': _}) yield 'flutter.plugin';
}

Map _readManifest(Directory root) =>
    loadYaml(File.fromUri(root.uri.resolve('pubspec.yaml')).readAsStringSync())
        as Map;

/// 间接引入的 Flutter 插件也会影响消费者，只沿依赖包的运行期依赖遍历。
Future<List<String>> _dependencyViolations(Map manifest) async {
  final problems = [..._manifestViolations(manifest, _dependencySections)];
  final visited = <String>{};
  Future<void> visit(Map current, String chain) async {
    final dependencies = current['dependencies'] as Map?;
    if (dependencies == null) return;
    for (final name in dependencies.keys.cast<String>()) {
      if (_outerPackages.contains(name) || !visited.add(name)) continue;
      final next = _readManifest(await _packageRoot(name));
      final path = '$chain → $name';
      problems.addAll(
        _manifestViolations(next, [
          'dependencies',
        ]).map((item) => '$path: $item'),
      );
      await visit(next, path);
    }
  }

  await visit(manifest, 'mokairos_protocol');
  return problems;
}

void main() {
  late Directory root;
  setUpAll(() async => root = await _packageRoot('mokairos_protocol'));

  test('lib 下所有 Dart 文件遵守协议层导入边界', () {
    final lib = Directory.fromUri(root.uri.resolve('lib/'));
    final dependencies = _readManifest(root)['dependencies'] as Map?;
    final packages = {
      'mokairos_protocol',
      ...?dependencies?.keys.cast<String>(),
    };
    final files = lib
        .listSync(recursive: true, followLinks: false)
        .whereType<File>()
        .where((file) => file.path.endsWith('.dart'));
    expect(files, isNotEmpty);
    expect([
      for (final file in files)
        ..._sourceViolations(
          file.readAsStringSync(),
          file.uri,
          lib.uri,
          packages: packages,
        ),
    ], isEmpty);
  });

  test('pubspec 的直接依赖、覆盖与运行期依赖链遵守协议层边界', () async {
    expect(await _dependencyViolations(_readManifest(root)), isEmpty);
  });

  test('守卫识别跨行、条件导入、条件导出与越界相对路径', () {
    final lib = root.uri.resolve('lib/');
    final violations = _sourceViolations(
      """
import 'ok.dart'
  if (dart.library.io) 'package:flutter/widgets.dart'
  if (dart.library.js_interop) 'dart:ui';
export /* 分隔 */ 'package:flutter_riverpod/flutter_riverpod.dart'
  if (dart.library.io) 'package:mokairos_bridge/api.dart';
export 'package:mokairos_ui/theme.dart';
import 'package:mokairos/main.dart';
import 'package:test/test.dart';
part '../../outside.dart';
""",
      lib.resolve('src/example.dart'),
      lib,
    );
    expect(violations.map((v) => v.split(' → ').last), [
      'package:flutter/widgets.dart',
      'dart:ui',
      'package:flutter_riverpod/flutter_riverpod.dart',
      'package:mokairos_bridge/api.dart',
      'package:mokairos_ui/theme.dart',
      'package:mokairos/main.dart',
      'package:test/test.dart',
      '../../outside.dart',
    ]);
  });

  test('合法相对路径、纯 Dart 库、注释和普通字符串通过', () {
    final lib = root.uri.resolve('lib/');
    expect(
      _sourceViolations(
        """
import 'dart:typed_data';
import 'package:collection/collection.dart';
import '../protocol/models.dart';
// export 'dart:ui';
const example = "import 'package:mokairos/main.dart';";
""",
        lib.resolve('src/templates/example.dart'),
        lib,
        packages: {'collection'},
      ),
      isEmpty,
    );
  });

  test('YAML 按依赖键、SDK 来源和插件声明检查，允许纯 Dart 测试工具', () {
    final fixture = loadYaml('''
description: flutter
dependencies: { 'mokairos_ui': any, collection: any }
dev_dependencies:
  test: any
  flutter_localizations: {sdk: flutter}
dependency_overrides:
  mokairos_bridge: {path: ../bridge}
flutter: {plugin: {platforms: {}}}
''') as Map;
    expect(_manifestViolations(fixture, _dependencySections), [
      'dependencies.mokairos_ui',
      'dev_dependencies.flutter_localizations',
      'dependency_overrides.mokairos_bridge',
      'flutter.plugin',
    ]);
  });
}
